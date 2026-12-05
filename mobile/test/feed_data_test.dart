import 'dart:convert';
import 'dart:io';

import 'package:find_my_work/app/feed_providers.dart';
import 'package:find_my_work/data/employer/job_models.dart' show PayType;
import 'package:find_my_work/data/feed/feed_cache.dart';
import 'package:find_my_work/data/feed/feed_models.dart';
import 'package:find_my_work/data/feed/supabase_feed.dart';
import 'package:find_my_work/data/identity/api_error.dart';
import 'package:find_my_work/data/identity/models.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fakes.dart';

/// A feed row exactly as `nearby_jobs` sends it (the 24 keys of the contract).
Map<String, dynamic> wireRow({Map<String, dynamic> extra = const {}, Map<String, dynamic> over = const {}}) => {
  'job_id': '11111111-1111-1111-1111-111111111111',
  'title': 'Waiter for a wedding',
  'category_slug': 'catering_waiter',
  'pay_type': 'per_day',
  'pay_min_inr': 800,
  'pay_max_inr': 800,
  'start_at': '2026-11-23T04:30:00+00:00',
  'end_at': '2026-11-23T12:30:00+00:00',
  'listing_state': 'open',
  'spots_left': 2,
  'backup_spots_left': 0,
  'location_exposure': 'approx',
  'public_radius_m': 750,
  'distance_m': null,
  'band_lo_km': 4,
  'band_hi_km': 6,
  'area_id': 1,
  'area_name': 'Nagampadam',
  'employer_name': 'Home in Nagampadam',
  'employer_rating': null,
  'employer_rating_count': 0,
  'ist_day': '2026-11-23',
  'rescue_rank': 1,
  'sort_dist_m': 4950,
  ...extra,
  ...over,
};

void main() {
  group('feed parser (S3-45, S3-50: allow-list)', () {
    test('reads the 24 keys of the contract', () {
      final j = FeedJob.fromJson(wireRow())!;
      expect(j.title, 'Waiter for a wedding');
      expect(j.payType, PayType.perDay);
      expect(j.payInr, 800);
      expect(j.isApproximate, isTrue);
      expect(j.areaName, 'Nagampadam');
      expect(j.bandLoKm, 4);
      expect(j.cursor!.toParams(), {
        'p_after_rank': 1,
        'p_after_day': '2026-11-23',
        'p_after_dist': 4950,
        'p_after_id': '11111111-1111-1111-1111-111111111111',
      });
    });

    test('an extra key (address, phone, employer id, coordinates) is dropped and never stored', () {
      final j = FeedJob.fromJson(
        wireRow(
          extra: {
            'address_hint': 'ZZ-SENTINEL-12',
            'phone': '+919999900011',
            'employer_id': 'e-1',
            'lat': 9.57,
            'lng': 76.55,
          },
        ),
      )!;
      final cached = jsonEncode(j.toCacheJson());
      for (final bad in [
        'ZZ-SENTINEL-12',
        '9999900011',
        'e-1',
        'address',
        'phone',
        'employer_id',
        '"lat"',
        '"lng"',
        '9.57',
        '76.55',
      ]) {
        expect(cached.contains(bad), isFalse, reason: bad);
      }
      expect(j.toString(), isNot(contains('ZZ-SENTINEL')));
    });

    test('the cache copy holds the contract keys only, without sort_dist_m and without coordinates', () {
      final keys = FeedJob.fromJson(wireRow())!.toCacheJson().keys.toSet();
      expect(keys.length, 23);
      expect(keys, isNot(contains('sort_dist_m')));
      expect(keys.intersection({'lat', 'lng', 'employer_id', 'photo_path', 'address_text'}), isEmpty);
    });

    test('a row with a missing or unknown required value is dropped, the rest stay', () {
      final list = parseFeedResponse([
        wireRow(),
        wireRow(over: {'listing_state': 'mystery'}),
        wireRow(over: {'pay_type': 'weekly'}),
        wireRow(over: {'title': null}),
        'not a row',
      ]);
      expect(list.length, 1);
    });

    test('a response that is not a list is an error', () {
      expect(() => parseFeedResponse({'oops': 1}), throwsA(isA<ApiError>()));
    });

    test('an unknown exposure value is treated as approximate (private)', () {
      expect(FeedJob.fromJson(wireRow(over: {'location_exposure': 'whatever'}))!.isApproximate, isTrue);
    });
  });

  group('detail parser (28 keys)', () {
    Map<String, dynamic> wireDetail() =>
        {
            ...wireRow(),
            'description': 'Help serve guests.',
            'requirements': 'Neat clothes, Experience',
            'needed_count': 3,
            'backup_count': 1,
            'lat': 9.5712,
            'lng': 76.5513,
            'employer_business_type': null,
          }
          ..remove('ist_day')
          ..remove('sort_dist_m')
          ..remove('rescue_rank');

    test('reads description, requirements chips, counts and the published point', () {
      final d = parseDetailResponse(wireDetail());
      expect(d.description, 'Help serve guests.');
      expect(d.requirementItems, ['Neat clothes', 'Experience']);
      expect(d.neededCount, 3);
      expect(d.backupCount, 1);
      expect(d.lat, 9.5712);
      expect(d.businessType, isNull);
      expect(d.job.istDay, '2026-11-23');
    });

    test('an extra key never reaches the model', () {
      final d = parseDetailResponse({...wireDetail(), 'address_text': 'ZZ-SENTINEL-12', 'phone': '+919999900011'});
      expect(d.toString(), isNot(contains('ZZ-SENTINEL')));
      expect(jsonEncode(d.job.toCacheJson()), isNot(contains('ZZ-SENTINEL')));
    });

    test('a non-object answer is an error', () {
      expect(() => parseDetailResponse([1, 2]), throwsA(isA<ApiError>()));
    });
  });

  group('error codes (S3-16, S3-31)', () {
    test('every slice 3 code maps from the server message, never from text', () {
      expect(ApiErrorCode.fromServer('JOB_NOT_FOUND'), ApiErrorCode.jobNotFound);
      expect(ApiErrorCode.fromServer('SEEKER_PROFILE_REQUIRED'), ApiErrorCode.seekerProfileRequired);
      expect(ApiErrorCode.fromServer('AREA_REQUIRED'), ApiErrorCode.areaRequired);
      expect(ApiErrorCode.fromServer('INVALID_LIMIT'), ApiErrorCode.invalidLimit);
      expect(ApiErrorCode.fromServer('INVALID_CURSOR'), ApiErrorCode.invalidCursor);
      expect(ApiErrorCode.fromServer('INVALID_DATE_RANGE'), ApiErrorCode.invalidDateRange);
      expect(ApiErrorCode.fromServer('INVALID_FILTER'), ApiErrorCode.invalidFilter);
      expect(ApiErrorCode.fromServer('some new words'), ApiErrorCode.unknown);
    });
  });

  group('FeedConfig from get_public_config', () {
    test('reads the live limits.feed keys', () {
      final cfg = PublicConfig.fromJson({
        'versions': {'terms_version': '0.1', 'privacy_version': '0.1'},
        'limits': {
          'feed': {
            'page_size': 20,
            'page_max': 50,
            'radius_max_m': 50000,
            'min_minutes_before_start': 30,
            'thin_supply_threshold': 4,
            'farther_max': 5,
            'distance_options_km': [5, 10, 25, 50],
            'pay_min_options': {
              'per_day': [500, 700, 1000],
              'per_hour': [60, 100, 150],
              'fixed': [1000, 3000, 5000],
            },
          },
        },
      }).feed;
      expect(cfg.thinSupplyThreshold, 4);
      expect(cfg.fartherMax, 5);
      expect(cfg.anywhereKm, 50);
      expect(cfg.payMinOptions[PayType.perHour], [60, 100, 150]);
      expect(cfg.payMinOptions[PayType.fixed], [1000, 3000, 5000]);
    });

    test('a missing or broken block falls back to the plan defaults', () {
      expect(const FeedConfig().pageSize, 20);
      final cfg = FeedConfig.fromJson({'page_size': 'x', 'distance_options_km': []});
      expect(cfg.pageSize, 20);
      expect(cfg.distanceOptionsKm, [5, 10, 25, 50]);
    });
  });

  group('IST days (S3-10)', () {
    String range(FeedFilters f, DateTime now) {
      final (a, b) = FeedRules.dateRange(f, now);
      return '$a..$b';
    }

    test('Today, Tomorrow and Next 7 days mean Kottayam days at 23:50 IST', () {
      final now = DateTime.utc(2026, 11, 22, 18, 20); // 23:50 IST on the 22nd
      expect(range(const FeedFilters(day: DayChoice.today), now), '2026-11-22..2026-11-22');
      expect(range(const FeedFilters(day: DayChoice.tomorrow), now), '2026-11-23..2026-11-23');
      expect(range(const FeedFilters(day: DayChoice.next7), now), '2026-11-22..2026-11-28');
    });

    test('and at 00:10 IST the next day (still the 22nd in UTC)', () {
      final now = DateTime.utc(2026, 11, 22, 18, 40); // 00:10 IST on the 23rd
      expect(range(const FeedFilters(day: DayChoice.today), now), '2026-11-23..2026-11-23');
      expect(range(const FeedFilters(day: DayChoice.next7), now), '2026-11-23..2026-11-29');
    });

    test('the phone time zone does not change the answer (same instant, local or UTC)', () {
      final utc = DateTime.utc(2026, 11, 22, 18, 40);
      final local = utc.toLocal();
      expect(
        range(const FeedFilters(day: DayChoice.today), local),
        range(const FeedFilters(day: DayChoice.today), utc),
      );
    });

    test('Next 7 days rolls over a month end and a picked day is sent as that calendar day', () {
      final now = DateTime.utc(2026, 11, 28, 6);
      expect(range(const FeedFilters(day: DayChoice.next7), now), '2026-11-28..2026-12-04');
      expect(
        range(FeedFilters(day: DayChoice.picked, pickedDay: DateTime(2026, 12, 3)), now),
        '2026-12-03..2026-12-03',
      );
      expect(range(FeedFilters.none, now), 'null..null');
    });
  });

  group('the query the app sends (S3-70, S3-51)', () {
    test('sends an area id and a distance, never coordinates', () {
      final q = FeedRules.query(
        const FeedFilters(
          day: DayChoice.today,
          categories: {'delivery', 'cleaning'},
          payType: PayType.perDay,
          payMin: 700,
        ),
        areaId: 7,
        radiusKm: 10,
        now: feedNow,
        limit: 20,
      );
      final p = q.toParams();
      expect(p.keys, isNot(contains('p_lat')));
      expect(p.keys, isNot(contains('p_lng')));
      expect(p['p_area_id'], 7);
      expect(p['p_radius_m'], 10000);
      expect(p['p_category_slugs'], ['cleaning', 'delivery']);
      expect(p['p_pay_type'], 'per_day');
      expect(p['p_pay_min'], 700);
      expect(p['p_limit'], 20);
      expect(p.keys, isNot(contains('p_beyond_m')));
      expect(p.keys, isNot(contains('p_after_id')));
    });

    test('a minimum without a pay type is never sent', () {
      final q = FeedRules.query(const FeedFilters(payMin: 500), areaId: 1, radiusKm: 10, now: feedNow, limit: 20);
      expect(q.toParams().keys, isNot(contains('p_pay_min')));
    });

    test('the farther call keeps the filters and sets 50 km, beyond the distance already shown, limit 5', () {
      final q = FeedRules.query(
        const FeedFilters(categories: {'delivery'}),
        areaId: 1,
        radiusKm: 15,
        now: feedNow,
        limit: 5,
        radiusM: 50000,
        beyondM: 15000,
      );
      final p = q.toParams();
      expect(p['p_radius_m'], 50000);
      expect(p['p_beyond_m'], 15000);
      expect(p['p_limit'], 5);
      expect(p['p_category_slugs'], ['delivery']);
    });

    test('a page carries the four cursor values together', () {
      final last = testFeedJob(id: 'abc', sortDist: 3300);
      final p = FeedRules.query(
        FeedFilters.none,
        areaId: 1,
        radiusKm: 10,
        now: feedNow,
        limit: 20,
        cursor: last.cursor,
      ).toParams();
      expect([p['p_after_rank'], p['p_after_dist'], p['p_after_id']], [1, 3300, 'abc']);
      expect(p['p_after_day'], last.istDay);
    });
  });

  group('FeedFilters', () {
    test('groups are counted: day, work type, pay, a chosen distance', () {
      expect(FeedFilters.none.groupCount, 0);
      expect(const FeedFilters(day: DayChoice.today, categories: {'a'}).groupCount, 2);
      expect(const FeedFilters(payType: PayType.fixed, distanceKm: 5).groupCount, 2);
    });

    test('changing the pay type clears the amount, clear-all is the default', () {
      const f = FeedFilters(payType: PayType.perDay, payMin: 700);
      final g = f.copyWith(payType: PayType.perHour, clearPayMin: true);
      expect(g.payType, PayType.perHour);
      expect(g.payMin, isNull);
      expect(FeedFilters.none, const FeedFilters());
    });

    test('dropStarted removes cards whose start has passed', () {
      final rows = [testFeedJob(id: 'a', startHours: -1), testFeedJob(id: 'b', startHours: 1)];
      expect(FeedRules.dropStarted(rows, feedNow).map((r) => r.id), ['b']);
    });
  });

  group('file cache (S3-50, S3-60)', () {
    late Directory dir;
    late File file;
    late FileFeedCache cache;

    setUp(() {
      dir = Directory.systemTemp.createTempSync('fmw_cache_test');
      file = File('${dir.path}/c.json');
      cache = FileFeedCache(file);
    });
    tearDown(() => dir.deleteSync(recursive: true));

    test('writes and reads the first page, and keeps no coordinates or cursor values', () async {
      final rows = [testFeedJob(id: 'a'), testFeedJob(id: 'b', exposure: PlaceExposure.approx)];
      await cache.write(
        userId: 'u1',
        key: 'k',
        page: CachedFeed(
          savedAt: DateTime.utc(2026, 11, 22, 6),
          rows: rows,
          farther: [testFeedJob(id: 'f')],
        ),
      );
      final text = file.readAsStringSync();
      for (final bad in ['"lat"', '"lng"', 'sort_dist_m', 'employer_id', 'address', 'phone', 'photo_path']) {
        expect(text.contains(bad), isFalse, reason: bad);
      }
      final back = (await cache.read(userId: 'u1', key: 'k'))!;
      expect(back.rows.map((r) => r.id), ['a', 'b']);
      expect(back.farther.single.id, 'f');
      expect(back.rows[1].isApproximate, isTrue);
      expect(back.savedAt, DateTime.utc(2026, 11, 22, 6));
    });

    test('another user, another filter key, a clear and a broken file all read as nothing', () async {
      await cache.write(
        userId: 'u1',
        key: 'k',
        page: CachedFeed(savedAt: DateTime.utc(2026), rows: [testFeedJob()]),
      );
      expect(await cache.read(userId: 'u2', key: 'k'), isNull);
      expect(await cache.read(userId: 'u1', key: 'other'), isNull);
      file.writeAsStringSync('{ not json');
      expect(await cache.read(userId: 'u1', key: 'k'), isNull);
      await cache.write(
        userId: 'u1',
        key: 'k',
        page: CachedFeed(savedAt: DateTime.utc(2026), rows: [testFeedJob()]),
      );
      await cache.clear();
      expect(file.existsSync(), isFalse);
      expect(await cache.read(userId: 'u1', key: 'k'), isNull);
    });

    test('a new user replaces the old user data in the file', () async {
      await cache.write(
        userId: 'u1',
        key: 'k',
        page: CachedFeed(
          savedAt: DateTime.utc(2026),
          rows: [testFeedJob(id: 'mine')],
        ),
      );
      await cache.write(
        userId: 'u2',
        key: 'k',
        page: CachedFeed(
          savedAt: DateTime.utc(2026),
          rows: [testFeedJob(id: 'yours')],
        ),
      );
      expect(file.readAsStringSync(), isNot(contains('mine')));
    });
  });
}
