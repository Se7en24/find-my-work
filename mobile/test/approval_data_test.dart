import 'dart:convert';
import 'dart:io';

import 'package:find_my_work/app/hiring.dart';
import 'package:find_my_work/data/employer/draft_store.dart';
import 'package:find_my_work/data/identity/api_error.dart';
import 'package:find_my_work/data/identity/models.dart';
import 'package:find_my_work/data/identity/supabase_backend.dart';
import 'package:find_my_work/data/work/work_models.dart';
import 'package:find_my_work/features/employer/approval/approval_text.dart';
import 'package:find_my_work/features/employer/approval/hiring_details_screen.dart';
import 'package:find_my_work/features/employer/post/draft_codec.dart';
import 'package:find_my_work/features/employer/post/post_logic.dart';
import 'package:find_my_work/features/profile/employer_form.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

/// The approval gate's data layer: parsers, the four calls on the wire (a local
/// HTTP server plays PostgREST), the saved draft and the warning rules.
/// Shapes follow SLICE0_LOG "Employer approval backend".

class _Server {
  late final HttpServer http;
  final List<({String path, Map<String, dynamic>? body})> requests = [];
  int status = 200;
  Object? body = <String, Object>{};

  Future<void> start() async {
    http = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    http.listen((req) async {
      final text = await utf8.decoder.bind(req).join();
      requests.add((
        path: req.uri.path,
        body: text.isEmpty ? null : (jsonDecode(text) as Map?)?.cast<String, dynamic>(),
      ));
      req.response
        ..statusCode = status
        ..headers.contentType = ContentType.json
        ..write(jsonEncode(body));
      await req.response.close();
    });
  }

  sb.SupabaseClient client() => sb.SupabaseClient('http://127.0.0.1:${http.port}', 'test-publishable-key');
}

final DateTime now = DateTime.utc(2026, 11, 22, 6);

PostDraft draft() => PostDraft(requestId: 'req-1')
  ..categorySlug = 'catering_waiter'
  ..title = 'Wedding waiter'
  ..amount = '800'
  ..needed = 3
  ..backups = 1
  ..place = PlaceChoice.other
  ..otherPin = const GeoPoint(9.59, 76.52)
  ..otherKind = PlaceKind.home
  ..landmark = 'Blue gate'
  ..description = 'Serve food.'
  ..reqs = {ReqChip.neat};

void main() {
  group('get_me approval block and the public config', () {
    test('every key is read', () {
      final a = EmployerApproval.fromJson({
        'required': true,
        'state': 'recheck_rejected',
        'reason_code': 'wrong_place',
        'can_resubmit': true,
        'can_post': false,
        'hiring_paused': false,
        'submitted_at': '2026-11-21T04:00:00+00:00',
        'due_at': '2026-11-22T04:00:00+00:00',
        'call_attempts': 2,
        'last_call_attempt_at': '2026-11-22T03:00:00+00:00',
      })!;
      expect(
        (a.required, a.state, a.reasonCode, a.canResubmit, a.canPost),
        (true, ApprovalState.recheckRejected, 'wrong_place', true, false),
      );
      expect((a.callAttempts, a.dueAt), (2, DateTime.utc(2026, 11, 22, 4)));
      expect(EmployerApproval.fromJson({'state': 'who_knows'}), isNull);
      expect(EmployerApproval.fromJson(null), isNull);
    });

    test('the gate follows the server flags only', () {
      EmployerApproval a(ApprovalState s, {bool required = true, bool paused = false, bool? canPost}) =>
          EmployerApproval(
            state: s,
            required: required,
            hiringPaused: paused,
            canPost: canPost ?? (!paused && (!required || s == ApprovalState.approved)),
          );
      expect(hiringGateOf(null), HiringGate.open);
      expect(hiringGateOf(a(ApprovalState.approved)), HiringGate.open);
      expect(hiringGateOf(a(ApprovalState.waiting)), HiringGate.waiting);
      expect(hiringGateOf(a(ApprovalState.rejected)), HiringGate.rejected);
      expect(hiringGateOf(a(ApprovalState.recheck)), HiringGate.recheck);
      expect(hiringGateOf(a(ApprovalState.recheckRejected)), HiringGate.recheckRejected);
      expect(hiringGateOf(a(ApprovalState.waiting, required: false)), HiringGate.open);
      expect(hiringGateOf(a(ApprovalState.approved, paused: true)), HiringGate.paused);
      expect(hiringGateOf(a(ApprovalState.approved, required: false, paused: true)), HiringGate.paused);
    });

    test('the team number is null unless one is set', () {
      expect(ApprovalConfig.fromJson({'required': true, 'team_phone': null}).teamPhone, isNull);
      expect(ApprovalConfig.fromJson({'required': true, 'team_phone': '  '}).teamPhone, isNull);
      final c = PublicConfig.fromJson({
        'approval': {
          'required': true,
          'team_phone': '+914812000000',
          'open': '10:00',
          'close': '17:30',
          'days': [1, 3, 5],
        },
      });
      expect(
        (c.approval.required, c.approval.teamPhone, c.approval.open, c.approval.days.length),
        (true, '+914812000000', '10:00', 3),
      );
      expect(PublicConfig.fromJson({}).approval.required, isFalse);
    });

    test('own number is written the Indian way', () {
      expect(ownPhoneText('+919876543210'), '+91 98765 43210');
      expect(ownPhoneText(null), isNull);
      expect(ownPhoneText('+14155550100'), '+14155550100');
    });

    test('hiring details: current and pending; nothing prints the address', () {
      final d = HiringDetails.fromJson({
        'ok': true,
        'approval_state': 'recheck',
        'current': {
          'business_name': 'A',
          'business_type': 'restaurant',
          'area_id': 1,
          'lat': 9.5,
          'lng': 76.5,
          'address_text': 'Old Road',
        },
        'pending': {
          'business_name': 'B',
          'business_type': 'shop',
          'area_id': 2,
          'lat': 9.6,
          'lng': 76.6,
          'address_text': 'New Road',
        },
        'changed_fields': ['name', 'place'],
      })!;
      expect((d.current.businessName, d.pending!.businessName, d.state), ('A', 'B', ApprovalState.recheck));
      expect(d.current.toString(), isNot(contains('Old Road')));
      expect(HiringDetails.fromJson({'ok': false}), isNull);
    });

    test('the three codes map', () {
      expect(ApiErrorCode.fromServer('HIRING_PAUSED'), ApiErrorCode.hiringPaused);
      expect(ApiErrorCode.fromServer('EMPLOYER_NOT_APPROVED'), ApiErrorCode.employerNotApproved);
      expect(ApiErrorCode.fromServer('REVIEW_NOT_ALLOWED'), ApiErrorCode.reviewNotAllowed);
    });

    test('was_booked is read from my_applications and saved', () {
      final row = {
        'application_id': 'a',
        'job_id': 'j',
        'bucket': 'closed',
        'status': 'job_cancelled',
        'job': {'title': 'T', 'start_at': '2026-11-23T04:30:00+00:00', 'end_at': '2026-11-23T10:30:00+00:00'},
        'was_booked': true,
      };
      final a = MyApplication.fromJson(row)!;
      expect(a.wasBooked, isTrue);
      expect(MyApplication.fromJson(a.toCacheJson())!.wasBooked, isTrue);
      expect(MyApplication.fromJson({...row}..remove('was_booked'))!.wasBooked, isFalse);
    });
  });

  group('the calls on the wire', () {
    late _Server server;
    late SupabaseBackend api;

    setUp(() async {
      server = _Server();
      await server.start();
      api = SupabaseBackend(server.client());
    });
    tearDown(() => server.http.close(force: true));

    test('upsert_employer_profile sends the six arguments and reads the staged answer', () async {
      server.body = {
        'ok': true,
        'approval_state': 'recheck',
        'staged': true,
        'changed_fields': ['name'],
      };
      final r = await api.updateHiringDetails(
        const HiringUpdate(businessName: 'B', type: EmployerType.shop, addressText: 'Road', point: GeoPoint(9.5, 76.5)),
      );
      expect((r.staged, r.state, r.textRejected), (true, ApprovalState.recheck, false));
      expect(server.requests.last.path, '/rest/v1/rpc/upsert_employer_profile');
      expect(server.requests.last.body, {
        'p_business_name': 'B',
        'p_business_type': 'shop',
        'p_address_text': 'Road',
        'p_lat': 9.5,
        'p_lng': 76.5,
        'p_area_id': null,
      });
      server.body = {'ok': false, 'code': 'TEXT_REJECTED'};
      final rejected = await api.updateHiringDetails(
        const HiringUpdate(
          businessName: 'B',
          type: EmployerType.shop,
          addressText: 'Road',
          point: GeoPoint(9.5, 76.5),
          areaId: 2,
        ),
      );
      expect(rejected.textRejected, isTrue);
    });

    test('send again, use old details and read details take no arguments', () async {
      server.body = {'ok': true, 'approval_state': 'waiting', 'changed': true};
      await api.requestEmployerReview();
      expect(server.requests.last.path, '/rest/v1/rpc/request_employer_review');
      await api.withdrawEmployerChange();
      expect(server.requests.last.path, '/rest/v1/rpc/withdraw_employer_change');
      server.body = {
        'ok': true,
        'current': {'business_name': 'A'},
        'pending': null,
      };
      final d = await api.getMyHiringDetails();
      expect(server.requests.last.path, '/rest/v1/rpc/get_my_hiring_details');
      expect(d.pending, isNull);
    });
  });

  group('the saved draft', () {
    test('comes back field for field, without the marks of one visit', () {
      final d = draft()
        ..submitted = true
        ..banner = 'x';
      final back = draftFromJson((jsonDecode(jsonEncode(draftToJson(d, now))) as Map).cast<String, dynamic>(), now)!;
      expect(
        (back.requestId, back.categorySlug, back.title, back.amount),
        ('req-1', 'catering_waiter', 'Wedding waiter', '800'),
      );
      expect((back.needed, back.backups, back.place, back.otherKind), (3, 1, PlaceChoice.other, PlaceKind.home));
      expect((back.otherPin!.lat, back.landmark, back.description), (9.59, 'Blue gate', 'Serve food.'));
      expect(back.reqs, {ReqChip.neat});
      expect((back.submitted, back.banner), (false, null));
      expect(draftToJson(d, now).containsKey('banner'), isFalse);
    });

    test('no phone number is written, however it is spaced', () {
      final d = draft()
        ..title = 'Call 98765 43210'
        ..description = 'Ring +91-98765-43210 or 9876543210 now'
        ..landmark = 'Near shop (0481) 234 5678';
      final text = jsonEncode(draftToJson(d, now));
      for (final bad in ['43210', '9876', '234 5678']) {
        expect(text.contains(bad), isFalse, reason: '$bad in $text');
      }
      expect(stripPhoneNumbers('Table for 12, Rs 800, 4 to 10'), 'Table for 12, Rs 800, 4 to 10');
    });

    test('a day that has passed comes back as Tomorrow; a later one keeps its date', () {
      final past = draft()
        ..dateMode = DateMode.custom
        ..customDay = DateTime.utc(2026, 11, 25);
      final json = draftToJson(past, now);
      expect(draftFromJson(json, DateTime.utc(2026, 11, 27, 6))!.dateMode, DateMode.tomorrow);
      final later = draftFromJson(json, now)!;
      expect((later.dateMode, later.customDay), (DateMode.custom, DateTime.utc(2026, 11, 25)));
      expect(draftFromJson(json, DateTime.utc(2026, 11, 25, 3))!.dateMode, DateMode.today);
    });

    test('a broken file is no draft', () {
      expect(draftFromJson({'title': 'x'}, now), isNull);
    });

    test('the file store keeps one user and clears', () async {
      final dir = Directory.systemTemp.createTempSync('fmw_draft');
      addTearDown(() => dir.deleteSync(recursive: true));
      final store = FilePostDraftStore(File('${dir.path}/draft.json'));
      await store.write('u1', SavedDraft(savedAt: now, data: draftToJson(draft(), now)));
      expect((await store.read('u1'))!.data['title'], 'Wedding waiter');
      expect(await store.read('u2'), isNull);
      await store.clear();
      expect(await store.read('u1'), isNull);
      expect(draftMaxAge, const Duration(days: 7));
    });
  });

  group('what counts as a checked change (the warning before saving)', () {
    const approved = HiringValues(
      businessName: 'Hotel Anand',
      type: EmployerType.restaurant,
      addressText: 'Main Road, Kottayam',
      point: GeoPoint(9.5916, 76.5222),
    );
    EmployerFormValue value({
      String name = 'Hotel Anand',
      EmployerType type = EmployerType.restaurant,
      String address = 'Main Road, Kottayam',
      double north = 0,
    }) => EmployerFormValue(name: name, type: type, address: address, pin: GeoPoint(9.5916 + north / 111195, 76.5222));

    test('the pin counts above 100 m only', () {
      expect(metresBetween(approved.point!, value(north: 90).pin), closeTo(90, 1));
      expect(checkedChanges(approved, value(north: 99)), isEmpty);
      expect(checkedChanges(approved, value(north: 102)), [CheckedField.place]);
    });

    test('name and address ignore case and spacing; kind always counts', () {
      expect(checkedChanges(approved, value(name: ' hotel  ANAND ', address: 'main road,kottayam')), isEmpty);
      expect(checkedChanges(approved, value(name: 'Hotel Anandam')), [CheckedField.name]);
      expect(checkedChanges(approved, value(type: EmployerType.household, address: 'Other Road')), [
        CheckedField.kind,
        CheckedField.place,
      ]);
    });
  });

  test('no "Verified" word anywhere in the copy', () {
    final arb = jsonDecode(File('lib/l10n/app_en.arb').readAsStringSync()) as Map<String, dynamic>;
    for (final e in arb.entries) {
      // `otpVerified` is the sign-in code being accepted, not a badge on a person.
      if (e.key.startsWith('@') || e.key == 'otpVerified' || e.value is! String) continue;
      expect(RegExp(r'\bverified\b', caseSensitive: false).hasMatch(e.value as String), isFalse, reason: e.key);
    }
  });
}
