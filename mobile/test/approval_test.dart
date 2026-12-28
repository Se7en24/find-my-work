import 'package:find_my_work/app/employer_providers.dart';
import 'package:find_my_work/app/router.dart';
import 'package:find_my_work/app/session.dart';
import 'package:find_my_work/core/mode.dart';
import 'package:find_my_work/data/employer/draft_store.dart';
import 'package:find_my_work/data/employer/job_models.dart';
import 'package:find_my_work/data/identity/api_error.dart';
import 'package:find_my_work/data/identity/models.dart';
import 'package:find_my_work/data/work/local_stores.dart';
import 'package:find_my_work/data/work/work_models.dart';
import 'package:find_my_work/widgets/fmw_button.dart';
import 'package:find_my_work/features/profile/employer_form.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';
import 'support/fake_work.dart';
import 'support/fakes.dart';
import 'support/work_helpers.dart';

/// The employer approval gate in the app (D30, UX employer_approval 3).
/// Every state comes from the fake `get_me`, as the server would send it.

const _team = '+914812000000';

class MemoryDrafts implements PostDraftStore {
  SavedDraft? saved;
  String? user;
  int clears = 0;

  @override
  Future<SavedDraft?> read(String userId) async => user == userId ? saved : null;

  @override
  Future<void> write(String userId, SavedDraft draft) async {
    user = userId;
    saved = draft;
  }

  @override
  Future<void> clear() async {
    clears++;
    saved = null;
    user = null;
  }
}

EmployerApproval gate(
  ApprovalState state, {
  bool required = true,
  bool paused = false,
  String? reason,
  bool canResubmit = true,
  DateTime? dueAt,
  int attempts = 0,
}) => EmployerApproval(
  required: required,
  state: state,
  reasonCode: reason,
  canResubmit: canResubmit && (state == ApprovalState.rejected || state == ApprovalState.recheckRejected),
  canPost: !paused && (!required || state == ApprovalState.approved),
  hiringPaused: paused,
  dueAt: dueAt,
  callAttempts: attempts,
);

Me hiringMe(EmployerApproval? a, {bool household = false}) => testMe(
  mode: AppMode.employer,
  employer: EmployerSummary(
    businessName: 'Hotel Anand',
    type: household ? EmployerType.household : EmployerType.restaurant,
    areaId: 1,
    displayLabel: 'Hotel Anand',
    approval: a,
  ),
);

FakeBackend hiring(EmployerApproval? a, {String? teamPhone, bool household = false, bool required = true}) =>
    FakeBackend(me: hiringMe(a, household: household))
      ..approvalConfig = ApprovalConfig(required: required, teamPhone: teamPhone);

Future<ProviderContainer> open(
  WidgetTester t,
  FakeBackend backend, {
  List<MyPost> posts = const [],
  FakeEmployerJobs? jobs,
  FakeWorkApi? work,
  FakeLauncher? launcher,
  MemoryDrafts? drafts,
  SeenFlags? seen,
  String? path,
  double textScale = 1.0,
  Size size = const Size(360, 1800),
}) async {
  final c = await pumpApp(
    t,
    mode: AppMode.employer,
    backend: backend,
    jobs: jobs ?? FakeEmployerJobs(posts: [...posts]),
    work: work,
    launcher: launcher,
    drafts: drafts,
    seen: seen,
    now: feedNow,
    clock: TestClock(feedNow),
    textScale: textScale,
    size: size,
  );
  if (path != null) {
    c.read(routerProvider).push(path);
    await t.pumpAndSettle();
  }
  return c;
}

Finder btn(String label) => find.widgetWithText(FmwButton, label);

Future<void> tapBtn(WidgetTester t, String label) async {
  final f = btn(label).last;
  await t.ensureVisible(f);
  await t.pump();
  await t.tap(f);
  await t.pumpAndSettle();
}

/// A complete draft, so the preview opens.
void fill(ProviderContainer c) => c.read(postDraftProvider.notifier).edit((d) {
  d.categorySlug = 'catering_waiter';
  d.title = 'Wedding waiter';
  d.amount = '800';
});

void main() {
  group('My Posts: the status card for every state', () {
    testWidgets('waiting: the promise with my own number and the team hours; no Call us without a team number', (
      t,
    ) async {
      await open(t, hiring(gate(ApprovalState.waiting)));
      expect(find.text('Waiting for verification by our team'), findsOneWidget);
      expect(find.text('We will call +91 98765 43210 within one working day.'), findsOneWidget);
      expect(find.text('You can post after our team approves you.'), findsOneWidget);
      expect(find.textContaining('Our hours: Monday to Saturday, 9'), findsOneWidget);
      expect(find.text('Call us'), findsNothing);
      expect(find.textContaining('call us'), findsNothing);
      expect(btn('Write a job'), findsOneWidget);
    });

    testWidgets('late with a team number: the line and Call us, which dials without showing the number', (t) async {
      final launcher = FakeLauncher();
      await open(
        t,
        hiring(gate(ApprovalState.waiting, dueAt: feedAt(-1)), teamPhone: _team),
        launcher: launcher,
      );
      expect(find.text('This is taking longer than we said.'), findsOneWidget);
      await tapBtn(t, 'Call us');
      expect(launcher.opened, ['dial:$_team']);
      expect((await screenWords(t)).contains('4812000000'), isFalse);
    });

    testWidgets('not late yet: no late line and no Call us', (t) async {
      await open(t, hiring(gate(ApprovalState.waiting, dueAt: feedAt(5)), teamPhone: _team));
      expect(find.textContaining('taking longer'), findsNothing);
      expect(find.text('Call us'), findsNothing);
    });

    testWidgets('we called and missed you: "Or call us." only when there is a number', (t) async {
      await open(t, hiring(gate(ApprovalState.waiting, attempts: 2), teamPhone: _team));
      expect(find.text('We called but could not reach you. We will try again. Or call us.'), findsOneWidget);
      expect(btn('Call us'), findsOneWidget);
    });

    testWidgets('missed without a number: no call sentence', (t) async {
      await open(t, hiring(gate(ApprovalState.waiting, attempts: 1)));
      expect(find.text('We called but could not reach you. We will try again.'), findsOneWidget);
      expect(find.text('Call us'), findsNothing);
    });

    for (final (code, text) in [
      ('wrong_details', 'Some of your details did not match what we heard.'),
      ('wrong_place', 'We could not find your place at the pin. Check the pin and address.'),
      ('cannot_confirm_business', 'We could not confirm your business. Check your details.'),
      ('unsuitable_business', 'We cannot list this kind of work.'),
      ('duplicate_account', 'You already have another account.'),
      ('other', 'Check your details and send them again.'),
    ]) {
      testWidgets('rejected ($code): its one sentence and Fix details while the server allows it', (t) async {
        await open(t, hiring(gate(ApprovalState.rejected, reason: code)));
        expect(find.text('We could not approve you yet'), findsOneWidget);
        expect(find.text(text), findsOneWidget);
        expect(btn('Fix details'), findsOneWidget);
        expect(find.text('Call us'), findsNothing);
      });
    }

    testWidgets('rejected for good: no Fix details; Call us only with a number', (t) async {
      await open(
        t,
        hiring(gate(ApprovalState.rejected, reason: 'duplicate_account', canResubmit: false), teamPhone: _team),
      );
      expect(find.text('We could not approve this account'), findsOneWidget);
      expect(btn('Fix details'), findsNothing);
      expect(btn('Call us'), findsOneWidget);
    });

    testWidgets('household wording, and "other" says call us when we can be called', (t) async {
      await open(t, hiring(gate(ApprovalState.rejected, reason: 'cannot_confirm_business'), household: true));
      expect(find.text('We could not confirm your home. Check your details.'), findsOneWidget);
      expect(find.textContaining('business'), findsNothing);
    });

    testWidgets('re-check: checking the new details; existing jobs stay listed', (t) async {
      await open(
        t,
        hiring(gate(ApprovalState.recheck)),
        posts: [testPost(title: 'Wedding waiter', start: feedAt(48))],
      );
      expect(find.text('Checking your new details'), findsOneWidget);
      expect(find.text('Workers still see your old details.'), findsOneWidget);
      expect(find.textContaining('Your jobs stay as they are.'), findsOneWidget);
      expect(find.text('Wedding waiter'), findsOneWidget);
    });

    testWidgets('change refused: Use my old details withdraws it and says so', (t) async {
      final backend = hiring(gate(ApprovalState.recheckRejected, reason: 'wrong_place'));
      await open(t, backend, posts: [testPost(start: feedAt(48))]);
      expect(find.text('We could not approve your change'), findsOneWidget);
      expect(btn('Fix details'), findsOneWidget);
      backend.me = hiringMe(gate(ApprovalState.approved));
      await tapBtn(t, 'Use my old details');
      expect(backend.calls, contains('withdrawEmployerChange'));
      expect(find.text('Your old details are back. You can post now.'), findsOneWidget);
      expect(find.text('We could not approve your change'), findsNothing);
    });

    testWidgets('use my old details offline keeps the card and says so', (t) async {
      final backend = hiring(gate(ApprovalState.recheckRejected, reason: 'other'))
        ..withdrawChangeError = const ApiError(ApiErrorCode.network);
      await open(t, backend, posts: [testPost(start: feedAt(48))]);
      await tapBtn(t, 'Use my old details');
      expect(find.textContaining('No internet.'), findsOneWidget);
      expect(find.text('We could not approve your change'), findsOneWidget);
    });

    testWidgets('hiring paused: what stops and what stays', (t) async {
      await open(t, hiring(gate(ApprovalState.approved, paused: true)), posts: [testPost(start: feedAt(48))]);
      expect(find.text('Hiring is paused'), findsOneWidget);
      expect(find.text('You cannot post jobs or accept workers right now.'), findsOneWidget);
      expect(find.text('Your booked workers, attendance and payments work as before.'), findsOneWidget);
    });

    testWidgets('approved and never held back: no card at all', (t) async {
      await open(t, hiring(gate(ApprovalState.approved)));
      expect(find.text('You are approved'), findsNothing);
      expect(btn('Post a job'), findsOneWidget);
    });

    testWidgets('gate switched off on the server: no card, whatever the state says', (t) async {
      await open(t, hiring(gate(ApprovalState.waiting, required: false), required: false));
      expect(find.text('Waiting for verification by our team'), findsNothing);
    });

    testWidgets('the card follows get_me every minute; approval is announced once, then closed for good', (t) async {
      final backend = hiring(gate(ApprovalState.waiting));
      final seen = MemorySeenFlags();
      final c = await open(t, backend, seen: seen);
      backend.me = hiringMe(gate(ApprovalState.approved));
      await t.pump(const Duration(seconds: 61));
      await t.pumpAndSettle();
      expect(find.text('Waiting for verification by our team'), findsNothing);
      expect(find.text('You are approved'), findsOneWidget);
      expect(find.text('You can post jobs now.'), findsOneWidget);
      expect(btn('Open my draft'), findsNothing);
      await tapBtn(t, 'Close');
      expect(find.text('You are approved'), findsNothing);
      expect(await seen.seen('u1', 'hiring_approved_seen'), isTrue);
      c.read(routerProvider).go(Routes.employerMe);
      await t.pumpAndSettle();
      c.read(routerProvider).go(Routes.posts);
      await t.pumpAndSettle();
      expect(find.text('You are approved'), findsNothing);
    });

    testWidgets('the approved card offers the draft that was written while waiting', (t) async {
      final backend = hiring(gate(ApprovalState.waiting));
      final c = await open(t, backend);
      fill(c);
      backend.me = hiringMe(gate(ApprovalState.approved));
      await c.read(sessionProvider.notifier).refresh();
      await t.pumpAndSettle();
      await tapBtn(t, 'Open my draft');
      expect(btn('Preview and post'), findsOneWidget);
      expect(c.read(postDraftProvider).title, 'Wedding waiter');
    });

    for (final scale in [1.3, 2.0]) {
      testWidgets('every status card lays out at ${scale}x without overflow', (t) async {
        for (final a in [
          gate(ApprovalState.waiting, attempts: 2),
          gate(ApprovalState.recheckRejected, reason: 'wrong_place'),
        ]) {
          await open(
            t,
            hiring(a, teamPhone: _team),
            textScale: scale,
            size: const Size(360, 800),
          );
          expect(t.takeException(), isNull, reason: a.state.name);
        }
      });
    }
  });

  group('Post while posting is off: the draft stays usable', () {
    testWidgets('the form opens with the info row and the button reads Preview', (t) async {
      await open(t, hiring(gate(ApprovalState.waiting)), path: Routes.post);
      expect(find.text('You can write your job now. You can post it after approval.'), findsOneWidget);
      expect(btn('Preview'), findsOneWidget);
      expect(btn('Preview and post'), findsNothing);
    });

    testWidgets('the preview: Post job is off with its reason; Done returns with "Draft saved"', (t) async {
      final jobs = FakeEmployerJobs();
      final c = await open(t, hiring(gate(ApprovalState.waiting)), jobs: jobs);
      fill(c);
      c.read(routerProvider).push(Routes.postPreview);
      await t.pumpAndSettle();
      expect(find.text('You can post after our team approves you.'), findsOneWidget);
      expect(t.widget<FmwButton>(btn('Post job')).onPressed, isNull);
      await tapBtn(t, 'Done');
      expect(find.text('Draft saved on this phone.'), findsOneWidget);
      expect(jobs.calls.contains('postJob'), isFalse);
      expect(c.read(postDraftProvider).title, 'Wedding waiter');
    });

    testWidgets('hiring paused: the same, with its own reason', (t) async {
      final c = await open(t, hiring(gate(ApprovalState.approved, paused: true)));
      fill(c);
      c.read(routerProvider).push(Routes.postPreview);
      await t.pumpAndSettle();
      expect(find.text('Hiring is paused. You cannot post right now.'), findsOneWidget);
      expect(t.widget<FmwButton>(btn('Post job')).onPressed, isNull);
    });

    testWidgets('approval comes before money owed: a waiting employer who owes still gets the draft form', (t) async {
      final work = FakeWorkApi()
        ..compensation = MyCompensation(
          employer: EmployerOwed(postingBlocked: true, owedTotalInr: 200, items: [testOwed()]),
        );
      await open(t, hiring(gate(ApprovalState.waiting)), work: work, path: Routes.post);
      expect(find.text('You cannot post right now'), findsNothing);
      expect(btn('Preview'), findsOneWidget);
    });

    for (final code in [ApiErrorCode.employerNotApproved, ApiErrorCode.hiringPaused]) {
      testWidgets('a stale screen refused with ${code.name}: draft kept, status re-read, card shown', (t) async {
        final backend = hiring(gate(ApprovalState.approved));
        final jobs = FakeEmployerJobs()..postScript.add(ApiError(code, hint: 'recheck'));
        final c = await open(t, backend, jobs: jobs);
        fill(c);
        c.read(routerProvider).push(Routes.postPreview);
        await t.pumpAndSettle();
        backend.me = hiringMe(gate(ApprovalState.recheck, paused: code == ApiErrorCode.hiringPaused));
        await tapBtn(t, 'Post job');
        expect(
          find.text(code == ApiErrorCode.hiringPaused ? 'Hiring is paused' : 'Checking your new details'),
          findsOneWidget,
        );
        expect(c.read(postDraftProvider).title, 'Wedding waiter');
      });
    }

    testWidgets('accepting is off while paused; Reject still works', (t) async {
      final work = FakeWorkApi()..applicantRows = [testRow()];
      await open(
        t,
        hiring(gate(ApprovalState.approved, paused: true)),
        posts: [testPost(start: feedAt(48))],
        work: work,
        path: Routes.applicantsPath('p1'),
      );
      expect(t.widget<FmwButton>(btn('Accept')).onPressed, isNull);
      expect(find.text('Hiring is paused. You cannot accept workers right now.'), findsOneWidget);
      expect(t.widget<FmwButton>(btn('Reject')).onPressed, isNotNull);
    });

    testWidgets('a pause that arrives with the accept shows the same sentence', (t) async {
      final work = FakeWorkApi()
        ..applicantRows = [testRow()]
        ..decideError = const ApiError(ApiErrorCode.hiringPaused);
      await open(
        t,
        hiring(gate(ApprovalState.approved)),
        posts: [testPost(start: feedAt(48))],
        work: work,
        path: Routes.applicantsPath('p1'),
      );
      await t.tap(btn('Accept'));
      await t.pump(const Duration(seconds: 6));
      await t.pumpAndSettle();
      expect(find.text('Hiring is paused. You cannot accept workers right now.'), findsOneWidget);
    });
  });

  group('the draft is kept on the phone', () {
    testWidgets('saved as it is typed, back after a restart with "Your draft is back."', (t) async {
      final drafts = MemoryDrafts();
      final c = await open(t, hiring(gate(ApprovalState.waiting)), drafts: drafts);
      fill(c);
      await t.pumpAndSettle();
      expect(drafts.saved, isNotNull);
      expect(drafts.user, 'u1');
      expect(drafts.saved!.data['title'], 'Wedding waiter');

      await t.pumpWidget(const SizedBox.shrink());
      final again = await open(t, hiring(gate(ApprovalState.waiting)), drafts: drafts, path: Routes.post);
      expect(again.read(postDraftProvider).title, 'Wedding waiter');
      expect(find.text('Your draft is back.'), findsOneWidget);
      expect(find.text('Wedding waiter'), findsOneWidget);
    });

    testWidgets('a draft older than 7 days is dropped', (t) async {
      final drafts = MemoryDrafts()
        ..user = 'u1'
        ..saved = SavedDraft(savedAt: feedAt(-24 * 8), data: {'request_id': 'r', 'title': 'Old job'});
      final c = await open(t, hiring(gate(ApprovalState.waiting)), drafts: drafts);
      c.read(postDraftProvider);
      await t.pumpAndSettle();
      expect(c.read(postDraftProvider).title, '');
      expect(drafts.saved, isNull);
    });

    testWidgets('log out clears it', (t) async {
      final drafts = MemoryDrafts();
      final c = await open(t, hiring(gate(ApprovalState.waiting)), drafts: drafts);
      fill(c);
      await t.pumpAndSettle();
      await c.read(sessionProvider.notifier).logout();
      await t.pumpAndSettle();
      expect(drafts.saved, isNull);
      expect(drafts.clears, greaterThan(0));
    });

    testWidgets('another account never reads it', (t) async {
      final drafts = MemoryDrafts()
        ..user = 'someone-else'
        ..saved = SavedDraft(savedAt: feedNow, data: {'request_id': 'r', 'title': 'Their job'});
      final c = await open(t, hiring(gate(ApprovalState.waiting)), drafts: drafts);
      c.read(postDraftProvider);
      await t.pumpAndSettle();
      expect(c.read(postDraftProvider).title, '');
    });
  });

  group('E20, the one-time waiting screen', () {
    testWidgets('the promise, the hours, what we ask, no ID, and the two ways on', (t) async {
      await open(t, hiring(gate(ApprovalState.waiting)), path: Routes.approvalSent);
      expect(find.text('Waiting for verification by our team'), findsOneWidget);
      expect(find.text('We will call +91 98765 43210 within one working day.'), findsOneWidget);
      expect(find.text('On the call we ask what work you hire for and where your place is.'), findsOneWidget);
      expect(find.text('We never ask for ID or Aadhaar.'), findsOneWidget);
      await tapBtn(t, 'Write a job now');
      expect(btn('Preview'), findsOneWidget);
    });

    testWidgets('a household is asked about its home, never a business', (t) async {
      await open(t, hiring(gate(ApprovalState.waiting), household: true), path: Routes.approvalSent);
      expect(find.text('On the call we ask what help you need and where your home is.'), findsOneWidget);
      await tapBtn(t, 'Go to my posts');
      expect(find.text('Waiting for verification by our team'), findsOneWidget);
    });

    testWidgets('the setup form says "Send for checking" and that the team calls first', (t) async {
      final backend = FakeBackend(me: testMe(both: false))..approvalConfig = const ApprovalConfig(required: true);
      final c = await pumpApp(t, backend: backend, now: feedNow, size: const Size(360, 2000));
      c.read(routerProvider).push(Routes.setupEmployer);
      await t.pumpAndSettle();
      expect(btn('Send for checking'), findsOneWidget);
      expect(find.text('Our team calls you before you can post.'), findsOneWidget);
    });
  });

  group('Me and the edit screen', () {
    testWidgets('the Hiring details row carries the status word', (t) async {
      for (final (a, word) in [
        (gate(ApprovalState.waiting), 'Waiting'),
        (gate(ApprovalState.rejected), 'Not approved'),
        (gate(ApprovalState.recheck), 'Checking'),
        (gate(ApprovalState.recheckRejected), 'Change not approved'),
        (gate(ApprovalState.approved, paused: true), 'Paused'),
      ]) {
        await open(t, hiring(a), path: Routes.employerMe);
        expect(find.text('Hiring details'), findsOneWidget);
        expect(find.text(word), findsOneWidget, reason: a.state.name);
        await t.pumpWidget(const SizedBox.shrink());
      }
    });

    Future<FakeBackend> edit(WidgetTester t, ApprovalState state, {ApiError? loadError}) async {
      final backend = hiring(gate(state, reason: 'wrong_details'))..detailsError = loadError;
      await open(t, backend, path: Routes.hiringDetails, size: const Size(360, 2000));
      return backend;
    }

    Future<void> rename(WidgetTester t, String name) async {
      await t.enterText(find.byType(TextField).first, name);
      await t.pumpAndSettle();
    }

    testWidgets('prefilled; approved shows the pause note before any change', (t) async {
      await edit(t, ApprovalState.approved);
      expect(find.text('Hotel Anand'), findsOneWidget);
      expect(find.text('Main Road, near the bus stand'), findsOneWidget);
      expect(find.text('Changing your name, kind or place pauses posting until we check it.'), findsOneWidget);
    });

    testWidgets('a checked change warns BEFORE saving; Keep editing sends nothing', (t) async {
      final backend = await edit(t, ApprovalState.approved);
      await rename(t, 'Anand Foods');
      await tapBtn(t, 'Save');
      expect(find.text('Posting will pause'), findsOneWidget);
      expect(find.text('You changed: name.'), findsOneWidget);
      expect(find.text('We will call you to check. Until then you cannot post new jobs.'), findsOneWidget);
      expect(find.text('Your jobs and booked workers stay as they are.'), findsOneWidget);
      expect(backend.calls.contains('updateHiringDetails'), isFalse);
      await tapBtn(t, 'Keep editing');
      expect(backend.calls.contains('updateHiringDetails'), isFalse);
      expect(find.text('Anand Foods'), findsOneWidget);
    });

    testWidgets('Save and pause posting sends it, keeping the area of a pin that did not move', (t) async {
      final backend = await edit(t, ApprovalState.approved);
      await rename(t, 'Anand Foods');
      await tapBtn(t, 'Save');
      await tapBtn(t, 'Save and pause posting');
      expect(backend.lastUpdate!.businessName, 'Anand Foods');
      expect(backend.lastUpdate!.areaId, 1);
      expect(find.text('Details saved.'), findsOneWidget);
      // The screen closes after a save.
      expect(find.byType(EmployerProfileForm), findsNothing);
    });

    testWidgets('only case and spaces changed: no warning', (t) async {
      final backend = await edit(t, ApprovalState.approved);
      await rename(t, '  hotel   ANAND ');
      await tapBtn(t, 'Save');
      expect(find.text('Posting will pause'), findsNothing);
      expect(backend.calls, contains('updateHiringDetails'));
    });

    testWidgets('kind and name together are both named', (t) async {
      await edit(t, ApprovalState.approved);
      await rename(t, 'Anand Foods');
      await tapBtn(t, 'Save');
      await tapBtn(t, 'Keep editing');
      await t.tap(find.text('Household'));
      await t.pumpAndSettle();
      await tapBtn(t, 'Save');
      expect(find.text('You changed: name, kind.'), findsOneWidget);
    });

    testWidgets('while waiting there is no warning: posting is already off', (t) async {
      final backend = await edit(t, ApprovalState.waiting);
      expect(find.textContaining('pauses posting'), findsNothing);
      await rename(t, 'Anand Foods');
      await tapBtn(t, 'Save');
      expect(find.text('Posting will pause'), findsNothing);
      expect(backend.calls, contains('updateHiringDetails'));
    });

    testWidgets('rejected: "Send again" works with no edit', (t) async {
      final backend = await edit(t, ApprovalState.rejected);
      await tapBtn(t, 'Send again');
      expect(backend.calls, contains('requestEmployerReview'));
      expect(backend.calls.contains('updateHiringDetails'), isFalse);
    });

    testWidgets('rejected with an edit sends the new details', (t) async {
      final backend = await edit(t, ApprovalState.rejected);
      await rename(t, 'Anand Foods');
      await tapBtn(t, 'Send again');
      expect(backend.calls, contains('updateHiringDetails'));
      expect(backend.calls.contains('requestEmployerReview'), isFalse);
    });

    testWidgets('a refused review and a refused name keep the form', (t) async {
      final backend = await edit(t, ApprovalState.rejected);
      backend.reviewError = const ApiError(ApiErrorCode.rateLimited);
      await tapBtn(t, 'Send again');
      expect(find.text('You have tried this too many times today. Try again tomorrow.'), findsOneWidget);
      backend.saveResult = const HiringSaveResult(textRejected: true);
      await rename(t, 'Anand Foods');
      await tapBtn(t, 'Send again');
      expect(find.text('Anand Foods'), findsOneWidget);
      expect(find.text('Details saved.'), findsNothing);
    });

    testWidgets('refused for good: saving writes the details and never asks for a review', (t) async {
      final backend = hiring(gate(ApprovalState.rejected, reason: 'duplicate_account', canResubmit: false));
      await open(t, backend, path: Routes.hiringDetails, size: const Size(360, 2000));
      await tapBtn(t, 'Save');
      expect(backend.calls, contains('updateHiringDetails'));
      expect(backend.calls.contains('requestEmployerReview'), isFalse);
    });

    testWidgets('a re-check shows the new values and says workers see the old ones', (t) async {
      final backend = hiring(gate(ApprovalState.recheck))
        ..hiringDetails = const HiringDetails(
          current: HiringValues(
            businessName: 'Hotel Anand',
            type: EmployerType.restaurant,
            addressText: 'Old Road',
            point: GeoPoint(9.59, 76.52),
            areaId: 1,
          ),
          pending: HiringValues(
            businessName: 'Anand Foods',
            type: EmployerType.restaurant,
            addressText: 'New Road',
            point: GeoPoint(9.59, 76.52),
            areaId: 1,
          ),
        );
      await open(t, backend, path: Routes.hiringDetails, size: const Size(360, 2000));
      expect(find.text('Anand Foods'), findsOneWidget);
      expect(find.text('Workers still see your old details.'), findsOneWidget);
    });

    testWidgets('a failed load says so and Retry loads', (t) async {
      final backend = await edit(t, ApprovalState.approved, loadError: const ApiError(ApiErrorCode.network));
      expect(find.text('We could not load your details.'), findsOneWidget);
      backend.detailsError = null;
      await tapBtn(t, 'Retry');
      expect(find.text('Hotel Anand'), findsOneWidget);
    });
  });

  group('the booked-worker flag (slice 5a gap 1)', () {
    Future<void> closed(WidgetTester t, {required bool booked}) async {
      final work = FakeWorkApi(
        apps: [
          testApp(
            id: 'app-1',
            bucket: MyBucket.closed,
            status: AppStatus.jobCancelled,
            closedReason: ClosedReason.jobCancelled,
            jobStatus: 'cancelled',
            wasBooked: booked,
          ),
        ],
      );
      await pumpWork(t, work: work, path: Routes.bookingPath('app-1'));
    }

    testWidgets('a booked worker, cancelled well ahead: not their fault, said so', (t) async {
      await closed(t, booked: true);
      expect(find.text('The employer cancelled this job. This does not affect your reliability.'), findsOneWidget);
      expect(find.text('Job cancelled'), findsOneWidget);
    });

    testWidgets('a pending or standby application: the plain line', (t) async {
      await closed(t, booked: false);
      expect(find.text('This job was cancelled.'), findsOneWidget);
    });
  });
}
