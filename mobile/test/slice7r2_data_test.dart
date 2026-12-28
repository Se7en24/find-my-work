import 'dart:convert';
import 'dart:io';

import 'package:find_my_work/data/account/account_api.dart';
import 'package:find_my_work/data/account/supabase_account.dart';
import 'package:find_my_work/data/identity/api_error.dart';
import 'package:find_my_work/data/identity/models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

/// Slice 7 round 2 data layer (SLICE0_LOG "Slice 7 round 2 backend"): the four account calls on a loopback server,
/// the error codes the delete flow branches on, `account_status` of get_me and `safety_help` of the public config.

class _Server {
  late final HttpServer http;
  final List<String> paths = [];
  int status = 200;
  Object? body = <String, Object>{};

  Future<void> start() async {
    http = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    http.listen((req) async {
      await utf8.decoder.bind(req).join();
      paths.add(req.uri.path);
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
  late SupabaseAccount api;

  setUp(() async {
    s = _Server();
    await s.start();
    api = SupabaseAccount(s.client());
  });
  tearDown(() => s.http.close(force: true));

  group('get_deletion_preview', () {
    test('worker bookings, employer jobs and the owed flags', () async {
      s.body = {
        'ok': true,
        'as_of': '2026-12-21T10:00:00+00:00',
        'blocked_by_compensation': false,
        'worker_bookings': [
          {'application_id': 'a1', 'job_title': 'Wedding waiter', 'start_at': '2026-12-22T04:00:00+00:00', 'cancel_effect': 'late'},
          {'application_id': 'a2', 'job_title': 'Loader', 'start_at': '2026-12-30T04:00:00+00:00', 'cancel_effect': 'none'},
        ],
        'employer_jobs': [
          {'job_id': 'j1', 'job_title': 'Hall', 'start_at': '2026-12-22T04:00:00+00:00', 'confirmed_workers': 2, 'tier': 2, 'compensation_inr': 400},
        ],
        'grace_days': 7,
        'worker_owed': 150,
      };
      final p = await api.preview();
      expect(s.paths.single, endsWith('/rpc/get_deletion_preview'));
      expect(p.workerBookings.map((b) => b.effect), [CancelEffect.late, CancelEffect.none]);
      expect(p.employerJobs.single.compensationInr, 400);
      expect(p.employerJobs.single.tier, 2);
      expect(p.activeCount, 3);
      expect(p.employerOwes, 400);
      expect(p.workerOwed, 150);
      expect(p.graceDays, 7);
      expect(p.blockedByCompensation, isFalse);
    });

    test('an unknown cancel effect reads as none and odd rows are skipped', () {
      final p = DeletionPreview.fromJson({
        'worker_bookings': [
          {'application_id': 'a', 'job_title': 'T', 'cancel_effect': 'strange'},
          'nope',
        ],
        'employer_jobs': [42],
      });
      expect(p.workerBookings.single.effect, CancelEffect.none);
      expect(p.employerJobs, isEmpty);
      expect(p.graceDays, 7);
    });
  });

  group('request, cancel and status', () {
    test('request_account_deletion answers the purge date', () async {
      s.body = {'ok': true, 'status': 'pending_deletion', 'requested_at': '2026-12-21T10:00:00+00:00', 'purge_at': '2026-12-28T10:00:00+00:00', 'changed': true};
      final r = await api.requestDeletion();
      expect(s.paths.single, endsWith('/rpc/request_account_deletion'));
      expect(r.closing, isTrue);
      expect(r.purgeAt!.toUtc(), DateTime.utc(2026, 12, 28, 10));
    });

    test('REAUTH_REQUIRED and COMPENSATION_OWED have their own codes', () async {
      s.status = 403;
      s.body = {'code': 'PT403', 'message': 'REAUTH_REQUIRED', 'hint': 'otp'};
      await expectLater(api.requestDeletion(), throwsA(isA<ApiError>().having((e) => e.code, 'code', ApiErrorCode.reauthRequired).having((e) => e.hint, 'hint', 'otp')));
      s.status = 409;
      s.body = {'code': 'PT409', 'message': 'COMPENSATION_OWED'};
      await expectLater(api.requestDeletion(), throwsA(isA<ApiError>().having((e) => e.code, 'code', ApiErrorCode.compensationOwed)));
    });

    test('cancel_account_deletion and get_deletion_status', () async {
      s.body = {'ok': true, 'status': 'active', 'changed': true};
      await api.cancelDeletion();
      expect(s.paths.last, endsWith('/rpc/cancel_account_deletion'));
      s.body = {'ok': true, 'status': 'pending_deletion', 'requested_at': '2026-12-21T10:00:00+00:00', 'purge_at': '2026-12-28T10:00:00+00:00'};
      final st = await api.status();
      expect(s.paths.last, endsWith('/rpc/get_deletion_status'));
      expect(st.closing, isTrue);
      s.status = 409;
      s.body = {'code': 'PT409', 'message': 'INVALID_STATE'};
      await expectLater(api.cancelDeletion(), throwsA(isA<ApiError>().having((e) => e.code, 'code', ApiErrorCode.invalidState)));
    });

    test('a body that is not an object is an unknown error, not a crash', () async {
      s.body = [1, 2];
      await expectLater(api.status(), throwsA(isA<ApiError>()));
    });
  });

  group('the other side is paused', () {
    test('PARTY_UNAVAILABLE maps to its own code', () {
      expect(ApiErrorCode.fromServer('PARTY_UNAVAILABLE'), ApiErrorCode.partyUnavailable);
      expect(ApiErrorCode.fromServer('NOT_ACCEPTED'), ApiErrorCode.notAccepted);
    });
  });

  group('get_me and the public config', () {
    test('account_status pending_deletion is the grace state', () {
      final me = Me.fromJson({'user_id': 'u', 'account_status': 'pending_deletion', 'next_step': 'blocked', 'can_use_app': false, 'display_name': 'A'});
      expect(me.isClosing, isTrue);
      expect(me.nextStep, NextStep.blocked);
      expect(Me.fromJson({'user_id': 'u', 'account_status': 'banned', 'next_step': 'blocked'}).isClosing, isFalse);
      expect(Me.fromJson({'user_id': 'u', 'next_step': 'home'}).accountStatus, 'active');
    });

    test('safety_help, the cancel cap and the legal versions', () {
      final c = PublicConfig.fromJson({
        'versions': {'terms_version': '0.2', 'privacy_version': '0.3'},
        'limits': {'cancel_tiers': {'cap_inr': 250}},
        'safety_help': {
          'verified': false,
          'lines': [
            {'code': 'emergency', 'number': '112'},
            {'code': 'women', 'number': '181'},
            {'code': 'child', 'number': '1098'},
            {'code': 'cyber', 'number': '1930'},
          ],
        },
      });
      expect(c.cancelCapInr, 250);
      expect(c.safetyHelp.verified, isFalse);
      expect(c.safetyHelp.lines.map((l) => '${l.code}:${l.number}'), ['emergency:112', 'women:181', 'child:1098', 'cyber:1930']);
      expect(PublicConfig.fromJson({}).safetyHelp.lines, isEmpty);
      expect(PublicConfig.fromJson({}).cancelCapInr, 300);
    });
  });
}
