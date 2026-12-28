import 'dart:convert';
import 'dart:io';

import 'package:find_my_work/data/employer/job_models.dart' show PayType;
import 'package:find_my_work/data/feed/feed_models.dart';
import 'package:find_my_work/data/feed/supabase_feed.dart';
import 'package:find_my_work/data/identity/api_error.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import 'feed_data_test.dart' show wireRow;

/// A tiny local HTTP server that plays PostgREST, so the REAL [SupabaseFeed]
/// is tested end to end on the wire (what it sends, how it maps answers), with
/// no Supabase stack and no mocking of the client.
class _Server {
  late final HttpServer http;
  final List<({String path, Map<String, dynamic>? body})> requests = [];
  int status = 200;
  Object? body = <Object>[];

  Future<void> start() async {
    http = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    http.listen((req) async {
      final text = await utf8.decoder.bind(req).join();
      Map<String, dynamic>? parsed;
      if (text.isNotEmpty) parsed = (jsonDecode(text) as Map).cast<String, dynamic>();
      requests.add((path: req.uri.path, body: parsed));
      req.response
        ..statusCode = status
        ..headers.contentType = ContentType.json
        ..write(jsonEncode(body));
      await req.response.close();
    });
  }

  sb.SupabaseClient client() => sb.SupabaseClient('http://127.0.0.1:${http.port}', 'test-publishable-key');

  Future<void> stop() => http.close(force: true);
}

void main() {
  late _Server server;
  late SupabaseFeed api;

  setUp(() async {
    server = _Server();
    await server.start();
    api = SupabaseFeed(server.client());
  });
  tearDown(() => server.stop());

  Future<ApiError> failure(Future<Object?> Function() call) async {
    try {
      await call();
    } on ApiError catch (e) {
      return e;
    }
    fail('expected an ApiError');
  }

  group('nearby_jobs on the wire (S3-51, S3-70)', () {
    test('sends the area id, the distance and the filters, never a coordinate', () async {
      server.body = [wireRow()];
      final rows = await api.nearbyJobs(
        const FeedQuery(
          areaId: 4,
          radiusM: 10000,
          dateFrom: '2026-11-22',
          dateTo: '2026-11-28',
          categories: ['cleaning', 'delivery'],
          payType: PayType.perHour,
          payMin: 100,
          cursor: FeedCursor(rank: 1, day: '2026-11-23', dist: 4950, id: 'abc'),
        ),
      );
      expect(rows.single.title, 'Waiter for a wedding');
      final r = server.requests.single;
      expect(r.path, '/rest/v1/rpc/nearby_jobs');
      final b = r.body!;
      expect(b.keys.toSet(), {
        'p_area_id',
        'p_radius_m',
        'p_date_from',
        'p_date_to',
        'p_category_slugs',
        'p_pay_type',
        'p_pay_min',
        'p_limit',
        'p_after_rank',
        'p_after_day',
        'p_after_dist',
        'p_after_id',
      });
      expect(jsonEncode(b).contains('lat'), isFalse);
      expect(jsonEncode(b).contains('lng'), isFalse);
      expect(b['p_area_id'], 4);
      expect(b['p_pay_type'], 'per_hour');
    });

    test('the farther call sends beyond, 50 km and limit 5, and keeps the filters', () async {
      await api.nearbyJobs(
        const FeedQuery(areaId: 1, radiusM: 50000, beyondM: 10000, limit: 5, categories: ['delivery']),
      );
      final b = server.requests.single.body!;
      expect((b['p_radius_m'], b['p_beyond_m'], b['p_limit']), (50000, 10000, 5));
      expect(b['p_category_slugs'], ['delivery']);
    });

    test('a first-page call with no filters sends only the area, distance and limit', () async {
      await api.nearbyJobs(const FeedQuery(areaId: 1, radiusM: 10000));
      expect(server.requests.single.body!.keys.toSet(), {'p_area_id', 'p_radius_m', 'p_limit'});
    });

    test('answers drop unknown keys and unknown rows', () async {
      server.body = [
        wireRow(extra: {'address_hint': 'ZZ-SENTINEL-12', 'employer_id': 'e1'}),
        {'job_id': 'broken'},
      ];
      final rows = await api.nearbyJobs(const FeedQuery(areaId: 1, radiusM: 10000));
      expect(rows.length, 1);
      expect(rows.single.toCacheJson().toString().contains('ZZ-SENTINEL'), isFalse);
    });

    test('SEEKER_PROFILE_REQUIRED, AREA_REQUIRED and INVALID_* map to codes by message, never text', () async {
      for (final (message, code) in [
        ('SEEKER_PROFILE_REQUIRED', ApiErrorCode.seekerProfileRequired),
        ('AREA_REQUIRED', ApiErrorCode.areaRequired),
        ('INVALID_CURSOR', ApiErrorCode.invalidCursor),
        ('INVALID_FILTER', ApiErrorCode.invalidFilter),
        ('INVALID_RADIUS', ApiErrorCode.invalidRadius),
      ]) {
        server
          ..status = 412
          ..body = {'code': 'PT412', 'message': message, 'hint': 'seeker', 'details': null};
        final e = await failure(() => api.nearbyJobs(const FeedQuery(areaId: 1, radiusM: 10000)));
        expect(e.code, code, reason: message);
      }
    });

    test('a server failure is a server error and a closed connection is a network error', () async {
      server
        ..status = 500
        ..body = {'message': 'boom'};
      expect(
        (await failure(() => api.nearbyJobs(const FeedQuery(areaId: 1, radiusM: 10000)))).code,
        ApiErrorCode.server,
      );
      await server.stop();
      expect(
        (await failure(() => api.nearbyJobs(const FeedQuery(areaId: 1, radiusM: 10000)))).code,
        ApiErrorCode.network,
      );
    });
  });

  group('get_job on the wire (S3-31)', () {
    test('asks for one job with the area id', () async {
      server.body = {
        ...wireRow(),
        'description': 'Serve at the counter',
        'requirements': 'Bring ID',
        'needed_count': 2,
        'backup_count': 0,
        'lat': 9.57,
        'lng': 76.55,
        'employer_business_type': 'shop',
      };
      final d = await api.getJob('11111111-1111-1111-1111-111111111111', areaId: 3);
      expect(d.description, 'Serve at the counter');
      expect(server.requests.single.path, '/rest/v1/rpc/get_job');
      expect(server.requests.single.body, {'p_job_id': '11111111-1111-1111-1111-111111111111', 'p_area_id': 3});
    });

    test('JOB_NOT_FOUND is one code, with no other detail, for every cause', () async {
      server
        ..status = 404
        ..body = {'code': 'PT404', 'message': 'JOB_NOT_FOUND', 'hint': null, 'details': null};
      final e = await failure(() => api.getJob('x', areaId: 1));
      expect(e.code, ApiErrorCode.jobNotFound);
      expect(e.toString(), 'ApiError(jobNotFound)');
    });
  });

  group('set_seeker_area and categories', () {
    test('saves the area by id only', () async {
      server.body = {'ok': true, 'area_id': 3};
      await api.setSeekerArea(3);
      expect(server.requests.single.path, '/rest/v1/rpc/set_seeker_area');
      expect(server.requests.single.body, {'p_area_id': 3});
    });

    test('INVALID_AREA keeps the old area (an error)', () async {
      server
        ..status = 422
        ..body = {'code': 'PT422', 'message': 'INVALID_AREA', 'hint': 'area', 'details': null};
      expect((await failure(() => api.setSeekerArea(99))).code, ApiErrorCode.invalidArea);
    });

    test('categories read the names from the table, in order', () async {
      server.body = [
        {'slug': 'delivery', 'label_en': 'Delivery helper', 'sort_order': 1},
        {'slug': 'tailoring', 'label_en': 'Tailoring helper', 'sort_order': 2},
      ];
      final list = await api.categories();
      expect([for (final c in list) c.labelEn], ['Delivery helper', 'Tailoring helper']);
    });
  });
}
