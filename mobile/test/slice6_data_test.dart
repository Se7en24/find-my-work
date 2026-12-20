import 'dart:convert';
import 'dart:io';

import 'package:find_my_work/data/identity/api_error.dart';
import 'package:find_my_work/data/work/supabase_work.dart';
import 'package:find_my_work/data/work/work_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

/// Slice 6 round 1 data layer (SLICE0_LOG "Slice 6 round 1 backend"): the new keys,
/// the request bodies of the six calls on a loopback server, and the stable error codes.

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

Map<String, dynamic> wireApp(Map<String, dynamic> extra) => {
  'application_id': 'a-1',
  'job_id': 'j-1',
  'bucket': 'done',
  'status': 'attended',
  'job': {
    'title': 'Wedding waiter',
    'start_at': '2026-12-18T04:00:00+00:00',
    'end_at': '2026-12-18T10:00:00+00:00',
  },
  'employer_name': 'Hotel Anand',
  'outcome': 'attended',
  ...extra,
};

void main() {
  late _Server s;
  late SupabaseWork api;

  setUp(() async {
    s = _Server();
    await s.start();
    api = SupabaseWork(s.client());
  });
  tearDown(() => s.http.close(force: true));

  group('my_applications: the 6 new keys', () {
    test('paid, rated, rate window and dispute state are read', () {
      final a = MyApplication.fromJson(
        wireApp({'paid_state': 'not_yet', 'rated': false, 'can_rate': true, 'rate_until': '2026-12-25T10:00:00+00:00', 'dispute_state': null, 'can_dispute': false}),
      )!;
      expect(a.paidState, PaidState.notYet);
      expect(a.canRate, isTrue);
      expect(a.rateUntil, DateTime.utc(2026, 12, 25, 10));
      expect(a.disputeState, isNull);
    });

    test('every paid and dispute word; an unknown word reads as null, never a guess', () {
      expect(PaidState.parse('none'), PaidState.none);
      expect(PaidState.parse('yes'), PaidState.yes);
      expect(PaidState.parse('maybe'), isNull);
      for (final w in ['open', 'upheld', 'rejected', 'corrected']) {
        expect(DisputeState.parse(w), isNotNull, reason: w);
      }
      expect(DisputeState.parse('x'), isNull);
      expect(MyApplication.fromJson(wireApp({'paid_state': null}))!.paidState, isNull);
    });

    test('no phone, name, score or reason key can enter the model', () {
      final a = MyApplication.fromJson(wireApp({'phone_e164': '+919999900077', 'reason_text': 'x', 'rating_avg': 4.9, 'paid_state': 'yes'}))!;
      expect(a.toCacheJson().toString().contains('9999900077'), isFalse);
      expect(a.toCacheJson().containsKey('reason_text'), isFalse);
    });
  });

  group('list_applicants: rated, can_rate, rate_until, disputed, paid_confirmed', () {
    test('row and header keys', () {
      final row = ApplicantRow.fromJson({
        'application_id': 'a',
        'status': 'attended',
        'display_name': 'Arun K.',
        'rated': true,
        'can_rate': false,
        'rate_until': '2026-12-25T10:00:00+00:00',
        'disputed': true,
      })!;
      expect((row.rated, row.canRate, row.disputed), (true, false, true));
      expect(row.rateUntil, DateTime.utc(2026, 12, 25, 10));
      final job = ApplicantJob.fromJson({
        'job_id': 'j',
        'title': 'T',
        'start_at': '2026-12-18T04:00:00+00:00',
        'end_at': '2026-12-18T10:00:00+00:00',
        'paid_confirmed': {'confirmed': 2, 'total': 3},
      })!;
      expect(job.paidConfirmed, (confirmed: 2, total: 3));
      final none = ApplicantJob.fromJson({'job_id': 'j', 'title': 'T', 'start_at': '2026-12-18T04:00:00+00:00', 'end_at': '2026-12-18T10:00:00+00:00', 'paid_confirmed': null})!;
      expect(none.paidConfirmed, isNull);
    });
  });

  group('the six calls', () {
    test('confirm_paid and paid_not_yet send the application id; a Yes is never downgraded', () async {
      s.body = {'paid_confirmed': true};
      await api.confirmPaid('a-1');
      expect(s.requests.last.path, endsWith('/rpc/confirm_paid'));
      expect(s.requests.last.body, {'p_application_id': 'a-1'});
      s.body = {'paid_state': 'yes'};
      expect(await api.paidNotYet('a-1'), PaidState.yes);
      expect(s.requests.last.path, endsWith('/rpc/paid_not_yet'));
      s.body = {'paid_state': 'not_yet'};
      expect(await api.paidNotYet('a-1'), PaidState.notYet);
    });

    test('submit_rating sends stars, and a tag only when given', () async {
      s.body = {'submitted': true};
      await api.submitRating('a-1', 5, tag: 'punctual');
      await api.submitRating('a-1', 2);
      expect(s.requests[0].path, endsWith('/rpc/submit_rating'));
      expect(s.requests[0].body, {'p_application_id': 'a-1', 'p_stars': 5, 'p_tag': 'punctual'});
      expect(s.requests[1].body, {'p_application_id': 'a-1', 'p_stars': 2});
    });

    test('pending_ratings reads both roles', () async {
      s.body = {
        'ok': true,
        'items': [
          {'application_id': 'a', 'job_id': 'j', 'role': 'worker', 'partner_label': 'Hotel Anand', 'job_title': 'Waiter', 'start_at': '2026-12-18T04:00:00+00:00', 'rate_until': '2026-12-25T10:00:00+00:00'},
          {'application_id': 'b', 'job_id': 'j', 'role': 'employer', 'partner_label': 'Arun K.', 'job_title': 'Waiter', 'start_at': '2026-12-18T04:00:00+00:00', 'rate_until': '2026-12-25T10:00:00+00:00'},
        ],
      };
      final items = await api.pendingRatings();
      expect(items.map((i) => i.workerSide), [true, false]);
      expect(items.first.partner, 'Hotel Anand');
    });

    test('get_ratings asks for a role and keeps stars, tag and month only', () async {
      s.body = {
        'ok': true,
        'role': 'worker',
        'count': 2,
        'avg': 4.5,
        'items': [
          {'stars': 5, 'tag': 'paid_on_time', 'month': '2026-12', 'rater': 'Hotel Anand', 'job': 'x', 'id': 'r1'},
          {'stars': 4, 'tag': null, 'month': '2026-11'},
        ],
      };
      final v = await api.ratings('worker');
      expect(s.requests.last.body, {'p_role': 'worker'});
      expect((v.count, v.avg), (2, 4.5));
      expect(v.items.map((i) => i.stars), [5, 4]);
      expect(v.items.first.tag, 'paid_on_time');
      expect(v.toString().contains('Hotel'), isFalse);
    });

    test('dispute_attendance sends the reason code, or none', () async {
      s.body = {'disputed': true};
      await api.disputeAttendance('a-1', DisputeReason.sentAway);
      await api.disputeAttendance('a-1', null);
      expect(s.requests[0].path, endsWith('/rpc/dispute_attendance'));
      expect(s.requests[0].body, {'p_application_id': 'a-1', 'p_reason': 'sent_away'});
      expect(s.requests[1].body, {'p_application_id': 'a-1'});
    });

    test('every error is a stable code, never the server text', () async {
      for (final (msg, code, status) in [
        ('RATING_WINDOW_CLOSED', ApiErrorCode.ratingWindowClosed, 409),
        ('NOT_RATEABLE', ApiErrorCode.notRateable, 409),
        ('ALREADY_RATED', ApiErrorCode.alreadyRated, 409),
        ('INVALID_STARS', ApiErrorCode.invalidStars, 422),
        ('INVALID_TAG', ApiErrorCode.invalidTag, 422),
        ('TOO_MANY_DISPUTES', ApiErrorCode.tooManyDisputes, 429),
        ('NOT_FOUND', ApiErrorCode.notFound, 404),
      ]) {
        s.status = status;
        s.body = {'code': 'PT$status', 'message': msg};
        await expectLater(api.submitRating('a', 3), throwsA(isA<ApiError>().having((e) => e.code, msg, code)));
      }
    });
  });
}
