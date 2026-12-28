import '../../../core/format.dart';
import '../../../data/identity/api_error.dart';
import '../../../l10n/app_localizations.dart';
import '../../auth/error_text.dart';
import 'post_logic.dart';

/// The one sentence for a field problem found on the phone.
String issueText(AppLocalizations l, PostIssue issue, PostRules rules, DateTime nowUtc) {
  switch (issue) {
    case PostIssue.categoryMissing:
      return l.postCategoryErr;
    case PostIssue.titleShort:
      return l.postTitleErrShort;
    case PostIssue.titleLong:
      return l.postTitleErrLong;
    case PostIssue.startSoon:
      return l.postStartErrSoon(earliestText(rules, nowUtc));
    case PostIssue.startFar:
    case PostIssue.dateGone:
      return l.postStartErrFar;
    case PostIssue.endEqual:
      return l.postEndErr;
    case PostIssue.payEmpty:
      return l.postPayErrEmpty;
    case PostIssue.payTooHigh:
      return l.postPayErrMax(rules.pay.hardMax);
    case PostIssue.placeMissing:
      return l.postPlaceErr;
    case PostIssue.kindMissing:
      return l.postKindErr;
    case PostIssue.landmarkLong:
      return l.postHintErrLong;
    case PostIssue.landmarkRequired:
      return l.postHintErrRequired;
    case PostIssue.descriptionLong:
      return l.postDescErrLong;
    case PostIssue.newSlots:
      return l.postErrNewSlots(rules.maxSlots);
    case PostIssue.newHours:
      return l.postErrNewHours(rules.maxHours ?? 24);
    case PostIssue.counts:
      return l.postErrCounts;
    case PostIssue.outsideArea:
      return l.postErrArea;
    case PostIssue.policy:
      return l.postErrMarked;
    case PostIssue.server:
      return l.postErrField;
  }
}

/// "4:00 PM", the first slot a start may use.
String earliestText(PostRules rules, DateTime nowUtc) => FmwFormat.time(Ist.wall(rules.earliestSlotInstant(nowUtc)));

/// "2 hours" or "30 minutes" for the lead time.
String leadText(AppLocalizations l, int minutes) => minutes >= 60 && minutes % 60 == 0 ? l.timeHours(minutes ~/ 60) : l.timeMinutes(minutes);

enum PostFailureKind {
  /// Shown as a banner on the preview; the job stays on screen.
  banner,

  /// Mark a field and go back to the form.
  field,

  /// Posting is blocked (owed compensation): full screen.
  owed,

  /// Approval or a hiring pause changed: keep the draft and show the status card.
  gate,

  /// No hiring profile.
  profile,

  /// Setup, consent or login needs attention: the session decides.
  session,
}

class PostFailure {
  const PostFailure(this.kind, this.message, {this.field, this.seePosts = false, this.openDetails = false});
  final PostFailureKind kind;
  final String message;
  final PostField? field;

  /// Offer "See my posts" next to the message.
  final bool seePosts;
  final bool openDetails;
}

/// Where each server error lands and what it says (UX 2.9.2).
PostFailure planPostFailure(
  AppLocalizations l,
  ApiError e, {
  required PostRules rules,
  required DateTime nowUtc,
  int? activeCount,
}) {
  final hint = e.hint ?? '';
  switch (e.code) {
    case ApiErrorCode.network:
      return PostFailure(PostFailureKind.banner, l.commonNoInternetKept);
    case ApiErrorCode.timeout:
      return PostFailure(PostFailureKind.banner, l.postErrSlow);
    case ApiErrorCode.startOutOfRange:
      if (hint.startsWith('horizon')) return PostFailure(PostFailureKind.field, l.postErrHorizon, field: PostField.date);
      final lead = int.tryParse(hint.split(':').last) ?? rules.minLeadMinutes;
      return PostFailure(
        PostFailureKind.field,
        l.postErrLead(leadText(l, lead), earliestText(rules, nowUtc)),
        field: PostField.start,
      );
    case ApiErrorCode.rateLimited:
      return PostFailure(PostFailureKind.banner, l.postErrRate);
    case ApiErrorCode.tooManyActiveJobs:
      return PostFailure(PostFailureKind.banner, l.postErrActive(activeCount ?? 3), seePosts: true);
    case ApiErrorCode.newEmployerLimit:
      if (hint.startsWith('hours')) {
        return PostFailure(PostFailureKind.field, l.postErrNewHours(rules.maxHours ?? 24), field: PostField.end);
      }
      final cap = int.tryParse(hint.split(':').last) ?? rules.maxSlots;
      return PostFailure(PostFailureKind.field, l.postErrNewSlots(cap), field: PostField.needed);
    case ApiErrorCode.invalidCounts:
      return PostFailure(PostFailureKind.field, l.postErrCounts, field: PostField.needed);
    case ApiErrorCode.outsidePilotArea:
      return PostFailure(PostFailureKind.field, l.postErrArea, field: PostField.place);
    case ApiErrorCode.invalidPlace:
    case ApiErrorCode.invalidLocation:
      return PostFailure(PostFailureKind.field, hint == 'profile' ? l.postErrArea : l.postErrField, field: PostField.place);
    case ApiErrorCode.invalidAddress:
      return PostFailure(
        PostFailureKind.field,
        hint == 'length' ? l.postHintErrLong : l.postHintErrRequired,
        field: PostField.landmark,
      );
    case ApiErrorCode.invalidText:
      return PostFailure(
        PostFailureKind.field,
        l.postErrMarked,
        field: hint == 'title' ? PostField.title : PostField.description,
        openDetails: hint != 'title',
      );
    case ApiErrorCode.invalidCategory:
      return PostFailure(PostFailureKind.field, l.postCategoryErr, field: PostField.category);
    case ApiErrorCode.invalidPay:
      return PostFailure(
        PostFailureKind.field,
        hint == 'amount' ? l.postPayErrMax(rules.pay.hardMax) : l.postErrField,
        field: PostField.pay,
      );
    case ApiErrorCode.invalidSchedule:
      return PostFailure(PostFailureKind.field, l.postEndErr, field: PostField.end);
    case ApiErrorCode.invalidSiteKind:
      return PostFailure(PostFailureKind.field, l.postKindErr, field: PostField.kind);
    case ApiErrorCode.hiringPaused:
    case ApiErrorCode.employerNotApproved:
      return PostFailure(PostFailureKind.gate, l.approvalPostReason);
    case ApiErrorCode.compensationOwed:
      return PostFailure(PostFailureKind.owed, l.owedTitle);
    case ApiErrorCode.employerProfileRequired:
      return PostFailure(PostFailureKind.profile, l.postErrProfile);
    case ApiErrorCode.onboardingRequired:
    case ApiErrorCode.consentOutdated:
    case ApiErrorCode.accountInactive:
    case ApiErrorCode.unauthorized:
      return PostFailure(PostFailureKind.session, errorMessage(l, e));
    default:
      // INVALID_PAYLOAD, UNKNOWN_FIELD, server errors: an app bug, never the user's fault.
      return PostFailure(PostFailureKind.banner, l.commonServerError);
  }
}
