import 'package:flutter/foundation.dart';

import '../../app/router.dart';
import '../../data/alerts/alert_models.dart';
import '../../data/work/work_models.dart';

/// A sheet that opens over the target screen.
enum AlertSheet { stillComing }

/// Where a tap on a row goes (UX 1.5). Pure, so the whole table is tested
/// without a widget tree.
@immutable
class AlertTarget {
  const AlertTarget(this.path, {this.sheet, this.tab = false, this.myJobsChip, this.jobId});

  final String path;
  final AlertSheet? sheet;

  /// A tab root (go) rather than a screen on top of the tabs (push).
  final bool tab;
  final MyBucket? myJobsChip;

  /// The employer's post the target needs to exist (checked against My Posts).
  final String? jobId;
}

/// [recordApplication] finds the application of a money record (the row only
/// carries the record id).
AlertTarget alertTarget(AlertEntry a, {String? Function(String recordId)? recordApplication}) {
  final job = a.jobId;
  final app = a.applicationId;
  AlertTarget booking({AlertSheet? sheet}) => app != null
      ? AlertTarget(Routes.bookingPath(app), sheet: sheet)
      : const AlertTarget(Routes.myJobs, tab: true);

  if (a.space == AlertSpace.employer) {
    switch (a.type) {
      case AlertType.applicationReceived || AlertType.applicationWithdrawn || AlertType.workerUnconfirmed:
        return job != null ? AlertTarget(Routes.applicantsPath(job), jobId: job) : const AlertTarget(Routes.posts, tab: true);
      case AlertType.markAttendanceReminder:
        return job != null ? AlertTarget(Routes.attendancePath(job), jobId: job) : const AlertTarget(Routes.posts, tab: true);
      case AlertType.jobAutoCompleted || AlertType.jobHeld || AlertType.jobRemoved || AlertType.jobPublished || AlertType.accountNotice:
        return job != null ? AlertTarget(Routes.postDetailPath(job), jobId: job) : const AlertTarget(Routes.posts, tab: true);
      case AlertType.compensationReceived || AlertType.compensationReminder:
        return const AlertTarget(Routes.owed);
      case AlertType.ratePrompt || AlertType.ratingRevealed:
        return job != null ? AlertTarget(Routes.postDetailPath(job), jobId: job) : const AlertTarget(Routes.posts, tab: true);
      case AlertType.disputeOpened:
        return job != null ? AlertTarget(Routes.attendancePath(job), jobId: job) : const AlertTarget(Routes.posts, tab: true);
      default:
        // Approval results, hiring paused or open again: My Posts, where the status card is on top.
        return const AlertTarget(Routes.posts, tab: true);
    }
  }

  switch (a.type) {
    case AlertType.confirmAttendance:
      final prompt = a.kind == 'prompt' || a.kind == 'nudge';
      return booking(sheet: prompt ? AlertSheet.stillComing : null);
    case AlertType.applicationRejected:
      return const AlertTarget(Routes.myJobs, tab: true, myJobsChip: MyBucket.closed);
    case AlertType.sameDayRescue:
      return const AlertTarget(Routes.jobs, tab: true);
    case AlertType.reliabilityStep:
      return a.kind == 'back' ? const AlertTarget(Routes.jobs, tab: true) : const AlertTarget(Routes.myReliability);
    case AlertType.applicationsPaused:
      return const AlertTarget(Routes.myReliability);
    case AlertType.compensationOwed || AlertType.compensationPaidPrompt || AlertType.compensationReceived:
      final rec = a.recordId;
      final owner = rec == null ? null : recordApplication?.call(rec);
      return owner != null ? AlertTarget(Routes.bookingPath(owner)) : const AlertTarget(Routes.myJobs, tab: true);
    default:
      return booking();
  }
}
