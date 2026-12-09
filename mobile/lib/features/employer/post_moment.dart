import '../../data/employer/job_models.dart';
import '../../data/work/work_models.dart';

/// What moment an own post is in (UX 2.20.2). The server states the rules: the
/// "ready to mark" flag and the closed-by-itself flag come from
/// `list_applicants`; only "started" reads the phone clock, and only to choose
/// a line (every action is judged by the server again).
enum PostMoment {
  held,
  openNobody,
  openConfirmed,
  started,
  needsAttendance,
  completed,
  autoClosed,
  cancelled,
  expired,
  removed,
}

PostMoment postMoment(MyPost p, ApplicantJob? header, DateTime nowUtc) {
  switch (p.status) {
    case PostStatus.underReview:
      return PostMoment.held;
    case PostStatus.removed:
      return PostMoment.removed;
    case PostStatus.expired:
      return PostMoment.expired;
    case PostStatus.cancelled:
      return PostMoment.cancelled;
    case PostStatus.ended:
      return p.autoClosed ? PostMoment.autoClosed : PostMoment.completed;
    case PostStatus.live:
    case PostStatus.filled:
      if (header?.canComplete ?? false) return PostMoment.needsAttendance;
      if (p.confirmedCount > 0 && !p.startAt.isAfter(nowUtc)) return PostMoment.started;
      return p.confirmedCount > 0 ? PostMoment.openConfirmed : PostMoment.openNobody;
  }
}
