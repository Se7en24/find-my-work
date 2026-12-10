import 'dart:convert';
import 'dart:io';

import 'package:find_my_work/data/employer/job_models.dart';
import 'package:find_my_work/data/feed/feed_models.dart';
import 'package:find_my_work/data/identity/api_error.dart';
import 'package:find_my_work/data/identity/models.dart';
import 'package:find_my_work/data/work/supabase_work.dart';
import 'package:find_my_work/data/work/work_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

/// Slice 5a round 1 data layer: the allow-list parsers for the new answers, the
/// request bodies of the new calls (a local HTTP server plays PostgREST) and the
/// stable error codes. Shapes follow SLICE0_LOG "Slice 5a round 1".

const _number = '+919999900077';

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
  'bucket': 'closed',
  'status': 'job_cancelled',
  'applied_at': '2026-11-22T04:00:00+00:00',
  'decided_at': '2026-11-22T05:00:00+00:00',
  'job': {
    'title': 'Wedding waiter',
    'category_slug': 'catering_waiter',
    'pay_type': 'per_day',
    'pay_min_inr': 800,
    'pay_max_inr': 800,
    'start_at': '2026-11-23T04:30:00+00:00',
    'end_at': '2026-11-23T10:30:00+00:00',
    'job_status': 'cancelled',
    'under_review': false,
    'location_exposure': 'approx',
    'area_name': 'Kottayam',
  },
  'employer_name': 'Hotel Anand',
  'standby_position': null,
  'moved_up': false,
  'can_confirm': false,
  'confirmed_at': null,
  'cancel_action': null,
  'contact_allowed': true,
  'contact_expires_at': '2026-11-29T04:30:00+00:00',
  'notes': <String>[],
  'compensation_id': 'rec-1',
  'compensation_status': 'owed',
  'compensation_inr': 200,
  'outcome': null,
  'awaiting_completion': false,
  'completed_at': null,
  'closed_automatically': false,
  'rescue_day': '2026-11-23',
  'closed_reason': 'job_cancelled',
  'was_booked': true,
  ...extra,
};

void main() {
  group('my_applications: the 25 keys and the Done bucket', () {
    test('the money, outcome and rescue keys are read; the record id is not saved on the phone', () {
      final a = MyApplication.fromJson(wireApp({'phone_e164': _number, 'address_hint': 'ZZ-SENTINEL-12'}))!;
      expect(a.compensationStatus, CompState.owed);
      expect(a.compensationInr, 200);
      expect(a.compensationId, 'rec-1');
      expect(a.rescueDay, '2026-11-23');
      expect(a.closedReason, ClosedReason.jobCancelled);
      expect(a.isOwed, isTrue);
      expect(a.wasBooked, isTrue);
      final saved = jsonEncode(a.toCacheJson());
      expect(saved.contains('rec-1'), isFalse, reason: 'the record id');
      expect(saved.contains('"compensation_inr":200'), isTrue, reason: 'own amount only');
      for (final bad in ['9999900077', 'ZZ-SENTINEL', 'phone', 'address']) {
        expect(saved.contains(bad), isFalse, reason: bad);
      }
      final back = MyApplication.fromJson(jsonDecode(saved))!;
      expect((back.compensationStatus, back.compensationInr, back.rescueDay), (CompState.owed, 200, '2026-11-23'));
    });

    test('done bucket and attendance outcome', () {
      final done = MyApplication.fromJson(wireApp({'bucket': 'done', 'status': 'no_show', 'outcome': 'no_show', 'closed_reason': null, 'compensation_status': null}))!;
      expect(done.bucket, MyBucket.done);
      expect(done.outcome, AttendanceOutcome.noShow);
      final auto = MyApplication.fromJson(wireApp({'bucket': 'done', 'status': 'accepted', 'outcome': 'not_marked', 'closed_automatically': true}))!;
      expect(auto.outcome, AttendanceOutcome.notMarked);
      expect(auto.closedAutomatically, isTrue);
      expect(MyBucket.parse('done'), MyBucket.done);
    });

    test('a confirmed booking whose job ended carries awaiting_completion', () {
      final a = MyApplication.fromJson(wireApp({'bucket': 'confirmed', 'status': 'accepted', 'awaiting_completion': true, 'closed_reason': null}))!;
      expect(a.awaitingCompletion, isTrue);
    });

    test('an unknown status word or reason is ignored, never shown', () {
      final a = MyApplication.fromJson(wireApp({'compensation_status': 'weird', 'closed_reason': 'other_thing'}))!;
      expect(a.compensationStatus, isNull);
      expect(a.closedReason, isNull);
    });
  });

  group('list_applicants: marks and the job header', () {
    test('attendance, the correction time and the header flags', () {
      final page = ApplicantsPage.fromJson({
        'ok': true,
        'job': {
          'job_id': 'p1',
          'title': 'Wedding waiter',
          'status': 'completed',
          'start_at': '2026-11-22T04:30:00+00:00',
          'end_at': '2026-11-22T10:30:00+00:00',
          'needed_count': 2,
          'confirmed_count': 2,
          'backup_count': 0,
          'backup_filled': 0,
          'under_review': false,
          'completed_at': '2026-11-22T12:00:00+00:00',
          'auto_closed': false,
          'can_complete': false,
          'auto_complete_at': null,
        },
        'counts': {'pending': 0, 'confirmed': 2, 'backup': 0, 'closed': 0},
        'items': [
          {'application_id': 'a1', 'status': 'attended', 'display_name': 'Arun K.', 'attendance': 'attended', 'attendance_marked_at': '2026-11-22T12:00:00+00:00', 'can_correct_until': '2026-11-24T12:00:00+00:00', 'disputed': false, 'contact_state': 'none', 'user_id': 'secret'},
          {'application_id': 'a2', 'status': 'no_show', 'display_name': 'Anu M.', 'attendance': 'no_show', 'can_correct_until': null},
        ],
        'next_cursor': null,
      })!;
      expect(page.job.completedAt, DateTime.utc(2026, 11, 22, 12));
      expect((page.job.autoClosed, page.job.canComplete), (false, false));
      expect(page.job.autoCompleteAt, isNull);
      expect(page.items[0].attendance, AttendanceOutcome.attended);
      expect(page.items[0].canCorrectUntil, DateTime.utc(2026, 11, 24, 12));
      expect(page.items[1].attendance, AttendanceOutcome.noShow);
      expect(page.items[1].canCorrectUntil, isNull);
      expect(page.counts[ApplicantBucket.confirmed], 2);
    });

    test('can_complete and auto_complete_at are read as the server sends them', () {
      final job = ApplicantJob.fromJson({
        'job_id': 'p1',
        'title': 'x',
        'start_at': '2026-11-22T04:30:00+00:00',
        'end_at': '2026-11-22T10:30:00+00:00',
        'can_complete': true,
        'auto_complete_at': '2026-11-25T10:30:00+00:00',
      })!;
      expect(job.canComplete, isTrue);
      expect(job.autoCompleteAt, DateTime.utc(2026, 11, 25, 10, 30));
    });
  });

  group('my_compensation', () {
    Map<String, dynamic> wire() => {
      'ok': true,
      'as_of': '2026-11-22T06:00:00+00:00',
      'worker': {
        'owed_total_inr': 200,
        'owed_count': 1,
        'items': [
          {'record_id': 'r1', 'application_id': 'a1', 'job_title': 'Wedding waiter', 'job_start_at': '2026-11-22T04:30:00+00:00', 'employer_name': 'Hotel Anand', 'amount_inr': 200, 'state': 'owed', 'created_at': '2026-11-22T05:00:00+00:00', 'contact_until': '2026-11-29T05:00:00+00:00', 'auto_settles_at': '2026-11-29T05:00:00+00:00', 'contact_allowed': true, 'can_settle': true, 'settled_at': null, 'phone_e164': _number},
          {'record_id': 'r2', 'application_id': 'a2', 'job_title': 'Other', 'employer_name': 'Shop', 'amount_inr': null, 'state': 'under_review', 'contact_allowed': false, 'can_settle': false},
          {'record_id': 'r3', 'application_id': 'a3', 'job_title': 'Gone', 'employer_name': 'Shop', 'amount_inr': 100, 'state': 'waived'},
        ],
      },
      'employer': {
        'owed_total_inr': 600,
        'owed_count': 3,
        'posting_blocked': true,
        'flagged_review_count': 1,
        'cancels_late': true,
        'items': [
          {'record_id': 'e1', 'application_id': 'b1', 'job_id': 'p1', 'job_title': 'Wedding waiter', 'job_start_at': '2026-11-22T04:30:00+00:00', 'worker_name': 'Arun K.', 'amount_inr': 200, 'state': 'employer_says_paid', 'contact_state': 'waiting_worker_confirm', 'can_mark_paid': false, 'created_at': '2026-11-22T05:00:00+00:00'},
          {'record_id': 'e2', 'application_id': 'b2', 'job_id': 'p1', 'job_title': 'Wedding waiter', 'worker_name': 'Anu M.', 'amount_inr': 200, 'state': 'owed', 'contact_state': 'available', 'can_mark_paid': true},
        ],
      },
    };

    test('both blocks are read; a state the app does not know (waived) is dropped; nothing keeps a phone', () {
      final c = MyCompensation.fromJson(wire())!;
      expect(c.worker.owedTotalInr, 200);
      expect(c.worker.items.map((i) => i.state), [CompState.owed, CompState.underReview]);
      expect(c.worker.items.first.contactAllowed, isTrue);
      expect(c.worker.items.last.amountInr, isNull);
      final e = c.employer!;
      expect((e.postingBlocked, e.cancelsLate, e.flaggedReviewCount), (true, true, 1));
      expect(e.items.map((i) => i.contactState), [ContactState.waitingWorker, ContactState.available]);
      expect(e.open, hasLength(2));
      expect(e.items.first.firstName, 'Arun');
      expect(c.toString().contains('9999900077'), isFalse);
    });

    test('no employer space: the employer block is null', () {
      final w = wire()..['employer'] = null;
      expect(MyCompensation.fromJson(w)!.employer, isNull);
    });

    test('a broken answer is not a result', () {
      expect(MyCompensation.fromJson({'ok': false}), isNull);
      expect(MyCompensation.fromJson('x'), isNull);
    });
  });

  group('get_job_cancel_preview', () {
    test('the cost, the counts and the worker lines', () {
      final p = JobCancelPreview.fromJson({
        'ok': true,
        'tier': 2,
        'hours_to_start': 5.5,
        'confirmed_count': 2,
        'backup_count': 1,
        'pending_count': 3,
        'percent': 25,
        'base_inr': 800,
        'is_hourly': false,
        'per_worker_inr': 200,
        'total_inr': 400,
        'cap_inr': 300,
        'emergency_available': false,
        'will_block_posting': true,
        'logged_on_record': true,
        'next_tier_at': '2026-11-22T10:00:00+00:00',
        'workers': [
          {'display_name': 'Arun K.', 'amount_inr': 200, 'application_id': 'secret'},
          {'display_name': 'Anu M.', 'amount_inr': 200},
        ],
      })!;
      expect((p.tier, p.confirmedCount, p.backupCount, p.pendingCount), (2, 2, 1, 3));
      expect((p.perWorkerInr, p.totalInr, p.capInr), (200, 400, 300));
      expect((p.emergencyAvailable, p.owes), (false, true));
      expect(p.workers.map((w) => (w.name, w.amountInr)), [('Arun K.', 200), ('Anu M.', 200)]);
    });

    test('nobody confirmed owes nothing at any tier', () {
      final p = JobCancelPreview.fromJson({'ok': true, 'tier': 0, 'confirmed_count': 0})!;
      expect(p.owes, isFalse);
    });

    test('a missing tier or a refusal is not a preview', () {
      expect(JobCancelPreview.fromJson({'ok': true}), isNull);
      expect(JobCancelPreview.fromJson({'ok': false, 'tier': 1}), isNull);
    });

    test('cancel_job and unaccept_worker answers', () {
      final c = CancelJobResult.fromJson({'status': 'cancelled', 'tier': 2, 'compensation_per_worker_inr': 200, 'under_review': true});
      expect((c.tier, c.perWorkerInr, c.underReview), (2, 200, true));
      final u = UnacceptResult.fromJson({'released_application_id': 'a', 'tier': 3, 'compensation_inr': 300, 'under_review': false});
      expect((u.tier, u.compensationInr, u.underReview), (3, 300, false));
    });
  });

  group('get_me posting block and get_job', () {
    test('the employer block carries the owed total, the count, the block and the band', () {
      final me = Me.fromJson({
        'user_id': 'u',
        'next_step': 'home',
        'can_use_app': true,
        'display_name': 'x',
        'active_mode': 'employer',
        'spaces': {'seeker': false, 'employer': true},
        'employer': {'business_name': 'Hotel', 'business_type': 'restaurant', 'area_id': 1, 'owed_total_inr': 600, 'owed_count': 3, 'posting_blocked': true, 'cancels_late': true},
      });
      final e = me.employer!;
      expect((e.owedTotalInr, e.owedCount, e.postingBlocked, e.cancelsLate), (600, 3, true, true));
    });

    test('an older answer without the block reads as nothing owed', () {
      final me = Me.fromJson({
        'user_id': 'u',
        'next_step': 'home',
        'can_use_app': true,
        'display_name': 'x',
        'active_mode': 'employer',
        'spaces': {'seeker': false, 'employer': true},
        'employer': {'business_name': 'Hotel', 'business_type': 'restaurant', 'area_id': 1},
      });
      expect((me.employer!.owedTotalInr, me.employer!.postingBlocked, me.employer!.cancelsLate), (0, false, false));
    });

    test('my own posts read the completion and the auto-close columns', () {
      final p = MyPost.fromRow({
        'id': 'p1',
        'category_slug': 'cleaning',
        'title': 'T',
        'description': '',
        'requirements': '',
        'pay_type': 'per_day',
        'pay_min_inr': 800,
        'start_at': '2026-11-22T04:30:00+00:00',
        'end_at': '2026-11-22T10:30:00+00:00',
        'needed_count': 1,
        'backup_count': 0,
        'confirmed_count': 1,
        'backup_filled': 0,
        'status': 'completed',
        'moderation_status': 'clear',
        'cancel_reason_code': null,
        'site_kind': 'business_premises',
        'location_exposure': 'approx',
        'created_at': '2026-11-20T04:30:00+00:00',
        'completed_at': '2026-11-23T10:30:00+00:00',
        'auto_closed': true,
      })!;
      expect((p.status, p.autoClosed, p.completedAt), (PostStatus.ended, true, DateTime.utc(2026, 11, 23, 10, 30)));
      expect(MyPost.selectColumns, contains('completed_at,auto_closed'));
    });

    test('get_job: employer_cancels_late is a yes or no', () {
      final base = {
        'job_id': 'j',
        'title': 'T',
        'description': '',
        'requirements': '',
        'category_slug': 'cleaning',
        'pay_type': 'per_day',
        'pay_min_inr': 800,
        'start_at': '2026-11-22T04:30:00+00:00',
        'end_at': '2026-11-22T10:30:00+00:00',
        'needed_count': 1,
        'backup_count': 0,
        'listing_state': 'open',
        'ist_day': '2026-11-22',
      };
      expect(JobDetail.fromJson({...base, 'employer_cancels_late': true})?.employerCancelsLate, isTrue);
      expect(JobDetail.fromJson({...base, 'employer_cancels_late': false})?.employerCancelsLate, isFalse);
      expect(JobDetail.fromJson(base)?.employerCancelsLate, isFalse);
    });
  });

  group('error codes', () {
    test('the 5a codes map by their message; COMPENSATION_OWED keeps its hint', () {
      for (final (message, code) in [
        ('NOT_ENDED', ApiErrorCode.notEnded),
        ('ATTENDANCE_INCOMPLETE', ApiErrorCode.attendanceIncomplete),
        ('CORRECTION_WINDOW_CLOSED', ApiErrorCode.correctionWindowClosed),
        ('COMPENSATION_OWED', ApiErrorCode.compensationOwed),
        ('INVALID_PAYLOAD', ApiErrorCode.invalidPayload),
        ('INVALID_STATE', ApiErrorCode.invalidState),
        ('JOB_STARTED', ApiErrorCode.jobStarted),
        ('REMOVAL_UNAVAILABLE', ApiErrorCode.removalUnavailable),
      ]) {
        expect(ApiErrorCode.fromServer(message), code, reason: message);
      }
      expect(const ApiError(ApiErrorCode.compensationOwed, hint: 'owed_inr:600').toString(), 'ApiError(compensationOwed:owed_inr:600)');
    });
  });

  group('SupabaseWork on the wire (slice 5a)', () {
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

    test('get_job_cancel_preview names only the job; a started job is INVALID_STATE', () async {
      server.body = {'ok': true, 'tier': 1, 'confirmed_count': 1};
      final p = await api.jobCancelPreview('job-1');
      expect(p.tier, 1);
      expect(server.requests.last.path, '/rest/v1/rpc/get_job_cancel_preview');
      expect(server.requests.last.body, {'p_job_id': 'job-1'});
      answer('INVALID_STATE');
      expect((await failure(() => api.jobCancelPreview('job-1'))).code, ApiErrorCode.invalidState);
      answer('NOT_FOUND', status: 404);
      expect((await failure(() => api.jobCancelPreview('job-1'))).code, ApiErrorCode.notFound);
    });

    test('cancel_job sends the job and the reason code only', () async {
      server.body = {'status': 'cancelled', 'tier': 2, 'compensation_per_worker_inr': 200, 'under_review': false};
      final r = await api.cancelJob('job-1', 'weather');
      expect((r.tier, r.perWorkerInr), (2, 200));
      expect(server.requests.last.path, '/rest/v1/rpc/cancel_job');
      expect(server.requests.last.body, {'p_job_id': 'job-1', 'p_reason_code': 'weather'});
      answer('JOB_STARTED');
      expect((await failure(() => api.cancelJob('job-1', 'weather'))).code, ApiErrorCode.jobStarted);
    });

    test('unaccept_worker sends the reason (and the preferred backup for a swap) and reads the money', () async {
      server.body = {'released_application_id': 'a', 'worker_status': 'released', 'tier': 2, 'compensation_inr': 200, 'under_review': false};
      final r = await api.unaccept('a', 'not_responding');
      expect((r.compensationInr, r.underReview), (200, false));
      expect(server.requests.last.body, {'p_application_id': 'a', 'p_reason': 'not_responding'});
      await api.unaccept('a', 'unconfirmed', preferredBackup: 'b');
      expect(server.requests.last.body, {'p_application_id': 'a', 'p_reason': 'unconfirmed', 'p_preferred_backup': 'b'});
    });

    test('my_compensation takes no arguments and the two settle calls name only the record', () async {
      server.body = {'ok': true, 'worker': {'items': []}, 'employer': null};
      final c = await api.myCompensation();
      expect(c.employer, isNull);
      expect(server.requests.last.path, '/rest/v1/rpc/my_compensation');
      expect(server.requests.last.body, <String, dynamic>{});
      server.body = {'status': 'employer_marked_paid', 'changed': true};
      await api.markCompensationPaid('rec-1');
      expect(server.requests.last.path, '/rest/v1/rpc/employer_mark_compensation_paid');
      expect(server.requests.last.body, {'p_record_id': 'rec-1'});
      server.body = {'status': 'received', 'changed': false};
      await api.confirmCompensationReceived('rec-1');
      expect(server.requests.last.path, '/rest/v1/rpc/confirm_compensation_received');
      expect(server.requests.last.body, {'p_record_id': 'rec-1'});
      answer('INVALID_STATE');
      expect((await failure(() => api.markCompensationPaid('rec-1'))).code, ApiErrorCode.invalidState);
      answer('NOT_FOUND', status: 404);
      expect((await failure(() => api.confirmCompensationReceived('rec-1'))).code, ApiErrorCode.notFound);
    });

    test('complete_job sends every mark in one call; its refusals map to codes', () async {
      server.body = {'job_id': 'job-1', 'status': 'completed'};
      await api.completeJob('job-1', const [
        AttendanceEntry(applicationId: 'a1', attended: true),
        AttendanceEntry(applicationId: 'a2', attended: false),
      ]);
      expect(server.requests.last.path, '/rest/v1/rpc/complete_job');
      expect(server.requests.last.body, {
        'p_job_id': 'job-1',
        'p_attendance': [
          {'application_id': 'a1', 'attended': true},
          {'application_id': 'a2', 'attended': false},
        ],
      });
      answer('NOT_ENDED');
      expect((await failure(() => api.completeJob('job-1', const []))).code, ApiErrorCode.notEnded);
      answer('ATTENDANCE_INCOMPLETE', status: 422);
      expect((await failure(() => api.completeJob('job-1', const []))).code, ApiErrorCode.attendanceIncomplete);
      answer('INVALID_PAYLOAD', status: 422);
      expect((await failure(() => api.completeJob('job-1', const []))).code, ApiErrorCode.invalidPayload);
    });

    test('mark_attendance sends one worker and one answer; the closed window has its own code', () async {
      server.body = {'status': 'no_show'};
      await api.markAttendance('a1', attended: false);
      expect(server.requests.last.path, '/rest/v1/rpc/mark_attendance');
      expect(server.requests.last.body, {'p_application_id': 'a1', 'p_attended': false});
      answer('CORRECTION_WINDOW_CLOSED');
      expect((await failure(() => api.markAttendance('a1', attended: true))).code, ApiErrorCode.correctionWindowClosed);
    });

    test('a closed connection is a network error, with no body kept in the message', () async {
      await server.http.close(force: true);
      final e = await failure(() => api.myCompensation());
      expect(e.code, ApiErrorCode.network);
      expect(e.toString(), 'ApiError(network)');
    });
  });
}
