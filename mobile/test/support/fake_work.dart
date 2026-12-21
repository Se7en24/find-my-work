import 'dart:async';

import 'package:find_my_work/core/launcher.dart';
import 'package:find_my_work/data/employer/job_models.dart' show PayType;
import 'package:find_my_work/data/identity/api_error.dart';
import 'package:find_my_work/data/work/local_stores.dart';
import 'package:find_my_work/data/work/work_api.dart';
import 'package:find_my_work/data/work/work_models.dart';

import 'fakes.dart';

/// A booking 27 hours from [feedNow] (tomorrow afternoon in Kottayam).
MyApplication testApp({
  String id = 'app-1',
  String jobId = 'job-1',
  String title = 'Tea stall helper',
  MyBucket bucket = MyBucket.pending,
  AppStatus? status,
  double startHours = 27,
  double lengthHours = 6,
  String employer = 'Hotel Anand',
  bool canConfirm = false,
  DateTime? confirmedAt,
  int? standby,
  bool movedUp = false,
  bool contactAllowed = false,
  DateTime? contactExpiresAt,
  CancelAction? cancel,
  bool underReview = false,
  String jobStatus = 'open',
  String? area = 'Kottayam',
  bool awaitingCompletion = false,
  AttendanceOutcome? outcome,
  bool closedAutomatically = false,
  ClosedReason? closedReason,
  CompState? compState,
  int? compAmount,
  String? rescueDay,
  String? compensationId,
  bool? wasBooked,
  DateTime? flagAt,
  PaidState? paidState,
  bool rated = false,
  bool canRate = false,
  DateTime? rateUntil,
  DisputeState? disputeState,
  bool canDispute = false,
  String? employerId,
}) {
  final start = feedAt(startHours);
  final end = start.add(Duration(minutes: (lengthHours * 60).round()));
  final s =
      status ??
      switch (bucket) {
        MyBucket.confirmed => AppStatus.accepted,
        MyBucket.pending => AppStatus.pending,
        MyBucket.standby => AppStatus.backup,
        MyBucket.done => switch (outcome) {
          AttendanceOutcome.noShow => AppStatus.noShow,
          AttendanceOutcome.notMarked => AppStatus.accepted,
          _ => AppStatus.attended,
        },
        MyBucket.closed => AppStatus.rejected,
      };
  return MyApplication(
    id: id,
    jobId: jobId,
    bucket: bucket,
    status: s,
    title: title,
    categorySlug: 'catering_waiter',
    payType: PayType.perDay,
    payInr: 600,
    startAt: start,
    endAt: end,
    employerName: employer,
    appliedAt: feedAt(-2),
    jobStatus: jobStatus,
    underReview: underReview,
    areaName: area,
    standbyPosition: standby ?? (bucket == MyBucket.standby ? 1 : null),
    movedUp: movedUp,
    canConfirm: canConfirm,
    confirmedAt: confirmedAt,
    cancelAction:
        cancel ??
        switch (bucket) {
          MyBucket.pending => CancelAction.withdraw,
          MyBucket.standby => CancelAction.leaveStandby,
          MyBucket.confirmed => awaitingCompletion ? null : CancelAction.cancelBooking,
          MyBucket.done || MyBucket.closed => null,
        },
    contactAllowed: contactAllowed,
    contactExpiresAt: contactExpiresAt ?? (s == AppStatus.accepted ? end.add(const Duration(hours: 48)) : null),
    awaitingCompletion: awaitingCompletion,
    outcome: outcome,
    closedAutomatically: closedAutomatically,
    closedReason: closedReason,
    compensationStatus: compState,
    compensationInr: compAmount,
    rescueDay: rescueDay,
    flagAt: flagAt,
    paidState: paidState,
    rated: rated,
    canRate: canRate,
    rateUntil: rateUntil,
    disputeState: disputeState,
    canDispute: canDispute,
    employerId: employerId,
    compensationId: compensationId,
    wasBooked:
        wasBooked ?? (rescueDay != null || compState != null || confirmedAt != null || closedReason == ClosedReason.removed),
  );
}

ApplicantRow testRow({
  String id = 'a1',
  String name = 'Arun K.',
  AppStatus status = AppStatus.pending,
  ReliabilityPill? pill = ReliabilityPill.fresh,
  double? rating,
  int ratingCount = 0,
  int jobsDone = 0,
  List<ApplyNote> notes = const [ApplyNote.haveBike],
  int? backupPosition,
  bool saidYes = false,
  ContactState contact = ContactState.none,
  bool canUnaccept = false,
  bool canSwap = false,
  AttendanceOutcome? attendance,
  DateTime? canCorrectUntil,
  bool rated = false,
  bool canRate = false,
  DateTime? rateUntil,
  bool disputed = false,
  String? workerId,
}) => ApplicantRow(
  workerId: workerId,
  rated: rated,
  canRate: canRate,
  rateUntil: rateUntil,
  disputed: disputed,
  applicationId: id,
  status: status,
  displayName: name,
  appliedAt: feedAt(-2),
  pill: pill,
  rating: rating,
  ratingCount: ratingCount,
  jobsDone: jobsDone,
  notes: notes,
  backupPosition: backupPosition,
  saidYes: saidYes,
  contactState: contact,
  canUnaccept: canUnaccept,
  canSwap: canSwap,
  attendance: attendance,
  canCorrectUntil: canCorrectUntil,
);

/// One employer-side compensation record.
EmployerOwedItem testOwed({
  String id = 'r1',
  String app = 'a1',
  String job = 'p1',
  String title = 'Wedding waiter',
  String name = 'Arun K.',
  CompState state = CompState.owed,
  int? amount = 200,
  ContactState contact = ContactState.available,
  bool canMarkPaid = true,
  DateTime? autoAt,
  DateTime? until,
  DateTime? settledAt,
}) => EmployerOwedItem(
  recordId: id,
  applicationId: app,
  jobId: job,
  jobTitle: title,
  workerName: name,
  state: state,
  jobStartAt: feedAt(-30),
  amountInr: state == CompState.underReview ? null : amount,
  createdAt: feedAt(-24),
  contactUntil: until ?? feedAt(24 * 6),
  autoSettlesAt: autoAt ?? feedAt(24 * 6),
  contactState: state.isOpen ? contact : ContactState.none,
  canMarkPaid: canMarkPaid && state == CompState.owed,
  settledAt: settledAt,
);

/// One worker-side compensation record.
WorkerOwedItem testWorkerOwed({
  String id = 'r1',
  String app = 'app-1',
  String title = 'Wedding waiter',
  String employer = 'Hotel Anand',
  CompState state = CompState.owed,
  int? amount = 200,
  bool contactAllowed = true,
  bool canSettle = true,
  DateTime? autoAt,
}) => WorkerOwedItem(
  recordId: id,
  applicationId: app,
  jobTitle: title,
  employerName: employer,
  state: state,
  jobStartAt: feedAt(-30),
  amountInr: amount,
  createdAt: feedAt(-24),
  contactUntil: feedAt(24 * 6),
  autoSettlesAt: autoAt ?? feedAt(24 * 6),
  contactAllowed: state.isOpen && contactAllowed,
  canSettle: state.isOpen && canSettle,
);

/// The number the fake hands out. It must never appear on a screen except in
/// the fallback sheet.
const String fakeNumber = '+919999900077';

/// Fake work backend: a tiny in-memory server. Records every call and lets a
/// test script failures and delays.
class FakeWorkApi implements WorkApi {
  FakeWorkApi({List<MyApplication>? apps}) : apps = apps ?? [];

  List<MyApplication> apps;
  List<ApplicantRow> applicantRows = [];
  ApplicantJob job = ApplicantJob(
    jobId: 'p1',
    title: 'Wedding waiter',
    startAt: feedAt(48),
    endAt: feedAt(54),
    neededCount: 3,
    confirmedCount: 0,
    backupCount: 1,
    backupFilled: 0,
  );

  final List<String> calls = [];

  ApiError? applyError;
  ApplyResult applyResult = const ApplyResult(applicationId: 'new-app');
  ApiError? withdrawError;
  WithdrawResult withdrawResult = const WithdrawResult(cancelKind: 'early');
  ApiError? previewError;
  CancelPreview preview = const CancelPreview(kind: 'early');
  ApiError? confirmError;
  ApiError? listError;
  ApiError? contactError;
  ApiError? placeError;
  JobPlace place = const JobPlace(lat: 9.59, lng: 76.52, address: 'Main Road, Near the bus stand', employerName: 'Hotel Anand');
  ApiError? applicantsError;
  ApiError? decideError;
  ApiError? unacceptError;
  ApiError? removePreviewError;
  final List<RemovePreview> removePreviews = [];
  RemovePreview removePreviewValue = const RemovePreview(
    tier: 0,
    workerName: 'Arun K.',
    reasons: ['not_responding', 'found_other_worker', 'worker_asked', 'schedule_change', 'emergency', 'other'],
  );
  ApiError? jobCancelPreviewError;
  final List<JobCancelPreview> jobCancelPreviews = [];
  JobCancelPreview jobCancelPreviewValue = const JobCancelPreview(tier: 0);
  ApiError? cancelJobError;
  CancelJobResult cancelJobResult = const CancelJobResult();
  String? lastJobCancelReason;
  UnacceptResult unacceptResult = const UnacceptResult();
  MyCompensation compensation = const MyCompensation(employer: EmployerOwed());
  ApiError? compensationError;
  Completer<void>? holdCompensation;
  ApiError? paidError;
  ApiError? receivedError;
  final List<String> paidRecords = [];
  final List<String> receivedRecords = [];
  ApiError? completeError;
  final List<List<AttendanceEntry>> completedMarks = [];
  ApiError? markError;
  final List<(String, bool)> markedOne = [];
  Completer<void>? holdApply;
  Completer<void>? holdList;
  Completer<void>? holdContact;
  List<ApplyNote>? lastNotes;
  String? lastReason;

  /// The reason of every withdraw call, null when none was passed.
  final List<WorkerCancelReason?> withdrawReasons = [];
  String? lastPreferred;

  int count(String call) => calls.where((c) => c == call).length;

  @override
  Future<ApplyResult> apply(String jobId, List<ApplyNote> notes) async {
    calls.add('apply');
    lastNotes = notes;
    if (holdApply != null) await holdApply!.future;
    if (applyError != null) throw applyError!;
    return applyResult;
  }

  @override
  Future<WithdrawResult> withdraw(String applicationId, {WorkerCancelReason? reason}) async {
    calls.add('withdraw');
    withdrawReasons.add(reason);
    if (withdrawError != null) throw withdrawError!;
    apps = [
      for (final a in apps)
        if (a.id == applicationId)
          testApp(id: a.id, jobId: a.jobId, title: a.title, bucket: MyBucket.closed, status: AppStatus.withdrawn)
        else
          a,
    ];
    return withdrawResult;
  }

  @override
  Future<CancelPreview> cancelPreview(String applicationId) async {
    calls.add('cancelPreview');
    if (previewError != null) throw previewError!;
    return preview;
  }

  @override
  Future<void> confirmComing(String applicationId) async {
    calls.add('confirm');
    if (confirmError != null) throw confirmError!;
    apps = [
      for (final a in apps)
        if (a.id == applicationId)
          testApp(
            id: a.id,
            jobId: a.jobId,
            title: a.title,
            bucket: MyBucket.confirmed,
            confirmedAt: feedNow,
            contactAllowed: true,
          )
        else
          a,
    ];
  }

  @override
  Future<MyApplicationsPage> myApplications(MyBucket bucket, {int limit = 30, ListCursor? after}) async {
    calls.add('my:${bucket.name}');
    if (holdList != null) await holdList!.future;
    if (listError != null) throw listError!;
    final all = [
      for (final a in apps)
        if (a.bucket == bucket) a,
    ];
    final from = after == null ? 0 : all.indexWhere((a) => a.id == after.id) + 1;
    final page = all.skip(from).take(limit).toList();
    return MyApplicationsPage(
      items: page,
      counts: {for (final b in MyBucket.values) b: apps.where((a) => a.bucket == b).length},
      asOf: feedNow,
      next: from + page.length < all.length ? ListCursor('t', page.last.id) : null,
    );
  }

  // Slice 6
  ApiError? paidAnswerError;
  ApiError? ratingError;
  ApiError? disputeError;
  ApiError? ratingsError;
  PaidState notYetAnswer = PaidState.notYet;
  List<PendingRating> pending = [];
  final Map<String, RatingsView> ratingsByRole = {};
  final List<({String app, int stars, String? tag})> submitted = [];
  final List<({String app, DisputeReason? reason})> disputes = [];

  void _patch(String id, MyApplication Function(MyApplication a) f) => apps = [for (final a in apps) a.id == id ? f(a) : a];

  @override
  Future<void> confirmPaid(String applicationId) async {
    calls.add('paid:yes');
    if (paidAnswerError != null) throw paidAnswerError!;
    _patch(applicationId, (a) => a.withSlice6(paidState: PaidState.yes));
  }

  @override
  Future<PaidState> paidNotYet(String applicationId) async {
    calls.add('paid:notyet');
    if (paidAnswerError != null) throw paidError!;
    _patch(applicationId, (a) => a.withSlice6(paidState: notYetAnswer));
    return notYetAnswer;
  }

  @override
  Future<void> submitRating(String applicationId, int stars, {String? tag}) async {
    calls.add('rate:$stars');
    if (ratingError != null) throw ratingError!;
    submitted.add((app: applicationId, stars: stars, tag: tag));
    _patch(applicationId, (a) => a.withSlice6(rated: true, canRate: false));
    applicantRows = [
      for (final r in applicantRows)
        if (r.applicationId == applicationId)
          testRow(id: r.applicationId, name: r.displayName, status: r.status, attendance: r.attendance, canCorrectUntil: r.canCorrectUntil, rated: true)
        else
          r,
    ];
  }

  @override
  Future<List<PendingRating>> pendingRatings() async => pending;

  @override
  Future<RatingsView> ratings(String role) async {
    calls.add('ratings:$role');
    if (ratingsError != null) throw ratingsError!;
    return ratingsByRole[role] ?? const RatingsView();
  }

  @override
  Future<void> disputeAttendance(String applicationId, DisputeReason? reason) async {
    calls.add('dispute');
    if (disputeError != null) throw disputeError!;
    disputes.add((app: applicationId, reason: reason));
    _patch(applicationId, (a) => a.withSlice6(disputeState: DisputeState.open, canDispute: false));
  }

  Standing standingValue = const Standing(step: StandingStep.good);
  ApiError? standingError;

  @override
  Future<Standing> standing() async {
    calls.add('standing');
    if (standingError != null) throw standingError!;
    return standingValue;
  }

  ApiError? remindError;
  DateTime remindNext = feedAt(2);

  @override
  Future<DateTime?> remind(String applicationId) async {
    calls.add('remind:$applicationId');
    if (remindError != null) throw remindError!;
    return remindNext;
  }

  @override
  Future<Contact> contact(String applicationId) async {
    calls.add('contact');
    if (holdContact != null) await holdContact!.future;
    if (contactError != null) throw contactError!;
    return const Contact(phoneE164: fakeNumber, whatsappUrl: 'https://wa.me/919999900077');
  }

  @override
  Future<JobPlace> jobPlace(String applicationId) async {
    calls.add('jobPlace');
    if (placeError != null) throw placeError!;
    return place;
  }

  static ApplicantBucket bucketOf(AppStatus s) => switch (s) {
    AppStatus.pending => ApplicantBucket.pending,
    AppStatus.accepted || AppStatus.attended || AppStatus.noShow => ApplicantBucket.confirmed,
    AppStatus.backup => ApplicantBucket.backup,
    _ => ApplicantBucket.closed,
  };

  @override
  Future<ApplicantsPage> applicants(String jobId, ApplicantBucket bucket, {int limit = 30, ListCursor? after}) async {
    calls.add('applicants:${bucket.name}');
    if (holdList != null) await holdList!.future;
    if (applicantsError != null) throw applicantsError!;
    final all = [
      for (final r in applicantRows)
        if (bucketOf(r.status) == bucket) r,
    ];
    return ApplicantsPage(
      job: job,
      items: all.take(limit).toList(),
      counts: {for (final b in ApplicantBucket.values) b: applicantRows.where((r) => bucketOf(r.status) == b).length},
    );
  }

  @override
  Future<DecideOutcome> decide(String applicationId, {required bool accept}) async {
    calls.add('decide:${accept ? 'accept' : 'reject'}:$applicationId');
    if (decideError != null) throw decideError!;
    final outcome = !accept
        ? DecideOutcome.rejected
        : (job.confirmedCount < job.neededCount ? DecideOutcome.confirmed : DecideOutcome.backup);
    applicantRows = [
      for (final r in applicantRows)
        if (r.applicationId == applicationId)
          testRow(
            id: r.applicationId,
            name: r.displayName,
            status: switch (outcome) {
              DecideOutcome.confirmed => AppStatus.accepted,
              DecideOutcome.backup => AppStatus.backup,
              DecideOutcome.rejected => AppStatus.rejected,
            },
            contact: outcome == DecideOutcome.confirmed ? ContactState.waitingWorker : ContactState.none,
            canUnaccept: outcome == DecideOutcome.confirmed,
            backupPosition: outcome == DecideOutcome.backup ? 1 : null,
          )
        else
          r,
    ];
    return outcome;
  }

  @override
  Future<RemovePreview> removePreview(String applicationId) async {
    calls.add('removePreview');
    if (removePreviewError != null) throw removePreviewError!;
    return removePreviews.isNotEmpty ? removePreviews.removeAt(0) : removePreviewValue;
  }

  @override
  Future<UnacceptResult> unaccept(String applicationId, String reason, {String? preferredBackup}) async {
    calls.add('unaccept');
    lastReason = reason;
    lastPreferred = preferredBackup;
    if (unacceptError != null) throw unacceptError!;
    return unacceptResult;
  }

  @override
  Future<JobCancelPreview> jobCancelPreview(String jobId) async {
    calls.add('jobCancelPreview');
    if (jobCancelPreviewError != null) throw jobCancelPreviewError!;
    return jobCancelPreviews.isNotEmpty ? jobCancelPreviews.removeAt(0) : jobCancelPreviewValue;
  }

  @override
  Future<CancelJobResult> cancelJob(String jobId, String reason) async {
    calls.add('cancelJob');
    lastJobCancelReason = reason;
    if (cancelJobError != null) throw cancelJobError!;
    return cancelJobResult;
  }

  @override
  Future<MyCompensation> myCompensation() async {
    calls.add('myCompensation');
    if (holdCompensation != null) await holdCompensation!.future;
    if (compensationError != null) throw compensationError!;
    return compensation;
  }

  @override
  Future<void> markCompensationPaid(String recordId) async {
    calls.add('markPaid');
    if (paidError != null) throw paidError!;
    paidRecords.add(recordId);
    final e = compensation.employer;
    if (e != null) {
      compensation = MyCompensation(
        worker: compensation.worker,
        employer: EmployerOwed(
          owedTotalInr: e.owedTotalInr,
          owedCount: e.owedCount,
          postingBlocked: e.postingBlocked,
          cancelsLate: e.cancelsLate,
          items: [
            for (final i in e.items)
              if (i.recordId == recordId) testOwed(id: i.recordId, app: i.applicationId, name: i.workerName, state: CompState.employerSaysPaid, canMarkPaid: false) else i,
          ],
        ),
      );
    }
  }

  @override
  Future<void> confirmCompensationReceived(String recordId) async {
    calls.add('confirmReceived');
    if (receivedError != null) throw receivedError!;
    receivedRecords.add(recordId);
    final w = compensation.worker;
    compensation = MyCompensation(
      worker: WorkerOwed(
        items: [
          for (final i in w.items)
            if (i.recordId == recordId)
              WorkerOwedItem(
                recordId: i.recordId,
                applicationId: i.applicationId,
                jobTitle: i.jobTitle,
                employerName: i.employerName,
                state: CompState.received,
                amountInr: i.amountInr,
                jobStartAt: i.jobStartAt,
              )
            else
              i,
        ],
      ),
      employer: compensation.employer,
    );
  }

  @override
  Future<void> completeJob(String jobId, List<AttendanceEntry> marks) async {
    calls.add('completeJob');
    if (completeError != null) throw completeError!;
    completedMarks.add(marks);
    // The server completes the job: marks are stored and the 48 hour window opens.
    job = ApplicantJob(
      jobId: job.jobId,
      title: job.title,
      startAt: job.startAt,
      endAt: job.endAt,
      neededCount: job.neededCount,
      confirmedCount: job.confirmedCount,
      backupCount: job.backupCount,
      backupFilled: job.backupFilled,
      status: 'completed',
      completedAt: feedNow,
    );
    applicantRows = [
      for (final r in applicantRows)
        if (marks.any((m) => m.applicationId == r.applicationId))
          testRow(
            id: r.applicationId,
            name: r.displayName,
            status: marks.firstWhere((m) => m.applicationId == r.applicationId).attended ? AppStatus.attended : AppStatus.noShow,
            attendance: marks.firstWhere((m) => m.applicationId == r.applicationId).attended
                ? AttendanceOutcome.attended
                : AttendanceOutcome.noShow,
            canCorrectUntil: feedAt(48),
          )
        else
          r,
    ];
  }

  @override
  Future<void> markAttendance(String applicationId, {required bool attended}) async {
    calls.add('markAttendance');
    if (markError != null) throw markError!;
    markedOne.add((applicationId, attended));
  }
}

/// Records what the app asked the phone to open.
class FakeLauncher implements ContactLauncher {
  final List<String> opened = [];
  bool succeed = true;

  @override
  Future<bool> dial(String phoneE164) async {
    opened.add('dial:$phoneE164');
    return succeed;
  }

  @override
  Future<bool> whatsApp(String url) async {
    opened.add('whatsapp:$url');
    return succeed;
  }

  @override
  Future<bool> directions(double lat, double lng) async {
    opened.add('directions:$lat,$lng');
    return succeed;
  }
}

class MemoryMyJobsCache implements MyJobsCache {
  SavedJobs? saved;
  String? user;
  int clears = 0;

  @override
  Future<SavedJobs?> read(String userId) async => user == userId ? saved : null;

  @override
  Future<void> write(String userId, SavedJobs jobs) async {
    user = userId;
    saved = jobs;
  }

  @override
  Future<void> clear() async {
    clears++;
    saved = null;
    user = null;
  }
}
