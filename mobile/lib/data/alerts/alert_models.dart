import 'package:flutter/foundation.dart';

/// Which space a row belongs to (D19). Decided by the server when the row is written.
enum AlertSpace {
  seeker,
  employer;

  String get wire => name;

  static AlertSpace? parse(Object? s) => switch (s) {
    'seeker' => seeker,
    'employer' => employer,
    _ => null,
  };
}

/// The notification types the server writes. A type this build does not know
/// reads as [unknown] and gets the neutral text (a new server never breaks an old app).
enum AlertType {
  applicationReceived('application_received'),
  applicationAccepted('application_accepted'),
  applicationRejected('application_rejected'),
  applicationWithdrawn('application_withdrawn'),
  applicationBackup('application_backup'),
  backupPromoted('backup_promoted'),
  backupReleased('backup_released'),
  confirmAttendance('confirm_attendance'),
  workerUnconfirmed('worker_unconfirmed'),
  workerUnaccepted('worker_unaccepted'),
  jobCancelled('job_cancelled'),
  jobEdited('job_edited'),
  jobEditReconfirm('job_edit_reconfirm'),
  jobReminder('job_reminder'),
  jobHeld('job_held'),
  jobRemoved('job_removed'),
  jobPublished('job_published'),
  markAttendanceReminder('mark_attendance_reminder'),
  jobAutoCompleted('job_auto_completed'),
  paidPrompt('paid_prompt'),
  paidReminder('paid_reminder'),
  ratePrompt('rate_prompt'),
  ratingRevealed('rating_revealed'),
  compensationOwed('compensation_owed'),
  compensationPaidPrompt('compensation_paid_prompt'),
  compensationReceived('compensation_received'),
  compensationReminder('compensation_reminder'),
  sameDayRescue('same_day_rescue'),
  disputeOpened('dispute_opened'),
  applicationsPaused('applications_paused'),
  savedSearchMatch('saved_search_match'),
  accountNotice('account_notice'),
  employerApproved('employer_approved'),
  employerRefused('employer_refused'),
  employerCallMissed('employer_call_missed'),
  hiringPaused('hiring_paused'),
  hiringResumed('hiring_resumed'),
  employerWaiting('employer_waiting'),
  disputeResolved('dispute_resolved'),
  reliabilityStep('reliability_step'),
  unknown('');

  const AlertType(this.wire);
  final String wire;

  static AlertType parse(Object? s) {
    for (final t in values) {
      if (t.wire.isNotEmpty && t.wire == s) return t;
    }
    return unknown;
  }
}

/// The only payload keys the server may write (C9 allow-list). Anything else is dropped here too.
const Set<String> _payloadKeys = {
  'job_id',
  'application_id',
  'record_id',
  'n',
  'count',
  'day',
  'tier',
  'auto',
  'event',
  'has_backup',
  'until',
  'kind',
  'replaced_by_application_id',
  'compensation_inr',
  'under_review',
  'reason',
  'rate_until',
};

/// One row of `list_notifications`. Holds ids, flags and numbers only: the
/// server sends no title, no body, no name, no phone and no address.
@immutable
class AlertEntry {
  const AlertEntry({
    required this.id,
    required this.type,
    required this.space,
    required this.createdAt,
    this.payload = const {},
    this.readAt,
    this.jobTitle,
    this.startAt,
    this.amountInr,
  });

  final String id;
  final AlertType type;
  final AlertSpace space;
  final DateTime createdAt;
  final DateTime? readAt;
  final Map<String, Object?> payload;

  /// Read-time facts from the server (null when the job is held or removed, or there is no amount).
  final String? jobTitle;
  final DateTime? startAt;
  final int? amountInr;

  bool get unread => readAt == null;

  String? str(String key) {
    final v = payload[key];
    return v is String && v.isNotEmpty ? v : null;
  }

  int? num_(String key) {
    final v = payload[key];
    if (v is num) return v.toInt();
    if (v is String) return int.tryParse(v);
    return null;
  }

  bool flag(String key) {
    final v = payload[key];
    return v == true || v == 'true';
  }

  String? get jobId => str('job_id');
  String? get applicationId => str('application_id');
  String? get recordId => str('record_id');
  String? get kind => str('kind');

  AlertEntry asRead(DateTime at) => AlertEntry(
    id: id,
    type: type,
    space: space,
    createdAt: createdAt,
    readAt: readAt ?? at,
    payload: payload,
    jobTitle: jobTitle,
    startAt: startAt,
    amountInr: amountInr,
  );

  static AlertEntry? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final space = AlertSpace.parse(raw['space']);
    final created = DateTime.tryParse('${raw['created_at']}');
    if (id is! String || space == null || created == null) return null;
    final p = raw['payload'];
    final payload = <String, Object?>{};
    if (p is Map) {
      for (final e in p.entries) {
        final v = e.value;
        if (_payloadKeys.contains(e.key) && (v is String || v is num || v is bool)) payload[e.key as String] = v;
      }
    }
    final readAt = raw['read_at'] == null ? null : DateTime.tryParse('${raw['read_at']}');
    return AlertEntry(
      id: id,
      type: AlertType.parse(raw['type']),
      space: space,
      createdAt: created,
      readAt: readAt,
      payload: payload,
      jobTitle: raw['job_title'] is String && (raw['job_title'] as String).isNotEmpty ? raw['job_title'] as String : null,
      startAt: raw['start_at'] == null ? null : DateTime.tryParse('${raw['start_at']}'),
      amountInr: raw['amount_inr'] is num ? (raw['amount_inr'] as num).toInt() : null,
    );
  }

  /// The saved form (no field beyond the allow-list).
  Map<String, Object?> toJson() => {
    'id': id,
    'type': type.wire,
    'space': space.wire,
    'payload': payload,
    'created_at': createdAt.toUtc().toIso8601String(),
    'read_at': readAt?.toUtc().toIso8601String(),
    'job_title': jobTitle,
    'start_at': startAt?.toUtc().toIso8601String(),
    'amount_inr': amountInr,
  };
}

/// The position after a page: the pair the server gave back.
@immutable
class AlertCursor {
  const AlertCursor(this.before, this.beforeId);
  final String before;
  final String beforeId;
}

@immutable
class AlertsPage {
  const AlertsPage({required this.items, this.hasMore = false, this.next});
  final List<AlertEntry> items;
  final bool hasMore;
  final AlertCursor? next;

  static AlertsPage? fromJson(Object? raw) {
    if (raw is! Map || raw['items'] is! List) return null;
    final before = raw['next_before'];
    final beforeId = raw['next_before_id'];
    final more = raw['has_more'] == true;
    return AlertsPage(
      items: [for (final r in raw['items'] as List) ?AlertEntry.fromJson(r)],
      hasMore: more,
      next: more && before is String && beforeId is String ? AlertCursor(before, beforeId) : null,
    );
  }
}

/// `unread_count`: the number in each space.
@immutable
class UnreadCounts {
  const UnreadCounts({this.seeker = 0, this.employer = 0});
  final int seeker;
  final int employer;

  int get total => seeker + employer;
  int of(AlertSpace s) => s == AlertSpace.seeker ? seeker : employer;

  UnreadCounts withSpace(AlertSpace s, int n) =>
      s == AlertSpace.seeker ? UnreadCounts(seeker: n, employer: employer) : UnreadCounts(seeker: seeker, employer: n);

  static UnreadCounts? fromJson(Object? raw) {
    if (raw is! Map) return null;
    int n(Object? v) => v is num && v >= 0 ? v.toInt() : 0;
    return UnreadCounts(seeker: n(raw['seeker']), employer: n(raw['employer']));
  }

  @override
  bool operator ==(Object other) => other is UnreadCounts && other.seeker == seeker && other.employer == employer;

  @override
  int get hashCode => Object.hash(seeker, employer);
}

/// One open same-day job from `rescue_jobs` (card fields only).
@immutable
class RescueJob {
  const RescueJob({required this.jobId, required this.title, required this.startAt});
  final String jobId;
  final String title;
  final DateTime startAt;
}

/// `rescue_jobs`: the day (IST `YYYY-MM-DD`) of the open window and the jobs.
/// [day] null means there is no window. A day with no [jobs] is the "no jobs
/// are open yet" note.
@immutable
class RescueState {
  const RescueState({this.day, this.jobs = const [], this.hidden = false});
  final String? day;

  /// The worker hid this window (kept on the server, so it holds on every phone).
  final bool hidden;
  final List<RescueJob> jobs;

  bool get hasWindow => day != null;

  static RescueState? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final day = raw['day'];
    final items = raw['items'];
    if (items is! List) return null;
    final jobs = <RescueJob>[];
    for (final r in items) {
      if (r is! Map) continue;
      final id = r['job_id'];
      final title = r['title'];
      final start = DateTime.tryParse('${r['start_at']}');
      if (id is String && title is String && start != null) jobs.add(RescueJob(jobId: id, title: title, startAt: start));
    }
    return RescueState(day: day is String ? day : null, jobs: jobs, hidden: raw['hidden'] == true);
  }
}
