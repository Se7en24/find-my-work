import 'dart:convert';
import 'dart:io';

import 'package:find_my_work/data/feed/feed_models.dart';
import 'package:find_my_work/data/identity/api_error.dart';
import 'package:find_my_work/data/identity/models.dart';
import 'package:find_my_work/data/safety/safety_api.dart';
import 'package:find_my_work/data/safety/supabase_safety.dart';
import 'package:find_my_work/data/work/work_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

/// Slice 7 round 1 data layer (SLICE0_LOG "Slice 7 round 1 backend" and fixes): the four calls on a loopback
/// server, the public config switches, and the optional account ids the person items need.

class _Server {
  late final HttpServer http;
  final List<({String path, Map<String, dynamic>? body})> requests = [];
  int status = 200;
  Object? body = <String, Object>{};

  Future<void> start() async {
    http = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    http.listen((req) async {
      final text = await utf8.decoder.bind(req).join();
      requests.add((path: req.uri.path, body: text.isEmpty ? null : (jsonDecode(text) as Map).cast<String, dynamic>()));
      req.response
        ..statusCode = status
        ..headers.contentType = ContentType.json
        ..write(jsonEncode(body));
      await req.response.close();
    });
  }

  sb.SupabaseClient client() => sb.SupabaseClient('http://127.0.0.1:${http.port}', 'test-publishable-key');
}

void main() {
  late _Server s;
  late SupabaseSafety api;

  setUp(() async {
    s = _Server();
    await s.start();
    api = SupabaseSafety(s.client());
  });
  tearDown(() => s.http.close(force: true));

  group('report_content', () {
    test('a job report sends the type, the id, the reason code and the note', () async {
      s.body = {'ok': true};
      await api.report(ReportTarget.job, 'job-1', ReportReason.scam, note: '  asked for a deposit  ');
      expect(s.requests.single.path, endsWith('/rpc/report_content'));
      expect(s.requests.single.body, {'p_target_type': 'job', 'p_target_id': 'job-1', 'p_reason': 'scam', 'p_details': 'asked for a deposit'});
    });

    test('a person report; no note and a blank note send no p_details', () async {
      s.body = {'ok': true};
      await api.report(ReportTarget.user, 'u-1', ReportReason.feeAsked);
      await api.report(ReportTarget.user, 'u-1', ReportReason.unpaid, note: '   ');
      expect(s.requests[0].body, {'p_target_type': 'user', 'p_target_id': 'u-1', 'p_reason': 'fee_asked'});
      expect(s.requests[1].body!.containsKey('p_details'), isFalse);
    });

    test('the six reason codes are the stored words', () {
      expect(ReportReason.values.map((r) => r.wire), ['scam', 'fee_asked', 'inappropriate', 'underage', 'unpaid', 'other']);
    });

    test('a note over 300 characters is cut before it leaves the phone', () async {
      s.body = {'ok': true};
      await api.report(ReportTarget.job, 'j', ReportReason.other, note: 'x' * 500);
      expect((s.requests.single.body!['p_details'] as String).length, 300);
    });

    test('the errors keep their codes; the note never reaches an error', () async {
      s.status = 429;
      s.body = {'code': 'PT429', 'message': 'RATE_LIMITED', 'hint': 'report', 'details': 'secret note text'};
      try {
        await api.report(ReportTarget.job, 'j', ReportReason.other, note: 'secret note text');
        fail('should throw');
      } on ApiError catch (e) {
        expect(e.code, ApiErrorCode.rateLimited);
        expect(e.toString().contains('secret'), isFalse);
      }
    });
  });

  group('block_user, unblock_user, list_blocks', () {
    test('block sends the id and reads changed and cancelled; unblock sends the id', () async {
      s.body = {'ok': true, 'changed': true, 'cancelled': 2};
      final r = await api.block('u-9');
      expect((r.changed, r.cancelled), (true, 2));
      expect(s.requests.last.path, endsWith('/rpc/block_user'));
      expect(s.requests.last.body, {'p_user_id': 'u-9'});
      s.body = {'ok': true, 'changed': true};
      await api.unblock('u-9');
      expect(s.requests.last.path, endsWith('/rpc/unblock_user'));
      expect(s.requests.last.body, {'p_user_id': 'u-9'});
    });

    test('the block limit and the rate limit have their own codes', () async {
      for (final (msg, code, status) in [('BLOCK_LIMIT', ApiErrorCode.blockLimit, 422), ('RATE_LIMITED', ApiErrorCode.rateLimited, 429), ('NOT_FOUND', ApiErrorCode.notFound, 404)]) {
        s.status = status;
        s.body = {'code': 'PT$status', 'message': msg};
        await expectLater(api.block('u'), throwsA(isA<ApiError>().having((e) => e.code, msg, code)));
      }
    });

    test('the list keeps a name, a role and a time only', () async {
      s.body = {
        'ok': true,
        'items': [
          {'user_id': 'e-1', 'role': 'employer', 'name': 'Anand Hardware', 'blocked_at': '2026-12-03T05:00:00+00:00', 'phone': '+919999900077'},
          {'user_id': 'w-1', 'role': 'worker', 'name': 'Meera K.', 'blocked_at': '2026-12-04T05:00:00+00:00'},
          {'role': 'worker', 'name': 'no id'},
          'junk',
        ],
      };
      final list = await api.blocks();
      expect(list.map((b) => (b.name, b.isEmployer)), [('Anand Hardware', true), ('Meera K.', false)]);
      expect(list.first.blockedAt, DateTime.utc(2026, 12, 3, 5));
      expect(list.toString().contains('9999900077'), isFalse);
    });

    test('a broken answer is an error, never an empty list', () async {
      s.body = {'ok': true};
      await expectLater(api.blocks(), throwsA(isA<ApiError>()));
    });
  });

  group('public config and account ids', () {
    test('features.reports and features.blocks switch the menus; absent means off', () {
      final on = PublicConfig.fromJson({'features': {'reports': true, 'blocks': true}});
      expect((on.reportsOn, on.blocksOn), (true, true));
      final one = PublicConfig.fromJson({'features': {'reports': true, 'blocks': false}});
      expect((one.reportsOn, one.blocksOn), (true, false));
      final none = PublicConfig.fromJson({});
      expect((none.reportsOn, none.blocksOn), (false, false));
    });

    test('employer_id on a job and an application, worker_id on an applicant: optional strings only', () {
      Map<String, dynamic> job(Object? id) => {
        'job_id': 'j', 'title': 'T', 'category_slug': 'cleaning', 'pay_type': 'per_day', 'pay_min_inr': 600,
        'start_at': '2026-12-22T04:00:00+00:00', 'end_at': '2026-12-22T10:00:00+00:00', 'listing_state': 'open',
        'ist_day': '2026-12-22', 'employer_id': id,
      };
      expect(JobDetail.fromJson(job('e-1'))!.employerId, 'e-1');
      expect(JobDetail.fromJson(job(null))!.employerId, isNull);
      expect(JobDetail.fromJson(job(42))!.employerId, isNull);
      final app = MyApplication.fromJson({
        'application_id': 'a', 'job_id': 'j', 'bucket': 'confirmed', 'status': 'accepted', 'employer_id': 'e-1',
        'job': {'title': 'T', 'start_at': '2026-12-22T04:00:00+00:00', 'end_at': '2026-12-22T10:00:00+00:00'},
      })!;
      expect(app.employerId, 'e-1');
      final row = ApplicantRow.fromJson({'application_id': 'a', 'status': 'pending', 'display_name': 'Arun K.', 'worker_id': 'w-1'})!;
      expect(row.workerId, 'w-1');
      expect(ApplicantRow.fromJson({'application_id': 'a', 'status': 'pending', 'display_name': 'Arun K.'})!.workerId, isNull);
    });
  });
}
