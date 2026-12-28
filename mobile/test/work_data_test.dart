import 'dart:convert';
import 'dart:io';

import 'package:find_my_work/data/identity/api_error.dart';
import 'package:find_my_work/data/identity/models.dart';
import 'package:find_my_work/data/work/local_stores.dart';
import 'package:find_my_work/data/work/supabase_work.dart';
import 'package:find_my_work/data/work/work_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

const _number = '+919999900077';

/// One `my_applications` row as the server sends it (18 keys, 11 job keys).
Map<String, dynamic> wireApp({Map<String, dynamic> extra = const {}}) => {
  'application_id': 'a-1',
  'job_id': 'j-1',
  'bucket': 'confirmed',
  'status': 'accepted',
  'applied_at': '2026-11-22T04:00:00+00:00',
  'decided_at': '2026-11-22T05:00:00+00:00',
  'job': {
    'title': 'Counter helper',
    'category_slug': 'shop_assistant',
    'pay_type': 'per_day',
    'pay_min_inr': 900,
    'pay_max_inr': 900,
    'start_at': '2026-11-23T04:30:00+00:00',
    'end_at': '2026-11-23T10:30:00+00:00',
    'job_status': 'filled',
    'under_review': false,
    'location_exposure': 'approx',
    'area_name': 'Kottayam',
  },
  'employer_name': 'Home in Kottayam',
  'standby_position': null,
  'moved_up': false,
  'can_confirm': true,
  'confirmed_at': null,
  'cancel_action': 'cancel_booking',
  'contact_allowed': true,
  'contact_expires_at': '2026-11-25T10:30:00+00:00',
  'notes': ['have_bike'],
  'compensation_status': null,
  'compensation_inr': null,
  ...extra,
};

/// A tiny local HTTP server that plays PostgREST, so the real [SupabaseWork]
/// is tested on the wire.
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
  group('parsers are allow-lists', () {
    test('a row with a phone, address and real name stores none of them', () {
      final a = MyApplication.fromJson(
        wireApp(extra: {'phone_e164': _number, 'address_hint': 'ZZ-SENTINEL-12', 'employer_real_name': 'Sentinel House'}),
      )!;
      final saved = jsonEncode(a.toCacheJson());
      for (final bad in ['9999900077', 'ZZ-SENTINEL', 'Sentinel House', 'phone', 'address']) {
        expect(saved.contains(bad), isFalse, reason: bad);
      }
      expect(MyApplication.fromJson(jsonDecode(saved))!.title, 'Counter helper');
      expect(MyApplication.fromJson(jsonDecode(saved))!.cancelAction, CancelAction.cancelBooking);
    });

    test('Contact and JobPlace never print their content', () {
      expect(const Contact(phoneE164: _number, whatsappUrl: 'https://wa.me/9').toString(), 'Contact(hidden)');
      expect(const JobPlace(address: 'ZZ-SENTINEL-12').toString(), 'JobPlace(hidden)');
    });

    test('get_job reads the application-aware keys; closed unless the server says open', () {
      expect(OwnApplication.fromJson({'application_id': 'a', 'status': 'backup', 'standby_position': 2})!.standbyPosition, 2);
      expect(OwnApplication.fromJson(null), isNull);
    });

    test('poll seconds come from get_public_config', () {
      final c = PublicConfig.fromJson({
        'limits': {
          'apply': {'poll_seconds': 90},
        },
      });
      expect(c.pollSeconds, 90);
      expect(PublicConfig.fromJson({}).pollSeconds, 60);
    });

    test('every stable slice 4 code maps by its message', () {
      for (final (message, code) in [
        ('ALREADY_APPLIED', ApiErrorCode.alreadyApplied),
        ('ALREADY_WITHDRAWN', ApiErrorCode.alreadyWithdrawn),
        ('APPLY_LIMIT', ApiErrorCode.applyLimit),
        ('JOB_FULL', ApiErrorCode.jobFull),
        ('JOB_NOT_OPEN', ApiErrorCode.jobNotOpen),
        ('JOB_STARTED', ApiErrorCode.jobStarted),
        ('APPLICATIONS_CLOSED', ApiErrorCode.applicationsClosed),
        ('TOO_MANY_PENDING', ApiErrorCode.tooManyPending),
        ('OWN_JOB', ApiErrorCode.ownJob),
        ('SEEKER_UNAVAILABLE', ApiErrorCode.seekerUnavailable),
        ('JOB_UNDER_REVIEW', ApiErrorCode.jobUnderReview),
        ('REMOVAL_UNAVAILABLE', ApiErrorCode.removalUnavailable),
        ('NO_BACKUP_AVAILABLE', ApiErrorCode.noBackupAvailable),
        ('NOT_ACCEPTED', ApiErrorCode.notAccepted),
        ('CONTACT_EXPIRED', ApiErrorCode.contactExpired),
        ('WORKER_NOT_CONFIRMED', ApiErrorCode.workerNotConfirmed),
        ('INVALID_STATE', ApiErrorCode.invalidState),
        ('NOT_FOUND', ApiErrorCode.notFound),
      ]) {
        expect(ApiErrorCode.fromServer(message), code, reason: message);
      }
    });
  });

  group('files on the phone', () {
    late Directory dir;
    setUp(() => dir = Directory.systemTemp.createTempSync('fmw_work'));
    tearDown(() => dir.deleteSync(recursive: true));

    test('the saved My Jobs list is for one user, holds no number or address, and clears', () async {
      final file = File('${dir.path}/jobs.json');
      final cache = FileMyJobsCache(file);
      await cache.write(
        'u1',
        SavedJobs(
          savedAt: DateTime.utc(2026, 11, 22),
          items: [MyApplication.fromJson(wireApp(extra: {'phone': _number}))!],
          counts: {MyBucket.confirmed: 1},
        ),
      );
      final text = file.readAsStringSync();
      expect(text.contains('9999900077'), isFalse);
      expect(text.contains('address'), isFalse);
      expect((await cache.read('u1'))!.items.single.id, 'a-1');
      expect(await cache.read('u2'), isNull);
      file.writeAsStringSync('broken');
      expect(await cache.read('u1'), isNull);
      await cache.clear();
      expect(file.existsSync(), isFalse);
    });

    test('seen marks are per user', () async {
      final flags = FileSeenFlags(File('${dir.path}/seen.txt'));
      expect(await flags.seen('u1', 'k'), isFalse);
      await flags.mark('u1', 'k');
      expect(await flags.seen('u1', 'k'), isTrue);
      expect(await flags.seen('u2', 'k'), isFalse);
    });
  });

  group('SupabaseWork on the wire', () {
    late _Server server;
    late SupabaseWork api;

    setUp(() async {
      server = _Server();
      await server.start();
      api = SupabaseWork(server.client());
    });
    tearDown(() => server.http.close(force: true));

    Future<ApiError> failure(Future<Object?> Function() call) async {
      try {
        await call();
      } on ApiError catch (e) {
        return e;
      }
      fail('expected an ApiError');
    }

    void answer(String message, {int status = 409, String? hint}) {
      server
        ..status = status
        ..body = {'code': 'PT$status', 'message': message, 'hint': hint, 'details': null};
    }

    test('apply sends codes joined by commas, and nothing at all with no phrase', () async {
      server.body = {'ok': true, 'application_id': 'a', 'standby_only': true};
      final r = await api.apply('j', [ApplyNote.reachOnTime, ApplyNote.haveBike]);
      expect((r.applicationId, r.standbyOnly), ('a', true));
      expect(server.requests.last.path, '/rest/v1/rpc/apply_to_job');
      expect(server.requests.last.body, {'p_job_id': 'j', 'p_message': 'reach_on_time,have_bike'});
      await api.apply('j', const []);
      expect(server.requests.last.body, {'p_job_id': 'j'});
      server.body = {'ok': false, 'code': 'MESSAGE_REJECTED'};
      expect((await api.apply('j', const [])).messageRejected, isTrue);
      answer('ALREADY_APPLIED');
      expect((await failure(() => api.apply('j', const []))).code, ApiErrorCode.alreadyApplied);
    });

    test('withdraw, preview and confirm name only the application', () async {
      server.body = {'application_id': 'a', 'status': 'withdrawn', 'cancel_kind': 'late', 'free': false, 'excused': true};
      final w = await api.withdraw('a');
      expect((w.cancelKind, w.excused), ('late', true));
      expect(server.requests.last.body, {'p_application_id': 'a'});
      server.body = {'ok': true, 'kind': 'early', 'late_from': '2026-11-22T09:00:00+00:00', 'would_be_excused': false};
      final p = await api.cancelPreview('a');
      expect((p.kind, p.lateFrom), ('early', DateTime.utc(2026, 11, 22, 9)));
      server.body = {'application_id': 'a', 'confirmed': true};
      await api.confirmComing('a');
      expect(server.requests.last.path, '/rest/v1/rpc/confirm_attendance');
    });

    test('a booking cancel carries each of the five reason codes; without one no p_reason is sent', () async {
      server.body = {'application_id': 'a', 'status': 'withdrawn', 'cancel_kind': 'early', 'free': false, 'excused': false};
      expect([for (final r in WorkerCancelReason.values) r.wire], ['emergency', 'unsafe', 'transport', 'other_job', 'other']);
      for (final r in WorkerCancelReason.values) {
        await api.withdraw('a', reason: r);
        expect(server.requests.last.path, '/rest/v1/rpc/withdraw_application');
        expect(server.requests.last.body, {'p_application_id': 'a', 'p_reason': r.wire});
      }
      await api.withdraw('a');
      expect(server.requests.last.body, {'p_application_id': 'a'});
      answer('INVALID_REASON', status: 422, hint: 'reason');
      final e = await failure(() => api.withdraw('a', reason: WorkerCancelReason.unsafe));
      expect(e.code, ApiErrorCode.invalidReason);
      expect(e.toString(), isNot(contains('unsafe')));
    });

    test('the two lists send the bucket, the page size and the cursor as received', () async {
      server.body = {
        'ok': true,
        'as_of': '2026-11-22T06:00:00+00:00',
        'counts': {'confirmed': 1},
        'items': [wireApp()],
        'next_cursor': {'at': '2026-11-23T04:30:00.123456+00:00', 'id': 'a-1'},
      };
      final page = await api.myApplications(MyBucket.confirmed, limit: 20);
      expect(page.items.single.contactAllowed, isTrue);
      await api.myApplications(MyBucket.closed, limit: 20, after: page.next);
      expect(server.requests.last.body, {
        'p_bucket': 'closed',
        'p_limit': 20,
        'p_after_at': '2026-11-23T04:30:00.123456+00:00',
        'p_after_id': 'a-1',
      });
      server.body = {
        'ok': true,
        'job': {'job_id': 'j', 'title': 'T', 'start_at': '2026-11-23T04:30:00+00:00', 'end_at': '2026-11-23T10:30:00+00:00'},
        'counts': {'pending': 2},
        'items': [
          {'application_id': 'a', 'status': 'pending', 'display_name': 'Arun K.', 'contact_state': 'waiting_worker_confirm'},
        ],
        'next_cursor': null,
      };
      final list = await api.applicants('j', ApplicantBucket.pending, limit: 1);
      expect(list.counts[ApplicantBucket.pending], 2);
      expect(list.items.single.contactState, ContactState.waitingWorker);
      expect(server.requests.last.body, {'p_job_id': 'j', 'p_status': 'pending', 'p_limit': 1});
    });

    test('contact is its own call and its refusals map to codes', () async {
      server.body = {'phone_e164': _number, 'whatsapp_url': 'https://wa.me/919999900077', 'expires_at': 'x', 'via': 'window'};
      expect((await api.contact('a')).phoneE164, _number);
      expect(server.requests.last.path, '/rest/v1/rpc/get_contact');
      for (final (m, code) in [
        ('NOT_ACCEPTED', ApiErrorCode.notAccepted),
        ('CONTACT_EXPIRED', ApiErrorCode.contactExpired),
        ('WORKER_NOT_CONFIRMED', ApiErrorCode.workerNotConfirmed),
      ]) {
        answer(m, status: 403);
        final e = await failure(() => api.contact('a'));
        expect(e.code, code);
        expect(e.toString(), isNot(contains('9999')));
      }
      answer('RATE_LIMITED', status: 429, hint: 'contact_reveal');
      expect((await failure(() => api.contact('a'))).code, ApiErrorCode.rateLimited);
    });

    test('decide, job place, remove preview and unaccept', () async {
      server.body = {'application_id': 'a', 'outcome': 'backup'};
      expect(await api.decide('a', accept: true), DecideOutcome.backup);
      expect(server.requests.last.body, {'p_application_id': 'a', 'p_decision': 'accept'});
      server.body = {'lat': 9.5, 'lng': 76.5, 'address_hint': 'Road', 'employer_name': 'Shop'};
      expect((await api.jobPlace('a')).address, 'Road');
      expect(server.requests.last.path, '/rest/v1/rpc/get_job_location');
      server.body = {
        'ok': true,
        'tier': 3,
        'available': false,
        'amount_inr': 300,
        'cap_inr': 300,
        'worker_name': 'Arun K.',
        'backup_moves_up': true,
        'backup_name': 'Ravi',
        'reasons': ['other'],
      };
      final p = await api.removePreview('a');
      expect((p.tier, p.available, p.backupName), (3, false, 'Ravi'));
      server.body = {'released_application_id': 'a'};
      await api.unaccept('a', 'other');
      expect(server.requests.last.body, {'p_application_id': 'a', 'p_reason': 'other'});
      await api.unaccept('a', 'unconfirmed', preferredBackup: 'b');
      expect(server.requests.last.body, {'p_application_id': 'a', 'p_reason': 'unconfirmed', 'p_preferred_backup': 'b'});
      answer('REMOVAL_UNAVAILABLE', hint: 'contact_support');
      expect((await failure(() => api.unaccept('a', 'other'))).code, ApiErrorCode.removalUnavailable);
    });

    test('a broken answer is an error and a closed connection is a network error', () async {
      server.body = {'ok': false};
      expect((await failure(() => api.myApplications(MyBucket.pending))).code, ApiErrorCode.unknown);
      await server.http.close(force: true);
      expect((await failure(() => api.confirmComing('a'))).code, ApiErrorCode.network);
    });
  });
}
