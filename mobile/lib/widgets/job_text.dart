import '../core/format.dart';
import '../data/employer/job_models.dart' show PayType;
import '../data/feed/feed_models.dart';
import '../l10n/app_localizations.dart';

/// Words for the pay type, written and spoken (design system 5.19).
extension PayTypeL10n on PayType {
  String word(AppLocalizations l) => switch (this) {
    PayType.perDay => l.payPerDay,
    PayType.perHour => l.payPerHour,
    PayType.fixed => l.payFixed,
  };

  String spoken(AppLocalizations l) => switch (this) {
    PayType.perDay => l.payPerDaySpoken,
    PayType.perHour => l.payPerHourSpoken,
    PayType.fixed => l.payFixedSpoken,
  };
}

/// The last band the app names ("over 24 km", UX 2.18.2).
const int lastNamedBandKm = 24;

/// Text rules for how far a job is, shared by the card and the detail so they
/// can never disagree. The exact distance is only ever shown for an exact job
/// (100 m steps); every other job shows its 2 km band.
extension FeedJobText on FeedJob {
  /// "1.2 km", "under 2 km", "about 4 to 6 km" or "over 24 km". Null when the
  /// server gave no distance (no saved area at the time).
  String? distanceText(AppLocalizations l) {
    if (!isApproximate && distanceM != null) {
      return distanceM! < 100 ? l.jobDistanceVeryNear : l.jobDistanceKm((distanceM! / 1000).toStringAsFixed(1));
    }
    final lo = bandLoKm, hi = bandHiKm;
    if (lo == null || hi == null) return null;
    if (lo <= 0) return l.jobDistanceBandUnder(hi);
    if (lo >= lastNamedBandKm) return l.jobDistanceBandOver(lastNamedBandKm);
    return l.jobDistanceBand(lo, hi);
  }

  String? distanceSpoken(AppLocalizations l) {
    if (!isApproximate && distanceM != null) {
      return distanceM! < 100
          ? l.jobDistanceVeryNearSpoken
          : l.jobDistanceKmSpoken((distanceM! / 1000).toStringAsFixed(1));
    }
    final lo = bandLoKm, hi = bandHiKm;
    if (lo == null || hi == null) return null;
    if (lo <= 0) return l.jobDistanceBandUnderSpoken(hi);
    if (lo >= lastNamedBandKm) return l.jobDistanceBandOverSpoken(lastNamedBandKm);
    return l.jobDistanceBandSpoken(lo, hi);
  }

  /// "1.2 km, Thirunakkara" or just one of the two when the other is missing.
  String? placeLine(AppLocalizations l) {
    final d = distanceText(l);
    if (d == null) return areaName;
    return areaName == null ? d : l.feedPlaceLine(d, areaName!);
  }

  String? placeSpoken(AppLocalizations l) {
    final d = distanceSpoken(l);
    if (d == null) return areaName;
    return areaName == null ? d : l.feedPlaceLine(d, areaName!);
  }

  String labelOrFallback(AppLocalizations l) => employerLabel.isEmpty ? l.feedEmployerFallback : employerLabel;

  /// Start within the next 3 hours, by the phone clock (label only, S3-96).
  bool startingSoon(DateTime now) {
    final d = startAt.difference(now);
    return !d.isNegative && d <= const Duration(hours: 3);
  }

  /// Whole hours of the job, rounded up, at least 1.
  int get durationHours {
    final m = endAt.difference(startAt).inMinutes;
    return m <= 0 ? 1 : (m / 60).ceil();
  }

  /// The day header a card sits under: "Today", "Tomorrow" or "Sat 28 Nov".
  String dayLabel(DateTime now, AppLocalizations l) => FmwFormat.day(FmwFormat.ist(startAt), FmwFormat.ist(now), l);
}
