import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../../data/employer/job_models.dart';
import '../../../data/identity/models.dart';

/// India time (UTC+5:30) helpers. Times on the form are India times (S2-08):
/// a wall clock is a UTC-flagged DateTime whose fields are the India clock.
abstract final class Ist {
  static const Duration offset = Duration(hours: 5, minutes: 30);

  /// The India wall clock of an instant (fields are India time, flagged UTC).
  static DateTime wall(DateTime instant) => instant.toUtc().add(offset);

  /// Midnight of the India day that contains [instant].
  static DateTime day(DateTime instant) {
    final w = wall(instant);
    return DateTime.utc(w.year, w.month, w.day);
  }

  /// The instant for [day] (an India date as DateTime.utc) plus [minutes] of India time.
  static DateTime instant(DateTime day, int minutes) => DateTime.utc(day.year, day.month, day.day).add(Duration(minutes: minutes)).subtract(offset);

  /// A clock time for display with FmwFormat.time.
  static DateTime clock(int minutes) => DateTime(2000, 1, 1, minutes ~/ 60, minutes % 60);
}

/// Server-side limits for this employer (get_me.employer and get_public_config).
@immutable
class PostRules {
  const PostRules({
    this.minLeadMinutes = 120,
    this.horizonDays = 60,
    this.maxSlots = 5,
    this.maxHours = 24,
    this.isNewEmployer = true,
    this.pay = const PayRules(),
  });

  final int minLeadMinutes;
  final int horizonDays;
  final int maxSlots;
  final int? maxHours;
  final bool isNewEmployer;
  final PayRules pay;

  factory PostRules.from(EmployerSummary? e, PublicConfig? config) => PostRules(
    minLeadMinutes: e?.minLeadMinutes ?? 120,
    horizonDays: e?.maxHorizonDays ?? 60,
    maxSlots: e?.maxSlots ?? 5,
    maxHours: e == null ? 24 : e.maxHours,
    isNewEmployer: e?.isNewEmployer ?? true,
    pay: config?.pay ?? const PayRules(),
  );

  /// A job never runs more than 24 hours in the app (UX 2.9.1).
  int get maxMinutes => (maxHours ?? 24) * 60;

  /// The first instant a job may start.
  DateTime earliest(DateTime nowUtc) => nowUtc.toUtc().add(Duration(minutes: minLeadMinutes));

  /// The first 30 minute slot (as minutes of day) on [day] that is allowed, or null if none is left.
  int? firstAllowedSlot(DateTime nowUtc, DateTime day) {
    final min = earliest(nowUtc);
    for (var m = 0; m < 24 * 60; m += 30) {
      if (!Ist.instant(day, m).isBefore(min)) return m;
    }
    return null;
  }

  bool slotAllowed(DateTime nowUtc, DateTime day, int minutes) => !Ist.instant(day, minutes).isBefore(earliest(nowUtc));

  /// Smallest start of a following start slot as an instant, used for "The earliest is {time}".
  DateTime earliestSlotInstant(DateTime nowUtc) {
    final min = earliest(nowUtc);
    final w = Ist.wall(min);
    final total = w.hour * 60 + w.minute;
    final day = DateTime.utc(w.year, w.month, w.day);
    // An exact boundary stays; anything inside a slot goes to the next one.
    final secs = w.second + w.millisecond / 1000;
    final up = (total % 30 == 0 && secs == 0) ? total : ((total ~/ 30) + 1) * 30;
    return Ist.instant(day, up);
  }
}

enum DateMode { today, tomorrow, custom }

enum PlaceChoice { saved, other }

enum PlaceKind { business, home }

enum ReqChip {
  experience,
  transport,
  neat,
  lift,
  tools,
  food,
  late;

  /// The text sent to the server (joined into `requirements`). English only for now (D5).
  String get englishLabel => switch (this) {
    ReqChip.experience => 'Experience needed',
    ReqChip.transport => 'Own transport',
    ReqChip.neat => 'Neat clothes',
    ReqChip.lift => 'Can lift heavy things',
    ReqChip.tools => 'Own tools',
    ReqChip.food => 'Food provided',
    ReqChip.late => 'Can work late',
  };
}

/// Fields that can carry an error (and receive focus).
enum PostField { category, title, date, start, end, pay, needed, backups, place, kind, landmark, description }

/// What is wrong with a field. The screen turns each into one sentence.
enum PostIssue {
  categoryMissing,
  titleShort,
  titleLong,
  startSoon,
  startFar,
  dateGone,
  endEqual,
  payEmpty,
  payTooHigh,
  placeMissing,
  kindMissing,
  landmarkLong,
  landmarkRequired,
  descriptionLong,
  newSlots,
  newHours,
  counts,
  outsideArea,
  policy,
  server,
}

enum PayWarning { none, lowDay, lowHour, lowFixed, high }

/// Starter values per category (UX 2.9.1 table). The founder reviews them.
class CategoryDefaults {
  const CategoryDefaults({required this.startMin, required this.endMin, required this.payType, required this.payChips, required this.reqFirst});

  final int startMin;
  final int endMin;
  final PayType payType;
  final List<int> payChips;
  final List<ReqChip> reqFirst;
}

const Map<String, CategoryDefaults> categoryDefaults = {
  'catering_waiter': CategoryDefaults(startMin: 16 * 60, endMin: 22 * 60, payType: PayType.perDay, payChips: [700, 800, 1000], reqFirst: [ReqChip.neat, ReqChip.experience]),
  'kitchen_helper': CategoryDefaults(startMin: 8 * 60, endMin: 16 * 60, payType: PayType.perDay, payChips: [600, 700, 800], reqFirst: [ReqChip.experience, ReqChip.late]),
  'workshop_assistant': CategoryDefaults(startMin: 9 * 60, endMin: 18 * 60, payType: PayType.perDay, payChips: [600, 700, 800], reqFirst: [ReqChip.tools, ReqChip.experience]),
  'automotive_helper': CategoryDefaults(startMin: 9 * 60, endMin: 18 * 60, payType: PayType.perDay, payChips: [600, 700, 800], reqFirst: [ReqChip.tools, ReqChip.experience]),
  'shop_assistant': CategoryDefaults(startMin: 9 * 60, endMin: 19 * 60, payType: PayType.perDay, payChips: [500, 600, 700], reqFirst: [ReqChip.neat]),
  'delivery': CategoryDefaults(startMin: 10 * 60, endMin: 18 * 60, payType: PayType.perDay, payChips: [500, 600, 700], reqFirst: [ReqChip.transport]),
  'event_staff': CategoryDefaults(startMin: 15 * 60, endMin: 22 * 60, payType: PayType.perDay, payChips: [600, 800, 1000], reqFirst: [ReqChip.neat, ReqChip.late]),
  'loading_unloading': CategoryDefaults(startMin: 8 * 60, endMin: 14 * 60, payType: PayType.perDay, payChips: [700, 800, 1000], reqFirst: [ReqChip.lift]),
  'farm_field': CategoryDefaults(startMin: 7 * 60, endMin: 13 * 60, payType: PayType.perDay, payChips: [600, 700, 800], reqFirst: [ReqChip.experience]),
  'cleaning': CategoryDefaults(startMin: 9 * 60, endMin: 13 * 60, payType: PayType.perDay, payChips: [400, 500, 600], reqFirst: []),
  'other': CategoryDefaults(startMin: 9 * 60, endMin: 17 * 60, payType: PayType.perDay, payChips: [], reqFirst: []),
};

CategoryDefaults defaultsFor(String? slug) => categoryDefaults[slug] ?? categoryDefaults['other']!;

/// A random version 4 id for `client_request_id` (no package needed).
String newRequestId([Random? random]) {
  final r = random ?? Random.secure();
  final b = List<int>.generate(16, (_) => r.nextInt(256));
  b[6] = (b[6] & 0x0f) | 0x40;
  b[8] = (b[8] & 0x3f) | 0x80;
  String h(int i) => b[i].toRadixString(16).padLeft(2, '0');
  return '${h(0)}${h(1)}${h(2)}${h(3)}-${h(4)}${h(5)}-${h(6)}${h(7)}-${h(8)}${h(9)}-${h(10)}${h(11)}${h(12)}${h(13)}${h(14)}${h(15)}';
}

/// Everything typed on the post form. One mutable object, copied on each
/// change by the notifier, which also keeps it on the phone for 7 days (see
/// `draft_codec.dart`); cleared on log out.
class PostDraft {
  PostDraft({String? requestId}) : requestId = requestId ?? newRequestId();

  String requestId;

  /// Bumped when the draft is reset or restored so the form rebuilds its text controllers.
  int epoch = 0;

  /// Came back from the phone ("Your draft is back.").
  bool restored = false;

  String? categorySlug;
  bool filledNoteShown = false;

  String title = '';
  bool titleTouched = false;

  DateMode dateMode = DateMode.tomorrow;
  DateTime? customDay;
  int startMin = 9 * 60;
  int endMin = 17 * 60;
  bool startTouched = false;
  bool endTouched = false;

  String amount = '';
  PayType payType = PayType.perDay;
  bool payTypeTouched = false;

  int needed = 1;
  int backups = 0;
  bool backupsTouched = false;
  int? backupNote;

  PlaceChoice place = PlaceChoice.saved;
  GeoPoint? otherPin;
  PlaceKind? otherKind;
  String landmark = '';

  String description = '';
  bool descriptionTouched = false;
  Set<ReqChip> reqs = {};

  /// The user tapped "Preview and post" at least once: every error shows.
  bool submitted = false;
  Set<PostField> touched = {};

  /// Errors the server gave back, by field, with the sentence to show.
  Map<PostField, String> serverErrors = {};
  String? banner;
  bool openDetails = false;

  PostDraft clone() {
    final c = PostDraft(requestId: requestId)
      ..epoch = epoch
      ..restored = restored
      ..categorySlug = categorySlug
      ..filledNoteShown = filledNoteShown
      ..title = title
      ..titleTouched = titleTouched
      ..dateMode = dateMode
      ..customDay = customDay
      ..startMin = startMin
      ..endMin = endMin
      ..startTouched = startTouched
      ..endTouched = endTouched
      ..amount = amount
      ..payType = payType
      ..payTypeTouched = payTypeTouched
      ..needed = needed
      ..backups = backups
      ..backupsTouched = backupsTouched
      ..backupNote = backupNote
      ..place = place
      ..otherPin = otherPin
      ..otherKind = otherKind
      ..landmark = landmark
      ..description = description
      ..descriptionTouched = descriptionTouched
      ..reqs = {...reqs}
      ..submitted = submitted
      ..touched = {...touched}
      ..serverErrors = {...serverErrors}
      ..banner = banner
      ..openDetails = openDetails;
    return c;
  }

  /// True once the user changed anything (so "Your draft is back." makes sense).
  bool get isDirty =>
      categorySlug != null || titleTouched || amount.isNotEmpty || needed != 1 || backupsTouched || landmark.isNotEmpty || descriptionTouched || reqs.isNotEmpty;

  int get total => needed + backups;

  // ---------------------------------------------------------------- steppers

  /// Backups start at 1 only when Needed is 3 or more and the total fits the cap.
  static int defaultBackups(int needed, int cap) => (needed >= 3 && needed + 1 <= cap) ? 1 : 0;

  bool canIncreaseNeeded(int cap) => needed < min(cap, 100) && (needed + 1 + backups <= cap || !backupsTouched);

  bool canIncreaseBackups(int cap) => total < cap && backups < 20;

  void setNeeded(int value, int cap) {
    final v = value.clamp(1, min(cap, 100)).toInt();
    final before = backups;
    needed = v;
    backupNote = null;
    if (!backupsTouched) {
      final def = defaultBackups(v, cap);
      backups = def;
      // A drop caused by the cap (not by going below 3 workers) is explained.
      if (v >= 3 && before > def) backupNote = def;
    } else if (needed + backups > cap) {
      backups = max(0, cap - needed);
    }
  }

  void setBackups(int value, int cap) {
    backupsTouched = true;
    backupNote = null;
    backups = value.clamp(0, min(20, max(0, cap - needed))).toInt();
  }

  // ---------------------------------------------------------------- category

  /// Choosing a category fills only fields the user has not touched.
  void applyCategory(String slug, {required String defaultDescription}) {
    categorySlug = slug;
    final d = defaultsFor(slug);
    if (!startTouched) startMin = d.startMin;
    if (!endTouched) endMin = d.endMin;
    if (!payTypeTouched) payType = d.payType;
    if (!descriptionTouched) description = defaultDescription;
  }

  // ---------------------------------------------------------------- time

  DateTime dayFor(DateTime nowUtc) {
    final today = Ist.day(nowUtc);
    return switch (dateMode) {
      DateMode.today => today,
      DateMode.tomorrow => today.add(const Duration(days: 1)),
      DateMode.custom => customDay ?? today.add(const Duration(days: 1)),
    };
  }

  /// Minutes between start and end; the end before or at the start means the next day.
  int? get durationMinutes {
    final diff = endMin - startMin;
    if (diff == 0) return null;
    return diff > 0 ? diff : diff + 24 * 60;
  }

  bool get endsNextDay => endMin <= startMin;

  DateTime startInstant(DateTime nowUtc) => Ist.instant(dayFor(nowUtc), startMin);

  DateTime? endInstant(DateTime nowUtc) {
    final d = durationMinutes;
    if (d == null) return null;
    return startInstant(nowUtc).add(Duration(minutes: d));
  }

  int? get amountValue => int.tryParse(amount.trim());

  /// Hours of the job, for the per-hour equivalent of a whole-job amount.
  double? get durationHours => durationMinutes == null ? null : durationMinutes! / 60.0;

  PayWarning payWarning(PayRules r) {
    final a = amountValue;
    if (a == null || a <= 0 || a > r.hardMax) return PayWarning.none;
    switch (payType) {
      case PayType.perDay:
        if (a < r.perDayLow) return PayWarning.lowDay;
        if (a > r.perDayHigh) return PayWarning.high;
      case PayType.perHour:
        if (a < r.perHourLow) return PayWarning.lowHour;
        if (a > r.perHourHigh) return PayWarning.high;
      case PayType.fixed:
        final h = durationHours;
        if (h == null || h <= 0) return PayWarning.none;
        final perHour = a / h;
        if (perHour < r.perHourLow) return PayWarning.lowFixed;
        if (perHour > r.perHourHigh) return PayWarning.high;
    }
    return PayWarning.none;
  }

  // ---------------------------------------------------------------- place

  bool isPrivatePlace({required bool household}) {
    if (household) return true;
    if (place == PlaceChoice.saved) return false;
    return otherKind == PlaceKind.home;
  }

  /// The landmark is sent only with "Another place": a saved place uses the
  /// address saved in the hiring details, and the server refuses both together.
  bool get landmarkApplies => place == PlaceChoice.other;

  // ---------------------------------------------------------------- checks

  /// Every problem on the form (client side). Empty means the preview may open.
  Map<PostField, PostIssue> validate(PostRules rules, DateTime nowUtc, {required bool household}) {
    final out = <PostField, PostIssue>{};
    if (categorySlug == null) out[PostField.category] = PostIssue.categoryMissing;
    final t = title.trim();
    if (t.runes.length < 3) {
      out[PostField.title] = PostIssue.titleShort;
    } else if (t.runes.length > 80) {
      out[PostField.title] = PostIssue.titleLong;
    }
    final day = dayFor(nowUtc);
    final start = Ist.instant(day, startMin);
    if (start.isBefore(rules.earliest(nowUtc))) {
      out[PostField.start] = PostIssue.startSoon;
    } else if (start.isAfter(nowUtc.toUtc().add(Duration(days: rules.horizonDays)))) {
      out[PostField.date] = PostIssue.startFar;
    }
    if (durationMinutes == null) out[PostField.end] = PostIssue.endEqual;
    final a = amountValue;
    if (amount.trim().isEmpty || a == null || a <= 0) {
      out[PostField.pay] = PostIssue.payEmpty;
    } else if (a > rules.pay.hardMax) {
      out[PostField.pay] = PostIssue.payTooHigh;
    }
    final privatePlace = isPrivatePlace(household: household);
    if (place == PlaceChoice.other) {
      if (otherPin == null) out[PostField.place] = PostIssue.placeMissing;
      if (otherKind == null && !household) out[PostField.kind] = PostIssue.kindMissing;
      final l = landmark.trim();
      if (l.runes.length > 200) {
        out[PostField.landmark] = PostIssue.landmarkLong;
      } else if (privatePlace && l.isEmpty) {
        out[PostField.landmark] = PostIssue.landmarkRequired;
      }
    }
    if (description.trim().runes.length > 2000) out[PostField.description] = PostIssue.descriptionLong;
    if (total > rules.maxSlots) out[PostField.needed] = PostIssue.newSlots;
    final dur = durationMinutes;
    if (dur != null && dur > rules.maxMinutes) out[PostField.end] = PostIssue.newHours;
    return out;
  }

  /// The requirement chips as one text (stored in `requirements`).
  String get requirementsText => ReqChip.values.where(reqs.contains).map((c) => c.englishLabel).join(', ');

  /// Builds the call. Only valid when [validate] returned nothing.
  PostRequest toRequest(DateTime nowUtc, {required bool household, required int? savedAreaId, required int? otherAreaId}) {
    final private = isPrivatePlace(household: household);
    final saved = place == PlaceChoice.saved;
    return PostRequest(
      title: title.trim(),
      description: description.trim(),
      requirements: requirementsText,
      categorySlug: categorySlug!,
      payType: payType,
      amountInr: amountValue!,
      startAt: startInstant(nowUtc),
      endAt: endInstant(nowUtc)!,
      neededCount: needed,
      backupCount: backups,
      siteKind: private ? 'private_or_home' : 'business_premises',
      useProfilePlace: saved,
      point: saved ? null : otherPin,
      areaId: saved ? null : otherAreaId,
      addressHint: saved ? null : landmark.trim(),
    );
  }
}

extension PostDraftExposure on PostDraft {
  /// Workers see an exact place only for a business place of an employer who is
  /// verified or has had a first job cleared (D12, D22 C10).
  bool publishesExact(EmployerSummary e) {
    if (isPrivatePlace(household: e.isHousehold)) return false;
    if (place == PlaceChoice.saved) return e.locationExposure == 'exact';
    return e.verificationLevel == 'verified' || e.locationExposure == 'exact';
  }
}
