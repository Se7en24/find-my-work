import 'package:flutter/widgets.dart';

import '../../core/format.dart';
import '../../core/icons.dart';
import '../../data/alerts/alert_models.dart';
import '../../l10n/app_localizations.dart';
import '../work/work_common.dart';

/// What the app knows about the job behind a row. The server's row carries ids
/// only (no title, name or time), so the text is made here from the lists the
/// app already holds. Any piece may be missing: the row then falls back to a
/// plain line that still says what happened.
@immutable
class AlertInfo {
  const AlertInfo({this.job, this.start, this.place, this.amount, this.canConfirm = false});

  final String? job;
  final DateTime? start;
  final String? place;
  final int? amount;

  /// The worker still has to say "Yes, I'm coming" (a new employer).
  final bool canConfirm;

  static const AlertInfo none = AlertInfo();
}

@immutable
class AlertText {
  const AlertText({required this.title, required this.body, required this.icon});
  final String title;
  final String body;
  final IconData icon;
}

String _cut(String s, int n) => s.length <= n ? s : '${s.substring(0, n - 1).trimRight()}…';

/// "Sat 9 AM", or "today 9 AM" when the job starts on the day the alert came.
String alertWhen(AppLocalizations l, DateTime start, DateTime sentAt) {
  final a = FmwFormat.ist(start);
  final b = FmwFormat.ist(sentAt);
  if (a.year == b.year && a.month == b.month && a.day == b.day) return l.alertWhenToday(FmwFormat.time(a));
  return whenShort(start);
}

/// The title and body of one row. The same words as the push (D31, UX section 4);
/// no phone number, address, name or reason is ever put in.
AlertText composeAlert(AppLocalizations l, AlertEntry a, AlertInfo i, {required DateTime now}) {
  final hasJob = i.job != null && i.start != null;
  final job = _cut(i.job ?? '', 28);
  final when = hasJob ? alertWhen(l, i.start!, a.createdAt) : '';
  final place = _cut(i.place ?? l.alertPlaceFallback, 24);
  String withJob(String Function() f) => hasJob ? f() : l.notifOpenBody;

  AlertText t(String title, String body, IconData icon) => AlertText(title: title, body: body, icon: icon);

  switch (a.type) {
    case AlertType.applicationReceived:
      final n = a.num_('n') ?? 1;
      return t(n > 1 ? l.notifApplicantsTitle(n) : l.notifApplicantTitle, withJob(() => l.notifApplicantBody(job, when)), FmwIcons.userPlus);
    case AlertType.applicationAccepted:
      return t(
        l.notifConfirmedTitle,
        withJob(() => i.canConfirm ? l.notifConfirmedNewBody(job, when) : l.notifConfirmedBody(job, when)),
        FmwIcons.check,
      );
    case AlertType.applicationBackup:
      final swap = a.str('reason') == 'unconfirmed_swap';
      return t(l.notifStandbyTitle, withJob(() => swap ? l.notifSwappedBody(job, when) : l.notifStandbyBody(job, when)), FmwIcons.hourglass);
    case AlertType.applicationRejected:
      return t(l.notifRejectedTitle, withJob(() => l.notifRejectedBody(job, when)), FmwIcons.info);
    case AlertType.backupPromoted:
      return t(
        l.notifPromotedTitle,
        withJob(() => i.canConfirm ? l.notifPromotedNewBody(job, when) : l.notifPromotedBody(job, when)),
        FmwIcons.arrowUp,
      );
    case AlertType.backupReleased:
      return t(l.notifBackupReleasedTitle, withJob(() => l.notifBackupReleasedBody(job, when)), FmwIcons.info);
    case AlertType.confirmAttendance:
      final kind = a.kind;
      if (kind == 'prompt') return t(l.notifStillComingTitle, withJob(() => l.notifStillComingBody(job, when)), FmwIcons.clock);
      if (kind == 'remind') {
        return t(l.notifRemindTitle(place), i.job != null ? l.notifRemindBody(job) : l.notifOpenBody, FmwIcons.clock);
      }
      if (kind == 'nudge') return t(l.notifStillComingNudgeTitle, withJob(() => l.notifStillComingBody(job, when)), FmwIcons.clock);
      if (hasJob && i.start!.difference(a.createdAt) < const Duration(hours: 3)) {
        return t(l.notifReminderSoonTitle, l.notifReminderSoonBody(job, FmwFormat.time(FmwFormat.ist(i.start!))), FmwIcons.clock);
      }
      return t(
        hasJob ? l.notifReminderTitle(FmwFormat.time(FmwFormat.ist(i.start!))) : l.notifReminderSoonTitle,
        withJob(() => l.notifReminderAnswerBody(job, place)),
        FmwIcons.clock,
      );
    case AlertType.jobReminder:
      return t(
        hasJob ? l.notifReminderTitle(FmwFormat.time(FmwFormat.ist(i.start!))) : l.notifReminderSoonTitle,
        withJob(() => i.canConfirm ? l.notifReminderAnswerBody(job, place) : l.notifReminderBody(job, place)),
        FmwIcons.clock,
      );
    case AlertType.workerUnconfirmed:
      return t(
        l.notifNoReplyTitle,
        withJob(() => a.flag('has_backup') ? l.notifNoReplyBody(job, when) : l.notifNoReplyNoBackupBody(job, when)),
        FmwIcons.clock,
      );
    case AlertType.applicationWithdrawn:
      return t(l.notifWorkerCancelledTitle, withJob(() => l.notifWorkerCancelledBody(job, when)), FmwIcons.close);
    case AlertType.jobCancelled || AlertType.workerUnaccepted:
      final removed = a.type == AlertType.workerUnaccepted;
      final amount = a.num_('compensation_inr') ?? 0;
      final review = a.flag('under_review');
      final tail = review ? l.notifTailReview : (amount > 0 ? l.notifTailOwed(amount) : l.notifTailReliability);
      return t(
        removed ? l.notifRemovedTitle : l.notifCancelledTitle,
        hasJob ? '${removed ? l.notifRemovedHead(place, job) : l.notifCancelledHead(place, job)} $tail' : l.notifOpenBody,
        FmwIcons.warning,
      );
    case AlertType.sameDayRescue:
      final count = a.num_('count') ?? 0;
      final day = a.str('day');
      final word = day == null ? '' : rescueDayWord(l, now, day);
      return t(l.notifRescueTitle, count > 0 ? l.notifRescueBody(count, word) : l.rescueNone(word), FmwIcons.jobs);
    case AlertType.compensationOwed:
      final amount = a.num_('compensation_inr') ?? i.amount;
      if (amount == null) return t(l.notifUpdateTitle, l.notifOpenBody, FmwIcons.rupee);
      return t(l.notifCompOwedTitle(amount), hasJob ? l.notifCompOwedBody(place, job) : l.notifOpenBody, FmwIcons.rupee);
    case AlertType.compensationPaidPrompt:
      final amount = i.amount;
      return t(l.notifCompPaidTitle, i.job != null && amount != null ? l.notifCompPaidBody(job, amount) : l.notifOpenBody, FmwIcons.rupee);
    case AlertType.compensationReceived:
      if (a.space == AlertSpace.employer) return t(l.notifCompReceivedTitle, l.notifCompReceivedBody, FmwIcons.rupee);
      final amount = i.amount;
      return t(l.notifCompSettledTitle, i.job != null && amount != null ? l.notifCompSettledBody(amount, job) : l.notifOpenBody, FmwIcons.rupee);
    case AlertType.compensationReminder:
      return t(l.notifCompReminderTitle, l.notifCompReminderBody, FmwIcons.rupee);
    case AlertType.markAttendanceReminder:
      final late = (a.num_('n') ?? 1) >= 2;
      if (!hasJob) return t(late ? l.notifAttendance48Title : l.notifAttendance24Title, l.notifOpenBody, FmwIcons.users);
      return t(
        late ? l.notifAttendance48Title : l.notifAttendance24Title,
        late ? l.notifAttendance48Body(job) : l.notifAttendance24Body(job),
        FmwIcons.users,
      );
    case AlertType.jobAutoCompleted:
      return t(l.notifAutoClosedTitle, i.job != null ? l.notifAutoClosedBody(job) : l.notifOpenBody, FmwIcons.check);
    case AlertType.jobHeld:
      return t(l.notifJobHeldTitle, i.job != null ? l.notifJobHeldBody(job) : l.notifOpenBody, FmwIcons.hourglass);
    case AlertType.jobPublished:
      return t(l.notifJobUpTitle, i.job != null ? l.notifJobUpBody(job) : l.notifOpenBody, FmwIcons.check);
    case AlertType.accountNotice:
      if (a.str('event') == 'job_approved') {
        return t(l.notifJobUpTitle, i.job != null ? l.notifJobUpBody(job) : l.notifOpenBody, FmwIcons.check);
      }
      if (a.str('event') == 'employer_unavailable') {
        return t(l.notifPartyOffTitle, i.job != null ? l.notifPartyOffBody(job) : l.notifOpenBody, FmwIcons.info);
      }
      if (a.str('event') == 'employer_available') {
        return t(l.notifPartyOnTitle, i.job != null ? l.notifPartyOnBody(job) : l.notifOpenBody, FmwIcons.info);
      }
      return t(l.notifUpdateTitle, l.notifOpenBody, FmwIcons.info);
    case AlertType.jobRemoved:
      return t(l.notifJobRemovedTitle, i.job != null ? l.notifJobRemovedBody(job) : l.notifOpenBody, FmwIcons.warning);
    case AlertType.employerApproved:
      return a.kind == 'recheck'
          ? t(l.notifRecheckApprovedTitle, l.notifRecheckApprovedBody, FmwIcons.check)
          : t(l.notifApprovedTitle, l.notifApprovedBody, FmwIcons.check);
    case AlertType.employerRefused:
      return a.kind == 'recheck'
          ? t(l.notifRecheckRefusedTitle, l.notifRecheckRefusedBody, FmwIcons.warning)
          : t(l.notifRefusedTitle, l.notifRefusedBody, FmwIcons.warning);
    case AlertType.employerCallMissed:
      return t(l.notifCallMissedTitle, l.notifCallMissedBody, FmwIcons.phone);
    case AlertType.hiringPaused:
      return t(l.notifPausedTitle, l.notifPausedBody, FmwIcons.warning);
    case AlertType.employerWaiting:
      return a.kind == 'recheck'
          ? t(l.notifRecheckWaitingTitle, l.notifRecheckWaitingBody, FmwIcons.clock)
          : t(l.notifWaitingTitle, l.notifWaitingBody, FmwIcons.clock);
    case AlertType.hiringResumed:
      return t(l.notifResumedTitle, l.notifResumedBody, FmwIcons.check);
    case AlertType.paidPrompt:
      return t(
        i.place == null ? l.notifPaidAskTitleNoPlace : l.notifPaidAskTitle(_cut(i.place!, 17)),
        i.job != null ? l.notifPaidAskBody(job) : l.notifOpenBody,
        FmwIcons.rupee,
      );
    case AlertType.paidReminder:
      return a.kind == 'repeat'
          ? t(l.notifPaidRepeatTitle, i.job != null ? l.notifPaidRepeatBody(job) : l.notifOpenBody, FmwIcons.rupee)
          : t(l.notifPaidReminderTitle, i.job != null ? l.notifPaidAskBody(job) : l.notifOpenBody, FmwIcons.rupee);
    case AlertType.ratePrompt:
      final until = DateTime.tryParse(a.str('rate_until') ?? '');
      final title = a.space == AlertSpace.employer
          ? l.notifRateAskTitleEmployer
          : (i.place == null ? l.notifRateAskTitleNoPlace : l.notifRateAskTitle(place));
      return t(title, i.job != null && until != null ? l.notifRateAskBody(job, FmwFormat.date(FmwFormat.ist(until))) : l.notifOpenBody, FmwIcons.star);
    case AlertType.ratingRevealed:
      return t(l.notifRatingInTitle, l.notifRatingInBody, FmwIcons.star);
    case AlertType.disputeOpened:
      return t(l.notifDisputeOpenedTitle, i.job != null ? l.notifDisputeOpenedBody(job) : l.notifOpenBody, FmwIcons.info);
    case AlertType.disputeResolved:
      return a.kind == 'upheld'
          ? t(l.notifDisputeUpheldTitle, i.job != null ? l.notifDisputeUpheldBody(job) : l.notifOpenBody, FmwIcons.check)
          : t(l.notifDisputeRejectedTitle, i.job != null ? l.notifDisputeRejectedBody(job) : l.notifOpenBody, FmwIcons.info);
    case AlertType.reliabilityStep:
      return switch (a.kind) {
        'low' => t(l.notifReliabLowTitle, l.notifReliabLowBody, FmwIcons.warning),
        'limited' => t(l.notifReliabLimitedTitle, l.notifReliabLimitedBody, FmwIcons.warning),
        'good' => t(l.notifReliabGoodTitle, l.notifReliabGoodBody, FmwIcons.check),
        'back' => t(l.notifReliabBackTitle, l.notifReliabBackBody, FmwIcons.check),
        _ => t(l.notifUpdateTitle, l.notifOpenBody, FmwIcons.info),
      };
    case AlertType.applicationsPaused:
      final until = DateTime.tryParse(a.str('until') ?? '');
      return t(
        l.notifAppsPausedTitle,
        until == null ? l.notifOpenBody : l.notifAppsPausedBody(FmwFormat.date(FmwFormat.ist(until))),
        FmwIcons.warning,
      );
    case AlertType.savedSearchMatch ||
        AlertType.jobEdited ||
        AlertType.jobEditReconfirm ||
        AlertType.unknown:
      return t(l.notifUpdateTitle, l.notifOpenBody, FmwIcons.info);
  }
}
