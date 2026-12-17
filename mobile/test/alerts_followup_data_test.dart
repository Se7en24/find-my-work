import 'dart:convert';
import 'dart:io';

import 'package:find_my_work/data/alerts/alert_models.dart';
import 'package:find_my_work/data/alerts/supabase_alerts.dart';
import 'package:find_my_work/data/identity/api_error.dart';
import 'package:find_my_work/data/work/supabase_work.dart';
import 'package:find_my_work/data/work/work_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

/// Slice 5b-1 follow-up data layer (SLICE0_LOG "Slice 5b-1 follow-up"): the new keys and calls on a loopback server.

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
  group('data: the follow-up contract', () {
    late _Server s;
    setUp(() async {
      s = _Server();
      await s.start();
    });
    tearDown(() => s.http.close(force: true));

    test('list items carry title, start and amount; nulls stay null; the payload allow-list is unchanged', () {
      final r = AlertEntry.fromJson({
        'id': 'a',
        'type': 'job_cancelled',
        'space': 'seeker',
        'payload': {'job_id': 'j', 'phone': '+919999900077'},
        'created_at': '2026-12-17T05:00:00+00:00',
        'read_at': null,
        'job_title': 'Tea stall helper',
        'start_at': '2026-12-18T04:00:00+00:00',
        'amount_inr': 200,
      })!;
      expect((r.jobTitle, r.amountInr), ('Tea stall helper', 200));
      expect(r.startAt, DateTime.utc(2026, 12, 18, 4));
      expect(r.payload.containsKey('phone'), isFalse);
      final none = AlertEntry.fromJson({
        'id': 'b',
        'type': 'job_held',
        'space': 'employer',
        'payload': <String, Object>{},
        'created_at': '2026-12-17T05:00:00+00:00',
        'read_at': null,
        'job_title': null,
        'start_at': null,
        'amount_inr': null,
      })!;
      expect((none.jobTitle, none.startAt, none.amountInr), (null, null, null));
      expect(AlertEntry.fromJson(r.toJson())!.jobTitle, 'Tea stall helper', reason: 'the saved copy keeps them');
    });

    test('flag_at is read on my_applications items and on get_job.my_application', () {
      Map<String, dynamic> item(Object? flag) => {
        'application_id': 'a-1',
        'job_id': 'j-1',
        'bucket': 'confirmed',
        'status': 'accepted',
        'job': {'title': 'Tea', 'start_at': '2026-12-18T04:00:00+00:00', 'end_at': '2026-12-18T10:00:00+00:00'},
        'flag_at': flag,
      };
      expect(MyApplication.fromJson(item('2026-12-17T10:00:00+00:00'))!.flagAt, DateTime.utc(2026, 12, 17, 10));
      expect(MyApplication.fromJson(item(null))!.flagAt, isNull);
      expect(OwnApplication.fromJson({'application_id': 'a', 'status': 'accepted', 'flag_at': '2026-12-17T10:00:00+00:00'})!.flagAt, isNotNull);
    });

    test('remind_worker sends the application and reads next_allowed_at; the errors keep their codes and the hint', () async {
      final api = SupabaseWork(s.client());
      s.body = {'ok': true, 'next_allowed_at': '2026-12-17T12:00:00+00:00'};
      expect(await api.remind('a-1'), DateTime.utc(2026, 12, 17, 12));
      expect(s.requests.single.path, endsWith('/rpc/remind_worker'));
      expect(s.requests.single.body, {'p_application_id': 'a-1'});
      s.status = 429;
      s.body = {'code': 'PT429', 'message': 'REMIND_TOO_SOON', 'hint': '1797500000'};
      try {
        await api.remind('a-1');
        fail('should throw');
      } on ApiError catch (e) {
        expect(e.code, ApiErrorCode.remindTooSoon);
        expect(e.hint, '1797500000');
      }
      for (final (msg, code, status) in [
        ('INVALID_STATE', ApiErrorCode.invalidState, 409),
        ('NOT_FOUND', ApiErrorCode.notFound, 404),
        ('RATE_LIMITED', ApiErrorCode.rateLimited, 429),
      ]) {
        s.status = status;
        s.body = {'code': 'PT$status', 'message': msg};
        await expectLater(api.remind('a-1'), throwsA(isA<ApiError>().having((e) => e.code, 'code', code)));
      }
    });

    test('hide_rescue sends p_hidden; rescue_jobs reads hidden', () async {
      final api = SupabaseAlerts(s.client());
      s.body = {'ok': true, 'hidden': true};
      await api.hideRescue(true);
      await api.hideRescue(false);
      expect(s.requests.map((r) => r.body), [
        {'p_hidden': true},
        {'p_hidden': false},
      ]);
      expect(s.requests.first.path, endsWith('/rpc/hide_rescue'));
      s.body = {'day': '2026-12-18', 'hidden': true, 'items': <Object>[]};
      final r = await api.rescue();
      expect((r.day, r.hidden), ('2026-12-18', true));
      s.body = {'day': null, 'hidden': false, 'items': <Object>[]};
      expect((await api.rescue()).hidden, isFalse);
    });

    test('employer_waiting is a known type', () => expect(AlertType.parse('employer_waiting'), AlertType.employerWaiting));
  });

}
