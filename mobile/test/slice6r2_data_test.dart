import 'dart:convert';
import 'dart:io';

import 'package:find_my_work/data/feed/feed_models.dart';
import 'package:find_my_work/data/identity/api_error.dart';
import 'package:find_my_work/data/work/supabase_work.dart';
import 'package:find_my_work/data/work/work_models.dart';
import 'package:find_my_work/features/reliability/reliability_parts.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

/// Slice 6 round 2 data layer (SLICE0_LOG "Slice 6 round 2 backend"): `get_my_standing`,
/// `blocked_reason`, `employer_late_reason`, the pause hint and the applicant label.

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

Map<String, dynamic> wireStanding(Map<String, dynamic> extra) => {
  'ok': true,
  'as_of': '2026-12-21T05:00:00+00:00',
  'step': 'good',
  'paused_until': null,
  'limits': {'one_active_booking': false, 'min_notice_hours': null, 'applications_paused': false},
  'rating': {'avg': 4.8, 'count': 6},
  'explain': {
    'step_code': 'good',
    'helps': ['attend', 'cancel_early', 'answer_still_coming'],
    'hurts': ['no_show', 'cancel_late', 'cancel_early'],
    'no_effect': ['first_cancel_in_30_days', 'employer_cancelled', 'moved_to_standby', 'unused_standby', 'declined_changed_job', 'disputed_no_show'],
    'older_events_count_less': true,
  },
  'disputable': <Object>[],
  ...extra,
};

Map<String, dynamic> wireJob(Map<String, dynamic> extra) => {
  'job_id': 'j-1',
  'title': 'Tea stall helper',
  'category_slug': 'catering_waiter',
  'pay_type': 'per_day',
  'pay_min_inr': 600,
  'pay_max_inr': 600,
  'start_at': '2026-12-22T04:00:00+00:00',
  'end_at': '2026-12-22T10:00:00+00:00',
  'listing_state': 'open',
  'spots_left': 2,
  'backup_spots_left': 0,
  'location_exposure': 'exact',
  'employer_label': 'Hotel Anand',
  'ist_day': '2026-12-22',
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

  group('get_my_standing', () {
    test('asks with no argument and reads the step, the limits, the rating and the lists', () async {
      s.body = wireStanding({
        'step': 'limited',
        'limits': {'one_active_booking': true, 'min_notice_hours': 24, 'applications_paused': false},
        'disputable': [
          {'application_id': 'a-1', 'job_title': 'Reception staff'},
        ],
      });
      final st = await api.standing();
      expect(s.requests.single.path, endsWith('/rpc/get_my_standing'));
      expect(s.requests.single.body, anyOf(isNull, isEmpty));
      expect(st.step, StandingStep.limited);
      expect((st.oneActiveBooking, st.minNoticeHours, st.applicationsPaused), (true, 24, false));
      expect((st.ratingAvg, st.ratingCount), (4.8, 6));
      expect(st.helps, ['attend', 'cancel_early', 'answer_still_coming']);
      expect(st.hurts.length, 3);
      expect(st.noEffect.length, 6);
      expect(st.disputable.single.jobTitle, 'Reception staff');
      expect(st.hasBanner, isTrue);
    });

    test('every step word; only low, limited and paused have a banner', () {
      for (final (w, step, banner) in [
        ('new', StandingStep.newWorker, false),
        ('good', StandingStep.good, false),
        ('low', StandingStep.low, true),
        ('limited', StandingStep.limited, true),
        ('paused', StandingStep.paused, true),
      ]) {
        final st = Standing.fromJson(wireStanding({'step': w}))!;
        expect(st.step, step, reason: w);
        expect(st.hasBanner, banner, reason: w);
      }
      expect(Standing.fromJson(wireStanding({'step': 'banned'})), isNull, reason: 'an unknown step is never guessed');
    });

    test('the pause end is read; at most three disputable slots; unknown shapes are dropped', () {
      final st = Standing.fromJson(
        wireStanding({
          'step': 'paused',
          'paused_until': '2026-12-28T05:00:00+00:00',
          'limits': {'applications_paused': true},
          'disputable': [for (var i = 0; i < 5; i++) {'application_id': 'a$i', 'job_title': 'J$i'}, 'junk', {'job_title': 'no id'}],
        }),
      )!;
      expect(st.pausedUntil, DateTime.utc(2026, 12, 28, 5));
      expect(st.applicationsPaused, isTrue);
      expect(st.disputable.length, 3);
    });

    test('a number the server must not send never reaches the model (score, event count, threshold)', () {
      final st = Standing.fromJson(wireStanding({'score': 0.41, 'event_count': 7, 'threshold': 0.45}))!;
      expect(st.toString().contains('0.41'), isFalse);
      expect(st.ratingCount, 6, reason: 'only the rating count exists');
    });

    test('no rating yet reads as none', () {
      final st = Standing.fromJson(wireStanding({'rating': {'avg': null, 'count': 0}}))!;
      expect((st.ratingAvg, st.ratingCount), (null, 0));
    });
  });

  group('blocked_reason and employer_late_reason', () {
    test('the three server codes are read on a feed row and on the detail; anything else is null', () {
      expect(FeedJob.fromJson(wireJob({'blocked_reason': 'RESTRICTED_ONE_BOOKING'}))!.blockedReason, BlockedReason.oneBooking);
      expect(FeedJob.fromJson(wireJob({'blocked_reason': 'RESTRICTED_SHORT_NOTICE'}))!.blockedReason, BlockedReason.shortNotice);
      expect(FeedJob.fromJson(wireJob({'blocked_reason': 'APPLICATIONS_PAUSED'}))!.blockedReason, BlockedReason.paused);
      expect(FeedJob.fromJson(wireJob({'blocked_reason': 'SOMETHING_NEW'}))!.blockedReason, isNull);
      expect(FeedJob.fromJson(wireJob({'blocked_reason': null}))!.blockedReason, isNull);
      expect(JobDetail.fromJson(wireJob({'blocked_reason': 'APPLICATIONS_PAUSED'}))!.job.blockedReason, BlockedReason.paused);
    });

    test('the three late reasons', () {
      for (final (w, r) in [('late_cancels', LateReason.lateCancels), ('unsettled_pay', LateReason.unsettledPay), ('both', LateReason.both)]) {
        expect(JobDetail.fromJson(wireJob({'employer_cancels_late': true, 'employer_late_reason': w}))!.lateReason, r, reason: w);
      }
      expect(JobDetail.fromJson(wireJob({'employer_late_reason': null}))!.lateReason, isNull);
      expect(JobDetail.fromJson(wireJob({'employer_late_reason': 'x'}))!.lateReason, isNull);
    });
  });

  group('the apply codes', () {
    test('the three codes keep their meaning and the pause hint is epoch seconds', () async {
      for (final (msg, code) in [
        ('RESTRICTED_SHORT_NOTICE', ApiErrorCode.restrictedShortNotice),
        ('RESTRICTED_ONE_BOOKING', ApiErrorCode.restrictedOneBooking),
        ('APPLICATIONS_PAUSED', ApiErrorCode.applicationsPaused),
      ]) {
        s.status = 403;
        s.body = {'code': 'PT403', 'message': msg, 'hint': '1798000000'};
        await expectLater(api.apply('j-1', const []), throwsA(isA<ApiError>().having((e) => e.code, msg, code)));
      }
      expect(pauseFromHint('1798000000'), DateTime.fromMillisecondsSinceEpoch(1798000000 * 1000, isUtc: true));
      expect(pauseFromHint(null), isNull);
      expect(pauseFromHint('soon'), isNull);
    });
  });

  group('what an employer sees of a worker', () {
    test('only New and Low reliability; a step word never reaches the model', () {
      ApplicantRow? row(Object? label) => ApplicantRow.fromJson({'application_id': 'a', 'status': 'pending', 'display_name': 'Arun K.', 'reliability_label': label});
      expect(row('new')!.pill, ReliabilityPill.fresh);
      expect(row('low')!.pill, ReliabilityPill.low);
      expect(row(null)!.pill, isNull);
      for (final w in ['limited', 'paused', 'good']) {
        expect(row(w)!.pill, isNull, reason: w);
      }
      expect(ReliabilityPill.values.map((p) => p.name).toSet(), {'fresh', 'low'});
    });
  });
}
