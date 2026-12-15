import 'dart:convert';
import 'dart:io';

import 'package:find_my_work/data/alerts/alert_models.dart';
import 'package:find_my_work/data/alerts/alerts_store.dart';
import 'package:find_my_work/data/alerts/supabase_alerts.dart';
import 'package:find_my_work/data/identity/api_error.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

/// Slice 5b-1 data layer: the request bodies of the seven new calls (a local
/// HTTP server plays PostgREST), the allow-list parsers and the saved copy.
/// Shapes follow SLICE0_LOG "Slice 5b-1 backend".

const _token = 'tok_ABCDEF0123456789:fake-device';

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

Map<String, dynamic> wireRow(String id, String type, {String space = 'seeker', Map<String, dynamic>? payload, Object? readAt}) => {
  'id': id,
  'type': type,
  'space': space,
  'payload': payload ?? <String, dynamic>{},
  'created_at': '2026-12-15T05:00:00+00:00',
  'read_at': readAt,
};

void main() {
  late _Server s;
  late SupabaseAlerts api;

  setUp(() async {
    s = _Server();
    await s.start();
    api = SupabaseAlerts(s.client());
  });
  tearDown(() => s.http.close(force: true));

  group('list_notifications', () {
    test('asks for one space, 30 a page, and the cursor pair on the next page', () async {
      s.body = {'items': <Object>[], 'has_more': false, 'next_before': null, 'next_before_id': null};
      await api.list(AlertSpace.employer);
      await api.list(AlertSpace.seeker, after: const AlertCursor('2026-12-15T05:00:00+00:00', 'id-9'));
      expect(s.requests[0].path, endsWith('/rpc/list_notifications'));
      expect(s.requests[0].body, {'p_limit': 30, 'p_space': 'employer'});
      expect(s.requests[1].body, {'p_limit': 30, 'p_space': 'seeker', 'p_before': '2026-12-15T05:00:00+00:00', 'p_before_id': 'id-9'});
    });

    test('parses rows, the cursor and has_more', () async {
      s.body = {
        'items': [wireRow('a', 'application_accepted', payload: {'job_id': 'j1', 'application_id': 'p1'}), wireRow('b', 'confirm_attendance', payload: {'kind': 'prompt'}, readAt: '2026-12-15T06:00:00+00:00')],
        'has_more': true,
        'next_before': '2026-12-15T05:00:00+00:00',
        'next_before_id': 'b',
      };
      final page = await api.list(AlertSpace.seeker);
      expect(page.items.map((i) => i.type), [AlertType.applicationAccepted, AlertType.confirmAttendance]);
      expect(page.items[0].unread, isTrue);
      expect(page.items[1].unread, isFalse);
      expect(page.items[1].kind, 'prompt');
      expect(page.hasMore, isTrue);
      expect(page.next?.beforeId, 'b');
    });

    test('a row keeps only allow-listed scalar payload keys; a phone, a name or an address is dropped', () {
      final row = AlertEntry.fromJson(
        wireRow('a', 'job_cancelled', payload: {
          'job_id': 'j1',
          'tier': 2,
          'phone': '+919999900077',
          'worker_name': 'Arun K.',
          'address': 'Main Road, Kottayam',
          'reason': 'emergency',
          'nested': {'job_id': 'x'},
          'list': [1, 2],
        }),
      )!;
      expect(row.payload.keys.toSet(), {'job_id', 'tier', 'reason'});
      expect(jsonEncode(row.toJson()).contains('9999900077'), isFalse);
      expect(jsonEncode(row.toJson()).contains('Arun'), isFalse);
    });

    test('an unknown type reads as unknown, a row without an id, a space or a time is dropped', () {
      expect(AlertEntry.fromJson(wireRow('a', 'something_new'))!.type, AlertType.unknown);
      expect(AlertEntry.fromJson({'type': 'job_held', 'space': 'employer', 'created_at': '2026-12-15T05:00:00+00:00'}), isNull);
      expect(AlertEntry.fromJson(wireRow('a', 'job_held', space: 'admin')), isNull);
      expect(AlertEntry.fromJson({...wireRow('a', 'job_held'), 'created_at': 'soon'}), isNull);
    });

    test('every type the server writes is known to the app', () {
      const wire = [
        'application_received', 'application_accepted', 'application_rejected', 'application_withdrawn', 'application_backup',
        'backup_promoted', 'backup_released', 'confirm_attendance', 'worker_unconfirmed', 'worker_unaccepted', 'job_cancelled',
        'job_edited', 'job_edit_reconfirm', 'job_reminder', 'job_held', 'job_removed', 'mark_attendance_reminder', 'job_auto_completed',
        'paid_prompt', 'paid_reminder', 'rate_prompt', 'rating_revealed', 'compensation_owed', 'compensation_paid_prompt',
        'compensation_received', 'compensation_reminder', 'same_day_rescue', 'dispute_opened', 'applications_paused',
        'saved_search_match', 'account_notice', 'job_published', 'employer_approved', 'employer_refused', 'employer_call_missed',
        'hiring_paused', 'hiring_resumed',
      ];
      for (final w in wire) {
        expect(AlertType.parse(w), isNot(AlertType.unknown), reason: w);
      }
    });

    test('a server error becomes a stable code, never the server text', () async {
      s.status = 422;
      s.body = {'code': 'PT422', 'message': 'INVALID_LIMIT', 'hint': 'limit'};
      await expectLater(api.list(AlertSpace.seeker), throwsA(isA<ApiError>()));
    });
  });

  group('unread_count', () {
    test('reads both spaces; a missing key reads as zero', () async {
      s.body = {'total': 5, 'seeker': 3, 'employer': 2};
      final c = await api.unread();
      expect(s.requests.single.path, endsWith('/rpc/unread_count'));
      expect((c.seeker, c.employer, c.total), (3, 2, 5));
      s.body = {'seeker': 1};
      expect((await api.unread()).employer, 0);
    });
  });

  group('mark read and delete', () {
    test('ids go as p_ids; all goes as p_up_to with the space', () async {
      s.body = {'ok': true, 'changed': 1};
      await api.markRead(['a', 'b']);
      await api.markAllRead(AlertSpace.employer, DateTime.utc(2026, 12, 15, 5));
      expect(s.requests[0].body, {'p_ids': ['a', 'b']});
      expect(s.requests[1].body, {'p_up_to': '2026-12-15T05:00:00.000Z', 'p_space': 'employer'});
    });

    test('more than 100 ids go in calls of 100', () async {
      s.body = {'ok': true, 'changed': 1};
      await api.markRead([for (var i = 0; i < 230; i++) 'id$i']);
      expect(s.requests.map((r) => (r.body!['p_ids'] as List).length), [100, 100, 30]);
    });

    test('delete goes as p_ids and an empty list makes no call', () async {
      s.body = {'ok': true, 'deleted': 1};
      await api.delete(['a']);
      await api.delete([]);
      expect(s.requests.length, 1);
      expect(s.requests.single.path, endsWith('/rpc/delete_notifications'));
      expect(s.requests.single.body, {'p_ids': ['a']});
    });
  });

  group('rescue_jobs', () {
    test('a window with jobs, a window with none (the "no jobs open" note) and no window', () async {
      s.body = {
        'day': '2026-12-16',
        'items': [
          {'job_id': 'j1', 'title': 'Tea stall helper', 'start_at': '2026-12-16T04:00:00+00:00', 'employer_name': 'Hotel Anand', 'phone': '+919999900077'},
        ],
      };
      var r = await api.rescue();
      expect(s.requests.last.body, {'p_limit': 20});
      expect(r.day, '2026-12-16');
      expect(r.jobs.single.title, 'Tea stall helper');
      s.body = {'day': '2026-12-16', 'items': <Object>[]};
      r = await api.rescue();
      expect(r.hasWindow, isTrue);
      expect(r.jobs, isEmpty);
      s.body = {'day': null, 'items': <Object>[]};
      expect((await api.rescue()).hasWindow, isFalse);
    });
  });

  group('register_device and unregister_device', () {
    test('the token, the platform, the version and the switch go; a null switch is not sent', () async {
      s.body = {'ok': true, 'show_details': false};
      final shown = await api.registerDevice(_token, platform: 'android', appVersion: '1.0.0+1', showDetails: false);
      expect(shown, isFalse);
      expect(s.requests.last.path, endsWith('/rpc/register_device'));
      expect(s.requests.last.body, {'p_token': _token, 'p_platform': 'android', 'p_app_version': '1.0.0+1', 'p_show_details': false});
      await api.registerDevice(_token, platform: 'android');
      expect(s.requests.last.body, {'p_token': _token, 'p_platform': 'android'});
    });

    test('unregister sends only the token', () async {
      s.body = {'ok': true, 'removed': true};
      await api.unregisterDevice(_token);
      expect(s.requests.single.body, {'p_token': _token});
    });

    test('an error about the token never carries the token', () async {
      s.status = 422;
      s.body = {'code': 'PT422', 'message': 'INVALID_TOKEN', 'details': 'bad $_token'};
      try {
        await api.registerDevice(_token, platform: 'android');
        fail('should throw');
      } on ApiError catch (e) {
        expect(e.toString().contains(_token), isFalse);
        expect(e.hint ?? '', isNot(contains(_token)));
      }
    });
  });

  group('the saved copy on the phone', () {
    test('holds only the allow-listed fields, is per user, and is gone after clear', () async {
      final dir = await Directory.systemTemp.createTemp('fmw_alerts');
      addTearDown(() => dir.delete(recursive: true));
      final file = File('${dir.path}/c.json');
      final cache = FileAlertsCache(file);
      final row = AlertEntry.fromJson(wireRow('a', 'application_accepted', payload: {'job_id': 'j1', 'phone': '+919999900077'}))!;
      await cache.write('u1', AlertSpace.seeker, SavedAlerts(savedAt: DateTime.utc(2026, 12, 15), items: [row], hasMore: true, next: const AlertCursor('t', 'a')));
      final text = file.readAsStringSync();
      expect(text.contains('9999900077'), isFalse);
      final back = await cache.read('u1', AlertSpace.seeker);
      expect(back!.items.single.id, 'a');
      expect(back.hasMore, isTrue);
      expect(back.next?.beforeId, 'a');
      expect(await cache.read('u2', AlertSpace.seeker), isNull, reason: 'another user never reads it');
      expect(await cache.read('u1', AlertSpace.employer), isNull);
      await cache.clear();
      expect(file.existsSync(), isFalse);
      expect(await cache.read('u1', AlertSpace.seeker), isNull);
    });

    test('a second user writing drops the first user entries', () async {
      final dir = await Directory.systemTemp.createTemp('fmw_alerts');
      addTearDown(() => dir.delete(recursive: true));
      final cache = FileAlertsCache(File('${dir.path}/c.json'));
      final saved = SavedAlerts(savedAt: DateTime.utc(2026, 12, 15), items: const []);
      await cache.write('u1', AlertSpace.seeker, saved);
      await cache.write('u2', AlertSpace.seeker, saved);
      expect(await cache.read('u1', AlertSpace.seeker), isNull);
      expect(await cache.read('u2', AlertSpace.seeker), isNotNull);
    });

    test('settings kept on the phone are per user', () async {
      final dir = await Directory.systemTemp.createTemp('fmw_prefs');
      addTearDown(() => dir.delete(recursive: true));
      final prefs = FileAlertPrefs(File('${dir.path}/p.json'));
      await prefs.set('u1', 'show_details', false);
      await prefs.set('u1', 'perm_asks', 1);
      expect(await prefs.get('u1', 'show_details'), false);
      expect(await prefs.get('u2', 'show_details'), isNull);
      await prefs.set('u1', 'perm_asks', null);
      expect(await prefs.get('u1', 'perm_asks'), isNull);
    });
  });
}
