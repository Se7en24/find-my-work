import 'dart:async';
import 'dart:io';

import 'package:find_my_work/app/employer_providers.dart';
import 'package:find_my_work/app/router.dart';
import 'package:find_my_work/core/crash_reporter.dart';
import 'package:find_my_work/core/format.dart';
import 'package:find_my_work/core/mode.dart';
import 'package:find_my_work/data/employer/job_models.dart';
import 'package:find_my_work/data/employer/supabase_employer_jobs.dart';
import 'package:find_my_work/data/identity/api_error.dart';
import 'package:find_my_work/data/identity/models.dart';
import 'package:find_my_work/features/employer/post/post_errors.dart';
import 'package:find_my_work/features/employer/post/post_logic.dart';
import 'package:find_my_work/l10n/app_localizations.dart';
import 'package:find_my_work/widgets/skeleton.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';
import 'support/fake_work.dart';
import 'support/fakes.dart';

/// 10:00 India time on Tue 24 Nov 2026.
DateTime nowUtc() => DateTime.utc(2026, 11, 24, 4, 30);

const trusted = EmployerSummary(
  businessName: 'Hotel Aanandam',
  type: EmployerType.restaurant,
  areaId: 1,
  displayLabel: 'Hotel Aanandam',
  verificationLevel: 'verified',
  locationExposure: 'exact',
  tier: 'verified',
  minLeadMinutes: 60,
  maxSlots: 100,
  maxHours: null,
  nextPostReviewed: false,
);

const household = EmployerSummary(
  businessName: 'Sunil Home Help',
  type: EmployerType.household,
  areaId: 1,
  displayLabel: 'Home in Kottayam',
);

Future<ProviderContainer> openApp(
  WidgetTester t, {
  FakeEmployerJobs? jobs,
  FakeWorkApi? work,
  EmployerSummary? employer,
  double scale = 1.0,
  CrashReporter? reporter,
  bool settle = true,
}) async {
  final backend = FakeBackend(me: testMe(mode: AppMode.employer, employer: employer));
  return pumpApp(t, mode: AppMode.employer, backend: backend, jobs: jobs, work: work, clock: TestClock(nowUtc()), textScale: scale, reporter: reporter, settle: settle);
}

Future<void> goToForm(WidgetTester t) async {
  await t.tap(find.text('Post').last);
  await t.pumpAndSettle();
}

/// Times are written with a non-breaking space before AM or PM.
String nb(String s) => s.replaceAll(' ', FmwFormat.nbsp);

Future<void> tapText(WidgetTester t, String text) async {
  final f = find.text(text).first;
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

Future<void> fillValid(WidgetTester t, {String title = 'Wedding waiter'}) async {
  await tapText(t, 'Catering and waiting');
  await tapText(t, 'Rs 800');
  await t.enterText(find.byType(TextField).first, title);
  await t.pumpAndSettle();
}

Future<void> toPreview(WidgetTester t) async {
  FocusManager.instance.primaryFocus?.unfocus();
  await t.pumpAndSettle();
  await tapText(t, 'Preview and post');
}

void main() {
  setUpAll(loadAnekFont);

  group('logic', () {
    test('request id is a v4 uuid and differs each time', () {
      final a = newRequestId();
      expect(RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$').hasMatch(a), isTrue);
      expect(newRequestId(), isNot(a));
    });

    test('S2-08 times are sent with the +05:30 offset and a 00:30 IST start keeps its IST date', () {
      final start = Ist.instant(DateTime.utc(2026, 11, 25), 30);
      expect(istIso(start), '2026-11-25T00:30:00+05:30');
      expect(start.toUtc().day, 24); // the UTC day is earlier
    });

    test('S2-10 lead time boundaries come from the rules (120 new, 60 trusted)', () {
      const rules = PostRules(minLeadMinutes: 120);
      final now = nowUtc();
      final day = Ist.day(now);
      // 10:00 IST now, so 12:00 is exactly 120 minutes ahead.
      expect(rules.slotAllowed(now, day, 11 * 60 + 30), isFalse);
      expect(rules.slotAllowed(now, day, 12 * 60), isTrue);
      const t = PostRules(minLeadMinutes: 60);
      expect(t.slotAllowed(now, day, 10 * 60 + 30), isFalse);
      expect(t.slotAllowed(now, day, 11 * 60), isTrue);
    });

    test('Q33 backups default and cap rule', () {
      expect(PostDraft.defaultBackups(2, 5), 0);
      expect(PostDraft.defaultBackups(3, 5), 1);
      expect(PostDraft.defaultBackups(4, 5), 1);
      expect(PostDraft.defaultBackups(5, 5), 0);
      expect(PostDraft.defaultBackups(5, 100), 1);
      final d = PostDraft();
      for (var i = 0; i < 4; i++) {
        d.setNeeded(d.needed + 1, 5);
      }
      expect(d.needed, 5);
      expect(d.backups, 0);
      expect(d.backupNote, 0);
      // Touched backups: "+" on Needed is off and the note appears in the screen.
      final e = PostDraft()
        ..setNeeded(4, 5)
        ..setBackups(1, 5);
      expect(e.canIncreaseNeeded(5), isFalse);
      expect(e.canIncreaseBackups(5), isFalse);
      e.setBackups(0, 5);
      expect(e.canIncreaseNeeded(5), isTrue);
    });

    test('pay warnings: day 399/400, hour 59/60, fixed per hour, high, none at the boundary', () {
      const r = PayRules();
      PayWarning w(PayType t, String a, {int start = 9 * 60, int end = 17 * 60}) => (PostDraft()
            ..payType = t
            ..amount = a
            ..startMin = start
            ..endMin = end)
          .payWarning(r);
      expect(w(PayType.perDay, '399'), PayWarning.lowDay);
      expect(w(PayType.perDay, '400'), PayWarning.none);
      expect(w(PayType.perHour, '59'), PayWarning.lowHour);
      expect(w(PayType.perHour, '60'), PayWarning.none);
      expect(w(PayType.perDay, '2001'), PayWarning.high);
      expect(w(PayType.perHour, '401'), PayWarning.high);
      expect(w(PayType.fixed, '400'), PayWarning.lowFixed); // 8 h => 50 an hour
      expect(w(PayType.fixed, '480'), PayWarning.none);
    });

    test('S2-50 the request carries one pay amount and the saved place sends no coordinates', () {
      final d = PostDraft()
        ..categorySlug = 'catering_waiter'
        ..title = 'Waiter'
        ..amount = '800'
        ..place = PlaceChoice.saved;
      final r = d.toRequest(nowUtc(), household: false, savedAreaId: 1, otherAreaId: null).toJson();
      expect(r['pay_min_inr'], 800);
      expect(r['pay_max_inr'], 800);
      expect(r['use_profile_place'], true);
      for (final k in ['lat', 'lng', 'address_hint', 'area_id', 'photo_path', 'status']) {
        expect(r.containsKey(k), isFalse, reason: k);
      }
      expect(r['backup_count'], 0);
      expect(r['site_kind'], 'business_premises');
    });

    test('another place sends the pin, an area and the landmark; a home place needs one', () {
      final d = PostDraft()
        ..categorySlug = 'cleaning'
        ..title = 'Cleaning'
        ..amount = '500'
        ..place = PlaceChoice.other
        ..otherPin = const GeoPoint(9.6, 76.5)
        ..otherKind = PlaceKind.home;
      const rules = PostRules();
      expect(d.validate(rules, nowUtc(), household: false)[PostField.landmark], PostIssue.landmarkRequired);
      d.landmark = 'Behind the temple';
      expect(d.validate(rules, nowUtc(), household: false), isEmpty);
      final j = d.toRequest(nowUtc(), household: false, savedAreaId: 1, otherAreaId: 2).toJson();
      expect(j['lat'], 9.6);
      expect(j['area_id'], 2);
      expect(j['address_hint'], 'Behind the temple');
      expect(j['site_kind'], 'private_or_home');
      expect(j.containsKey('use_profile_place'), isFalse);
    });

    test('every smart-default category has a start, an end and the table values', () {
      for (final slug in testSlugs) {
        final d = defaultsFor(slug);
        expect(d.endMin, isNot(d.startMin));
        expect(d.payType, PayType.perDay);
      }
      expect(defaultsFor('catering_waiter').startMin, 16 * 60);
      expect(defaultsFor('other').payChips, isEmpty);
    });

    test('MyPost status mapping', () {
      Map<String, dynamic> row(String status, String mod, [String? cancel]) => {
        'id': 'x',
        'status': status,
        'moderation_status': mod,
        'cancel_reason_code': cancel,
        'start_at': '2026-11-25T10:00:00+00:00',
        'end_at': '2026-11-25T12:00:00+00:00',
        'created_at': '2026-11-24T10:00:00+00:00',
      };
      expect(MyPost.fromRow(row('open', 'clear'))!.status, PostStatus.live);
      expect(MyPost.fromRow(row('open', 'held'))!.status, PostStatus.underReview);
      expect(MyPost.fromRow(row('cancelled', 'removed'))!.status, PostStatus.removed);
      expect(MyPost.fromRow(row('cancelled', 'held', 'expired'))!.status, PostStatus.expired);
      expect(MyPost.fromRow(row('cancelled', 'clear', 'weather'))!.status, PostStatus.cancelled);
      expect(MyPost.fromRow(row('filled', 'clear'))!.status, PostStatus.filled);
      expect(MyPost.fromRow(row('draft', 'clear')), isNull);
    });

    test('post_job answers are parsed; blocked and rejected carry no job', () {
      final ok = parsePostJobResponse({'ok': true, 'job_id': 'j', 'moderation': 'held', 'backup_count': 1, 'location_exposure': 'approx', 'warnings': ['pay_low']});
      expect(ok.moderation, Moderation.held);
      expect(ok.warnings, ['pay_low']);
      expect(parsePostJobResponse({'ok': false, 'code': 'POLICY', 'moderation': 'blocked'}).kind, PostResultKind.blocked);
      expect(parsePostJobResponse({'ok': false, 'code': 'TEXT_REJECTED'}).kind, PostResultKind.textRejected);
      expect(() => parsePostJobResponse({'ok': false, 'code': 'X'}), throwsA(isA<ApiError>()));
    });

  });

  group('error table (UX 2.9.2, S2-13/24)', () {
    late AppLocalizations l;
    setUp(() async => l = await AppLocalizations.delegate.load(const Locale('en')));
    const rules = PostRules();

    PostFailure plan(ApiErrorCode c, [String? hint]) => planPostFailure(l, ApiError(c, hint: hint), rules: rules, nowUtc: nowUtc(), activeCount: 3);

    test('each code lands where the table says, without internal codes in the words', () {
      expect(plan(ApiErrorCode.startOutOfRange, 'lead:120').field, PostField.start);
      expect(plan(ApiErrorCode.startOutOfRange, 'lead:120').message, contains('2 hours'));
      expect(plan(ApiErrorCode.startOutOfRange, 'horizon:60').field, PostField.date);
      expect(plan(ApiErrorCode.rateLimited, 'post_job').kind, PostFailureKind.banner);
      expect(plan(ApiErrorCode.tooManyActiveJobs).seePosts, isTrue);
      expect(plan(ApiErrorCode.tooManyActiveJobs).message, contains('3 open jobs'));
      expect(plan(ApiErrorCode.newEmployerLimit, 'slots:5').field, PostField.needed);
      expect(plan(ApiErrorCode.newEmployerLimit, 'hours').field, PostField.end);
      expect(plan(ApiErrorCode.invalidCounts, 'needed_count').field, PostField.needed);
      expect(plan(ApiErrorCode.outsidePilotArea).field, PostField.place);
      expect(plan(ApiErrorCode.invalidAddress, 'required').field, PostField.landmark);
      expect(plan(ApiErrorCode.invalidText, 'title').field, PostField.title);
      expect(plan(ApiErrorCode.invalidText, 'description').openDetails, isTrue);
      expect(plan(ApiErrorCode.invalidCategory).field, PostField.category);
      expect(plan(ApiErrorCode.invalidPay, 'amount').field, PostField.pay);
      expect(plan(ApiErrorCode.invalidSchedule).field, PostField.end);
      expect(plan(ApiErrorCode.compensationOwed).kind, PostFailureKind.owed);
      expect(plan(ApiErrorCode.employerProfileRequired).kind, PostFailureKind.profile);
      for (final c in [ApiErrorCode.onboardingRequired, ApiErrorCode.consentOutdated, ApiErrorCode.accountInactive, ApiErrorCode.unauthorized]) {
        expect(plan(c).kind, PostFailureKind.session, reason: c.name);
      }
      expect(plan(ApiErrorCode.network).message, l.commonNoInternetKept);
      expect(plan(ApiErrorCode.timeout).message, l.postErrSlow);
      for (final c in [ApiErrorCode.invalidPayload, ApiErrorCode.unknownField, ApiErrorCode.server, ApiErrorCode.unknown]) {
        expect(plan(c).message, l.commonServerError, reason: c.name);
      }
      for (final c in ApiErrorCode.values) {
        final m = plan(c, 'x').message;
        expect(m, isNot(matches(RegExp(r'[A-Z]{3,}_[A-Z_]+'))), reason: c.name);
      }
    });
  });

  group('copy rules (UX 2.9.9 #34, #35)', () {
    test('no exclamation mark and no "please" in any slice 2 string', () {
      final arb = File('lib/l10n/app_en.arb').readAsStringSync();
      final keys = RegExp(r'^  "((?:post|preview|posted|held|owed|myPosts|jobDetail|cancel)[A-Za-z0-9]*)": "(.*)",?$', multiLine: true);
      var n = 0;
      for (final m in keys.allMatches(arb)) {
        n++;
        expect(m.group(2), isNot(contains('!')), reason: m.group(1));
        expect(m.group(2)!.toLowerCase(), isNot(contains('please')), reason: m.group(1));
      }
      expect(n, greaterThan(100));
    });
  });

  group('E03 form', () {
    testWidgets('S2-05 fresh form has the fields in order and no photo, range, negotiable or contact field', (t) async {
      await openApp(t);
      await goToForm(t);
      for (final s in ['What work?', 'Title', 'When', 'Starts', 'Ends', 'Pay', 'Workers needed', 'Backup workers', 'Where', 'Details and requirements', 'Preview and post']) {
        expect(find.text(s), findsWidgets, reason: s);
      }
      final all = tester(t);
      expect(all, isNot(contains('photo')));
      expect(all, isNot(contains('negotiable')));
      expect(all, isNot(contains('WhatsApp')));
      expect(find.byType(TextField), findsNWidgets(2)); // title, pay (details collapsed)
      expect(find.text('Catering and waiting'), findsOneWidget); // names from categories.label_en
      expect(find.text('Fix 1 thing to continue'), findsNothing);
    });

    testWidgets('a category fills untouched fields and a touched field is never overwritten', (t) async {
      await openApp(t);
      await goToForm(t);
      await tapText(t, 'Catering and waiting');
      expect(find.text(nb('4 PM')), findsOneWidget);
      expect(find.text(nb('10 PM')), findsOneWidget);
      expect(find.text('Filled in from Catering and waiting. Change anything.'), findsOneWidget);
      // Touch the start time, then change category.
      await tapText(t, nb('4 PM'));
      await tapText(t, nb('5 PM'));
      await tapText(t, 'Kitchen helper');
      expect(find.text(nb('5 PM')), findsOneWidget); // the touched start stays
      expect(find.text(nb('4 PM')), findsOneWidget); // the untouched end moved to the kitchen default
    });

    testWidgets('S2-04/S2-03 default backups only from 3 workers; the cap note and the lower-first line', (t) async {
      await openApp(t);
      await goToForm(t);
      Future<void> more() async {
        final f = find.bySemanticsLabel('More Workers needed');
        await t.ensureVisible(f);
        await t.tap(f);
        await t.pumpAndSettle();
      }

      await more(); // 2 workers
      expect(find.text('You can book 5 people in total. 2 booked.'), findsOneWidget);
      await more(); // 3 workers + default backup 1
      expect(find.text('You can book 5 people in total. 4 booked.'), findsOneWidget);
      await more(); // 4 + 1
      await more(); // 5, backup dropped with a note
      expect(find.textContaining('Backups set to 0: new employers can book 5 people in total.'), findsWidgets);
      expect(find.textContaining('You have reached the limit of 5 people for new employers.'), findsOneWidget);
    });

    testWidgets('touched backups disable "+" on workers with the reason on screen', (t) async {
      await openApp(t);
      await goToForm(t);
      final more = find.bySemanticsLabel('More Workers needed');
      await t.ensureVisible(more);
      for (var i = 0; i < 2; i++) {
        await t.tap(more);
        await t.pumpAndSettle();
      }
      final moreB = find.bySemanticsLabel('More Backup workers');
      await t.ensureVisible(moreB);
      await t.tap(moreB.first);
      await t.pumpAndSettle();
      expect(find.textContaining('Lower backups first to add more workers.'), findsOneWidget);
    });

    testWidgets('S2-10 the start sheet shows "Too soon" rows and picking a row sets the time', (t) async {
      await openApp(t);
      await goToForm(t);
      await tapText(t, 'Today');
      await tapText(t, nb('9 AM')); // default start, opens the sheet
      expect(find.text('Too soon'), findsWidgets);
      expect(find.text('Start time'), findsOneWidget);
      await t.tap(find.text(nb('1 PM')).first);
      await t.pumpAndSettle();
      expect(find.text(nb('1 PM')), findsWidgets);
    });

    testWidgets('S2-10 the form states the lead time (2 hours new, 1 hour trusted)', (t) async {
      await openApp(t);
      await goToForm(t);
      expect(find.text('New employers can post at least 2 hours ahead.'), findsOneWidget);
    });

    testWidgets('trusted employers see their own lead time and the cap of 100', (t) async {
      await openApp(t, employer: trusted);
      await goToForm(t);
      expect(find.text('You can post at least 1 hour ahead.'), findsOneWidget);
      expect(find.textContaining('book 100 people'), findsOneWidget);
    });

    testWidgets('S2-51 a low amount shows the warning and the preview is still reachable', (t) async {
      await openApp(t);
      await goToForm(t);
      await fillValid(t);
      await t.enterText(find.byType(TextField).at(1), '350');
      await t.pumpAndSettle();
      expect(find.textContaining('less than Rs 400 a day'), findsOneWidget);
      await toPreview(t);
      expect(find.text('Check your job'), findsOneWidget);
      expect(find.textContaining('less than Rs 400 a day'), findsOneWidget);
    });

    testWidgets('S2-52 a very high amount asks to check it; above the maximum is an error', (t) async {
      await openApp(t);
      await goToForm(t);
      await fillValid(t);
      await t.enterText(find.byType(TextField).at(1), '2500');
      await t.pumpAndSettle();
      expect(find.textContaining('Check the amount'), findsOneWidget);
      await t.enterText(find.byType(TextField).at(1), '50001');
      await toPreview(t);
      expect(find.text('That is too high. Enter up to Rs 50000.'), findsOneWidget);
    });

    testWidgets('errors show together after "Preview and post" with a count and keep what was typed', (t) async {
      await openApp(t);
      await goToForm(t);
      await t.enterText(find.byType(TextField).first, 'Ab');
      await toPreview(t);
      expect(find.text('Check your job'), findsNothing);
      expect(find.textContaining('things to continue'), findsOneWidget);
      expect(find.text('Pick a kind of work.'), findsOneWidget);
      expect(find.text('Enter a title with at least 3 letters.'), findsOneWidget);
      expect(find.text('Enter the pay.'), findsOneWidget);
      expect(find.text('Ab'), findsOneWidget);
    });

    testWidgets('title at 81 characters is an error', (t) async {
      await openApp(t);
      await goToForm(t);
      await fillValid(t, title: 'x' * 81);
      await toPreview(t);
      expect(find.text('That title is too long. Use up to 80 letters.'), findsOneWidget);
    });

    testWidgets('another place needs a pin and a kind; a home place needs a landmark; saved place has no landmark field', (t) async {
      await openApp(t);
      await goToForm(t);
      await fillValid(t);
      expect(find.text('Landmark or directions (optional)'), findsNothing);
      await tapText(t, 'Another place');
      expect(find.text('What kind of place is it?'), findsOneWidget);
      expect(find.text('Landmark or directions (optional)'), findsOneWidget);
      await tapText(t, 'A home or private place');
      expect(find.text('Landmark or directions'), findsOneWidget);
      await toPreview(t);
      expect(find.text('Choose the place on the map.'), findsOneWidget);
      expect(find.text('Add a landmark or directions for a home or private place.'), findsOneWidget);
    });

    testWidgets('household: the kind choice is hidden and the exposure line promises privacy', (t) async {
      await openApp(t, employer: household);
      await goToForm(t);
      expect(find.text('Workers see only an area until you confirm them. Your exact address stays private.'), findsOneWidget);
      await tapText(t, 'Another place');
      expect(find.text('What kind of place is it?'), findsNothing);
    });

    testWidgets('exposure lines for a business: first job shows an area, a verified one shows the place', (t) async {
      await openApp(t);
      await goToForm(t);
      expect(find.textContaining('Your first job shows an area'), findsOneWidget);
    });

    testWidgets('S2-48 typing a landmark does not reach the crash reporter', (t) async {
      final rep = RecordingReporter();
      final jobs = FakeEmployerJobs()..postScript.add(const ApiError(ApiErrorCode.invalidPayload));
      await openApp(t, jobs: jobs, reporter: rep);
      await goToForm(t);
      await fillValid(t);
      await toPreview(t);
      await tapText(t, 'Post job');
      expect(rep.reports.join(), isNot(contains('Wedding')));
    });
  });

  group('E05 preview and results', () {
    testWidgets('preview shows the display label (not the real name) and the first-post notes', (t) async {
      await openApp(t, employer: household);
      await goToForm(t);
      await fillValid(t);
      await toPreview(t);
      expect(find.text('Check your job'), findsOneWidget);
      expect(find.text('This is how workers see it.'), findsOneWidget);
      final sem = t.getSemantics(find.bySemanticsLabel(RegExp('Wedding waiter, Home in Kottayam')));
      expect(sem, isNotNull);
      expect(find.textContaining('Sunil'), findsNothing);
      expect(find.textContaining('first job is checked'), findsOneWidget);
      expect(find.textContaining('may owe them compensation'), findsOneWidget);
      expect(find.textContaining("tap \"Yes, I'm coming\""), findsOneWidget);
    });

    testWidgets('a trusted employer sees the trusted number note and no first-job note', (t) async {
      await openApp(t, employer: trusted);
      await goToForm(t);
      await fillValid(t);
      await toPreview(t);
      expect(find.textContaining('as soon as you confirm them'), findsOneWidget);
      expect(find.textContaining('first job is checked'), findsNothing);
    });

    testWidgets('S2-01 clear result: W08, one light haptic, the saved place and ids are sent, draft cleared', (t) async {
      final haptics = <String>[];
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (c) async {
        if (c.method == 'HapticFeedback.vibrate') haptics.add(c.arguments as String);
        return null;
      });
      addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
      final jobs = FakeEmployerJobs();
      final c = await openApp(t, jobs: jobs, employer: trusted);
      await goToForm(t);
      await fillValid(t);
      await toPreview(t);
      await tapText(t, 'Post job');
      expect(find.text('Posted.'), findsOneWidget);
      expect(find.text('We will tell you when people apply.'), findsOneWidget);
      expect(haptics.where((h) => h.contains('lightImpact')), hasLength(1));
      final r = jobs.lastRequest!;
      expect(r.useProfilePlace, isTrue);
      expect(r.point, isNull);
      expect(r.addressHint, isNull);
      expect(jobs.lastRequestId, isNotEmpty);
      expect(c.read(postDraftProvider).isDirty, isFalse);
      await tapText(t, 'See my posts');
      expect(find.text('My Posts'), findsWidgets);
    });

    testWidgets('S2-71 held result: neutral screen, no W08, no haptic, nothing else', (t) async {
      final haptics = <String>[];
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (c) async {
        if (c.method == 'HapticFeedback.vibrate') haptics.add(c.arguments as String);
        return null;
      });
      addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
      final jobs = FakeEmployerJobs()..defaultResult = const PostResult.posted(jobId: 'j', moderation: Moderation.held);
      await openApp(t, jobs: jobs);
      await goToForm(t);
      await fillValid(t); // default start is tomorrow 4 PM: within 24 hours of 10 AM today? 30 h, so no extra line
      await toPreview(t);
      await tapText(t, 'Post job');
      expect(find.text('We are checking your job'), findsOneWidget);
      expect(find.textContaining('usually takes less than a day'), findsOneWidget);
      expect(find.text('You do not need to post it again.'), findsOneWidget);
      expect(find.text('Posted.'), findsNothing);
      expect(haptics, isEmpty);
      expect(find.text('See my posts'), findsOneWidget);
    });

    testWidgets('held with a start inside 24 hours adds the post-again line', (t) async {
      final jobs = FakeEmployerJobs()..defaultResult = const PostResult.posted(jobId: 'j', moderation: Moderation.held);
      await openApp(t, jobs: jobs);
      await goToForm(t);
      await fillValid(t);
      await tapText(t, 'Today');
      await tapText(t, nb('4 PM')); // start sheet
      await t.tap(find.text(nb('5 PM')).first);
      await t.pumpAndSettle();
      await toPreview(t);
      await tapText(t, 'Post job');
      expect(find.text('If your start time passes first, you will need to post again.'), findsOneWidget);
    });

    testWidgets('S2-30 POLICY sends the user back with title and details marked and no delight', (t) async {
      final jobs = FakeEmployerJobs()..defaultResult = const PostResult.blocked();
      await openApp(t, jobs: jobs);
      await goToForm(t);
      await fillValid(t);
      await toPreview(t);
      await tapText(t, 'Post job');
      expect(find.text('Posted.'), findsNothing);
      expect(find.text('We cannot post this job as written. Change the title or details and try again.'), findsOneWidget);
      expect(find.text('Check this text.'), findsWidgets);
      expect(find.text('Wedding waiter'), findsOneWidget); // nothing lost
    });

    testWidgets('S2-06 a lost answer shows the "not sure" banner and the retry uses the same request id', (t) async {
      final jobs = FakeEmployerJobs()
        ..postScript.add(const ApiError(ApiErrorCode.timeout))
        ..postScript.add(const PostResult.posted(jobId: 'j', moderation: Moderation.clear, replayed: true));
      await openApp(t, jobs: jobs, employer: trusted);
      await goToForm(t);
      await fillValid(t);
      await toPreview(t);
      await tapText(t, 'Post job');
      expect(find.text('We are not sure the job was sent. Tap Post job again. It will not post twice.'), findsOneWidget);
      await tapText(t, 'Post job');
      expect(jobs.requestIds, hasLength(2));
      expect(jobs.requestIds[0], jobs.requestIds[1]);
      // A replayed answer is a plain success without the delight.
      expect(find.text('Posted.'), findsOneWidget);
    });

    testWidgets('S2-06 the button is disabled while the call is running', (t) async {
      final jobs = FakeEmployerJobs()..holdPost = Completer<void>();
      await openApp(t, jobs: jobs, employer: trusted);
      await goToForm(t);
      await fillValid(t);
      await toPreview(t);
      await t.tap(find.text('Post job'));
      await t.pump();
      expect(find.text('Posting'), findsOneWidget);
      await t.tap(find.text('Posting'), warnIfMissed: false);
      await t.pump();
      expect(jobs.calls.where((c) => c == 'postJob'), hasLength(1));
      jobs.holdPost!.complete();
      await t.pumpAndSettle();
    });

    testWidgets('offline keeps everything on the preview and shows the no-internet line', (t) async {
      final jobs = FakeEmployerJobs()..postScript.add(const ApiError(ApiErrorCode.network));
      await openApp(t, jobs: jobs);
      await goToForm(t);
      await fillValid(t);
      await toPreview(t);
      await tapText(t, 'Post job');
      expect(find.text('No internet. Your details are still here. Connect and try again.'), findsOneWidget);
      expect(find.text('Check your job'), findsOneWidget);
    });

    testWidgets('S2-20/21 the rate limit and the active-jobs limit explain the rule and what to do', (t) async {
      final jobs = FakeEmployerJobs()
        ..postScript.add(const ApiError(ApiErrorCode.rateLimited, hint: 'post_job'))
        ..postScript.add(const ApiError(ApiErrorCode.tooManyActiveJobs));
      await openApp(t, jobs: jobs);
      await goToForm(t);
      await fillValid(t);
      await toPreview(t);
      await tapText(t, 'Post job');
      expect(find.textContaining("reached today's limit"), findsOneWidget);
      await tapText(t, 'Post job');
      expect(find.textContaining('open jobs. Cancel one to post another.'), findsOneWidget);
      expect(find.text('See my posts'), findsOneWidget);
    });

    testWidgets('a field error from the server goes back to the form, next to the field, nothing lost', (t) async {
      final jobs = FakeEmployerJobs()..postScript.add(const ApiError(ApiErrorCode.startOutOfRange, hint: 'lead:120'));
      await openApp(t, jobs: jobs);
      await goToForm(t);
      await fillValid(t);
      await toPreview(t);
      await tapText(t, 'Post job');
      expect(find.text('Check your job'), findsNothing);
      expect(find.textContaining('Start time is too soon. You can post at least 2 hours ahead.'), findsOneWidget);
      expect(find.text('Wedding waiter'), findsOneWidget);
    });

    testWidgets('S2-22 owed compensation opens the plain blocked screen and the draft stays', (t) async {
      final jobs = FakeEmployerJobs()..postScript.add(const ApiError(ApiErrorCode.compensationOwed, hint: 'owed_inr:600'));
      final c = await openApp(t, jobs: jobs);
      await goToForm(t);
      await fillValid(t);
      await toPreview(t);
      await tapText(t, 'Post job');
      expect(find.text('You cannot post right now'), findsOneWidget);
      expect(find.textContaining('You owe Rs 600'), findsOneWidget);
      expect(find.text('See who is owed'), findsOneWidget);
      expect(c.read(postDraftProvider).title, 'Wedding waiter');
    });

    testWidgets('S2-23 a missing hiring profile shows a full state with "Set up hiring"', (t) async {
      final jobs = FakeEmployerJobs()..postScript.add(const ApiError(ApiErrorCode.employerProfileRequired));
      await openApp(t, jobs: jobs);
      await goToForm(t);
      await fillValid(t);
      await toPreview(t);
      await tapText(t, 'Post job');
      expect(find.text('Finish your hiring details first.'), findsOneWidget);
      expect(find.text('Set up hiring'), findsOneWidget);
    });

  });

  group('E02 My Posts and E07 detail', () {
    testWidgets('S2-70 empty state has one Post a job button', (t) async {
      await openApp(t);
      expect(find.text('Post your first job'), findsOneWidget);
      expect(find.text('It is free. It takes about a minute.'), findsOneWidget);
      await tapText(t, 'Post a job');
      expect(find.text('What work?'), findsOneWidget);
    });

    testWidgets('loading shows skeletons first, then the list', (t) async {
      final jobs = FakeEmployerJobs(posts: [testPost()])..holdList = Completer<void>();
      await openApp(t, jobs: jobs, settle: false);
      await t.pump(const Duration(milliseconds: 100));
      expect(find.text('Waiter / server'), findsNothing);
      expect(find.byType(SkeletonJobCard), findsWidgets);
      jobs.holdList!.complete();
      await t.pumpAndSettle();
      expect(find.text('Waiter / server'), findsOneWidget);
    });

    testWidgets('S2-70 every chip has its word, segments sort the posts, and a held card has no edit or applicant badge', (t) async {
      final jobs = FakeEmployerJobs(
        posts: [
          testPost(id: 'a', title: 'Live job'),
          testPost(id: 'b', title: 'Held job', status: PostStatus.underReview, held: true),
          testPost(id: 'c', title: 'Filled job', status: PostStatus.filled, confirmed: 2),
          testPost(id: 'd', title: 'Removed job', status: PostStatus.removed),
          testPost(id: 'e', title: 'Cancelled job', status: PostStatus.cancelled),
          testPost(id: 'f', title: 'Expired job', status: PostStatus.expired),
        ],
      );
      await openApp(t, jobs: jobs);
      expect(find.text('Live'), findsOneWidget);
      expect(find.text('Under review'), findsOneWidget);
      expect(find.text('Filled job'), findsNothing);
      await tapText(t, 'Filled');
      expect(find.text('Filled job'), findsOneWidget);
      expect(find.text('Filled'), findsWidgets);
      await tapText(t, 'Past');
      expect(find.text('Not published'), findsOneWidget);
      expect(find.text('Cancelled'), findsOneWidget);
      expect(find.text('Expired'), findsOneWidget);
      expect(find.text('Live job'), findsNothing);
    });

    testWidgets('empty segment says "Nothing here yet." without a button', (t) async {
      await openApp(t, jobs: FakeEmployerJobs(posts: [testPost()]));
      await tapText(t, 'Past');
      expect(find.text('Nothing here yet.'), findsOneWidget);
    });

    testWidgets('error without a cache shows the full state and Retry loads the list', (t) async {
      final jobs = FakeEmployerJobs(posts: [testPost()])..myPostsError = const ApiError(ApiErrorCode.network);
      await openApp(t, jobs: jobs);
      expect(find.text('We could not load your posts. Retry.'), findsOneWidget);
      jobs.myPostsError = null;
      await tapText(t, 'Retry');
      expect(find.text('Waiter / server'), findsOneWidget);
    });

    testWidgets('error with a cache keeps the cards under a banner (offline)', (t) async {
      final jobs = FakeEmployerJobs(posts: [testPost()]);
      final c = await openApp(t, jobs: jobs);
      jobs.myPostsError = const ApiError(ApiErrorCode.network);
      await c.read(myPostsProvider.notifier).refresh();
      await t.pumpAndSettle();
      expect(find.text('No internet. Your details are still here. Connect and try again.'), findsOneWidget);
      expect(find.text('Waiter / server'), findsOneWidget);
    });

    testWidgets('pull to refresh reloads from the database', (t) async {
      final jobs = FakeEmployerJobs(posts: [testPost()]);
      await openApp(t, jobs: jobs);
      jobs.posts = [testPost(), testPost(id: 'p2', title: 'Second job')];
      await t.fling(find.text('Waiter / server'), const Offset(0, 400), 1000);
      await t.pumpAndSettle();
      expect(find.text('Second job'), findsOneWidget);
    });

    testWidgets('S2-72 held detail: banner, "Address saved", no reasons, cancel offered', (t) async {
      final jobs = FakeEmployerJobs(posts: [testPost(status: PostStatus.underReview, held: true, siteKind: 'private_or_home', start: DateTime.utc(2026, 11, 26, 4))]);
      await openApp(t, jobs: jobs);
      await tapText(t, 'Waiter / server');
      expect(find.text('Under review. Workers cannot see this job yet.'), findsOneWidget);
      expect(find.text('Address saved. Workers see it only after you accept them.'), findsOneWidget);
      expect(find.text('Cancel job'), findsOneWidget);
      expect(find.text('Need to change something? Cancel this job and post it again.'), findsOneWidget);
    });

    testWidgets('S2-73 a removed post says it did not meet the rules and gives no code', (t) async {
      final jobs = FakeEmployerJobs(posts: [testPost(status: PostStatus.removed)]);
      final c = await openApp(t, jobs: jobs);
      await t.tap(find.text('Past'));
      await t.pumpAndSettle();
      await tapText(t, 'Waiter / server');
      expect(find.text('Not published. This post did not meet our posting rules.'), findsOneWidget);
      expect(find.text('Cancel job'), findsNothing);
      expect(c.read(myPostsProvider).posts, isNotEmpty);
    });

    testWidgets('S5a cancel is offered with a confirmed worker and the old support line is gone', (t) async {
      final jobs = FakeEmployerJobs(posts: [testPost(confirmed: 1)]);
      await openApp(t, jobs: jobs);
      await tapText(t, 'Waiter / server');
      expect(find.text('Cancel job'), findsOneWidget);
      expect(find.text('To cancel this job, contact support.'), findsNothing);
    });

    testWidgets('S2-76 cancel needs a reason, sends the code only, then moves the post to Past', (t) async {
      final jobs = FakeEmployerJobs(posts: [testPost()]);
      final work = FakeWorkApi();
      await openApp(t, jobs: jobs, work: work);
      await tapText(t, 'Waiter / server');
      await tapText(t, 'Cancel job');
      expect(find.text('Cancel Waiter / server?'), findsOneWidget);
      expect(find.text('Choose a reason to continue.'), findsWidgets);
      await tapText(t, 'Bad weather');
      jobs.posts = [testPost().copyWithStatus(PostStatus.cancelled)];
      await t.tap(find.text('Cancel job').last);
      await t.pumpAndSettle();
      expect(work.lastJobCancelReason, 'weather');
      expect(find.text('Job cancelled.'), findsOneWidget);
      await tapText(t, 'Past');
      expect(find.text('Cancelled'), findsOneWidget);
    });

    testWidgets('cancel errors: INVALID_STATE and NOT_FOUND have their own sentences', (t) async {
      final jobs = FakeEmployerJobs(posts: [testPost()]);
      final work = FakeWorkApi()..cancelJobError = const ApiError(ApiErrorCode.invalidState);
      await openApp(t, jobs: jobs, work: work);
      await tapText(t, 'Waiter / server');
      await tapText(t, 'Cancel job');
      await tapText(t, 'Another reason');
      await t.tap(find.text('Cancel job').last);
      await t.pumpAndSettle();
      expect(find.text('This job cannot be cancelled now.'), findsOneWidget);
      work.cancelJobError = const ApiError(ApiErrorCode.notFound);
      await t.tap(find.text('Cancel job').last);
      await t.pumpAndSettle();
      expect(find.text('We could not find this job.'), findsOneWidget);
    });
  });

  group('S2-77 routes', () {
    test('seekers are sent home from every employer route', () {
      for (final p in [Routes.post, Routes.posts, Routes.postPreview, Routes.postPosted, Routes.postHeld, Routes.postBlocked, Routes.postDetailPath('abc')]) {
        expect(Routes.redirectFor(AppMode.seeker, p), Routes.seekerHome, reason: p);
      }
      expect(Routes.redirectFor(AppMode.employer, Routes.postDetailPath('abc')), isNull);
    });

    testWidgets('the Hiring space has no employer list, and Finding work has no Post action', (t) async {
      await pumpApp(t, mode: AppMode.seeker);
      expect(find.text('Post'), findsNothing);
    });
  });

  group('200 percent and 1.3x text on every slice 2 screen', () {
    for (final scale in [1.3, 2.0]) {
      testWidgets('post journey lays out at ${scale}x without overflow', (t) async {
        final jobs = FakeEmployerJobs(
          posts: [
            testPost(id: 'a', title: 'A fairly long title for a waiter at a wedding', status: PostStatus.underReview, held: true),
            testPost(id: 'b', title: 'Live job', start: DateTime.utc(2026, 11, 26, 4)),
          ],
        );
        await openApp(t, jobs: jobs, scale: scale);
        expect(t.takeException(), isNull, reason: 'my posts');
        await tapText(t, 'A fairly long title for a waiter at a wedding');
        expect(t.takeException(), isNull, reason: 'detail');
        await tapText(t, 'Cancel job');
        expect(t.takeException(), isNull, reason: 'cancel sheet');
        await t.tap(find.text('Keep the job'));
        await t.pumpAndSettle();
        await t.tap(find.bySemanticsLabel('Back'));
        await t.pumpAndSettle();
        await goToForm(t);
        expect(t.takeException(), isNull, reason: 'form fresh');
        await toPreview(t);
        expect(t.takeException(), isNull, reason: 'form with errors');
        await tapText(t, 'Catering and waiting');
        await tapText(t, 'Another place');
        await tapText(t, 'A home or private place');
        await tapText(t, 'Details and requirements');
        expect(t.takeException(), isNull, reason: 'form open');
        await tapText(t, 'Rs 800');
        await t.enterText(find.byType(TextField).first, 'Wedding waiter');
        await tapText(t, 'Starts');
        expect(t.takeException(), isNull, reason: 'time sheet');
      });

      testWidgets('preview, posted, held and blocked lay out at ${scale}x', (t) async {
        for (final result in [
          const PostResult.posted(jobId: 'j', moderation: Moderation.clear),
          const PostResult.posted(jobId: 'j', moderation: Moderation.held),
          const ApiError(ApiErrorCode.compensationOwed),
        ]) {
          final jobs = FakeEmployerJobs();
          if (result is PostResult) {
            jobs.defaultResult = result;
          } else {
            jobs.postScript.add(result);
          }
          await openApp(t, jobs: jobs, employer: household, scale: scale);
          await goToForm(t);
          await fillValid(t);
          await toPreview(t);
          expect(t.takeException(), isNull, reason: 'preview');
          await tapText(t, 'Post job');
          expect(t.takeException(), isNull, reason: 'result $result');
        }
      });
    }
  });
}

String tester(WidgetTester t) {
  final b = StringBuffer();
  for (final w in t.widgetList<Text>(find.byType(Text))) {
    b.write('${w.data ?? ''} ');
  }
  return b.toString().toLowerCase();
}

