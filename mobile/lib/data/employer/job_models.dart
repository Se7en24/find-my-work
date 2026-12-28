import 'package:flutter/foundation.dart';

import '../identity/models.dart';

/// How the pay amount is counted (the server's `pay_type`).
enum PayType {
  perDay('per_day'),
  perHour('per_hour'),
  fixed('fixed');

  const PayType(this.wire);
  final String wire;

  static PayType parse(String? s) => values.firstWhere((t) => t.wire == s, orElse: () => PayType.perDay);
}

/// One job category as the `categories` table holds it. [labelEn] is the name
/// shown in the app; the ARB names are only a fallback while it is missing.
@immutable
class PostCategory {
  const PostCategory({required this.slug, required this.labelEn, this.sortOrder = 0});
  final String slug;
  final String labelEn;
  final int sortOrder;
}

/// The one reason code `cancel_job` takes (UX 2.9.7 cancel sheet).
enum CancelReason {
  noLongerNeeded('no_longer_needed'),
  weather('weather'),
  venueUnavailable('venue_unavailable'),
  foundElsewhere('found_worker_elsewhere'),
  emergency('emergency'),
  other('other');

  const CancelReason(this.wire);
  final String wire;
}

/// Everything `post_job` needs, already checked on the phone.
@immutable
class PostRequest {
  const PostRequest({
    required this.title,
    required this.description,
    required this.requirements,
    required this.categorySlug,
    required this.payType,
    required this.amountInr,
    required this.startAt,
    required this.endAt,
    required this.neededCount,
    required this.backupCount,
    required this.siteKind,
    required this.useProfilePlace,
    this.point,
    this.areaId,
    this.addressHint,
  });

  final String title;
  final String description;
  final String requirements;
  final String categorySlug;
  final PayType payType;
  final int amountInr;

  /// Instants (UTC). They are sent with the +05:30 offset (S2-08).
  final DateTime startAt;
  final DateTime endAt;
  final int neededCount;
  final int backupCount;

  /// `business_premises` or `private_or_home`.
  final String siteKind;

  /// True: the server copies the saved place. Then [point], [areaId] and
  /// [addressHint] must be null (the server refuses both together).
  final bool useProfilePlace;
  final GeoPoint? point;
  final int? areaId;
  final String? addressHint;

  Map<String, dynamic> toJson() => {
    'title': title,
    'description': description,
    if (requirements.isNotEmpty) 'requirements': requirements,
    'category_slug': categorySlug,
    'pay_type': payType.wire,
    'pay_min_inr': amountInr,
    'pay_max_inr': amountInr,
    'start_at': istIso(startAt),
    'end_at': istIso(endAt),
    'needed_count': neededCount,
    'backup_count': backupCount,
    'site_kind': siteKind,
    if (useProfilePlace) 'use_profile_place': true,
    if (!useProfilePlace && point != null) ...{'lat': point!.lat, 'lng': point!.lng},
    if (!useProfilePlace && areaId != null) 'area_id': areaId,
    if (!useProfilePlace && addressHint != null && addressHint!.isNotEmpty) 'address_hint': addressHint,
  };
}

/// "2026-11-25T16:00:00+05:30" for an instant (India time, S2-08).
String istIso(DateTime instant) {
  final w = instant.toUtc().add(const Duration(hours: 5, minutes: 30));
  String two(int n) => n.toString().padLeft(2, '0');
  return '${w.year.toString().padLeft(4, '0')}-${two(w.month)}-${two(w.day)}T${two(w.hour)}:${two(w.minute)}:${two(w.second)}+05:30';
}

/// Moderation answer of `post_job` for an accepted post.
enum Moderation { clear, held }

/// What `post_job` answered. Exactly one of the three shapes:
/// [posted], [blocked] (HTTP 200 `POLICY`) or [textRejected] (the landmark).
@immutable
class PostResult {
  const PostResult.posted({
    required this.jobId,
    required this.moderation,
    this.backupCount = 0,
    this.locationExposure = 'approx',
    this.warnings = const [],
    this.replayed = false,
  }) : kind = PostResultKind.posted;

  const PostResult.blocked() : this._other(PostResultKind.blocked);
  const PostResult.textRejected() : this._other(PostResultKind.textRejected);

  const PostResult._other(this.kind)
    : jobId = null,
      moderation = null,
      backupCount = 0,
      locationExposure = 'approx',
      warnings = const [],
      replayed = false;

  final PostResultKind kind;
  final String? jobId;
  final Moderation? moderation;
  final int backupCount;
  final String locationExposure;
  final List<String> warnings;
  final bool replayed;

  bool get isPosted => kind == PostResultKind.posted;
}

enum PostResultKind { posted, blocked, textRejected }

/// What state a post is in, as the employer reads it (UX 2.9.7).
enum PostStatus { live, underReview, removed, cancelled, expired, filled, ended }

/// One of my own posts (a safe select of columns the grants allow: no place,
/// no address, no screening detail).
@immutable
class MyPost {
  const MyPost({
    required this.id,
    required this.categorySlug,
    required this.title,
    required this.description,
    required this.requirements,
    required this.payType,
    required this.amountInr,
    required this.startAt,
    required this.endAt,
    required this.neededCount,
    required this.backupCount,
    required this.confirmedCount,
    required this.backupFilled,
    required this.status,
    required this.siteKind,
    required this.locationExposure,
    required this.createdAt,
    this.held = false,
    this.completedAt,
    this.autoClosed = false,
  });

  final String id;
  final String categorySlug;
  final String title;
  final String description;
  final String requirements;
  final PayType payType;
  final int amountInr;
  final DateTime startAt;
  final DateTime endAt;
  final int neededCount;
  final int backupCount;
  final int confirmedCount;
  final int backupFilled;
  final PostStatus status;
  final String siteKind;
  final String locationExposure;
  final DateTime createdAt;

  /// The founder has not cleared this post (moderation held).
  final bool held;

  /// When attendance was marked or the job closed by itself (status completed).
  final DateTime? completedAt;

  /// The job closed by itself 72 hours after its end: nobody was marked.
  final bool autoClosed;

  /// A copy with another status (tests and optimistic updates).
  MyPost copyWithStatus(PostStatus s) => MyPost(
    id: id,
    categorySlug: categorySlug,
    title: title,
    description: description,
    requirements: requirements,
    payType: payType,
    amountInr: amountInr,
    startAt: startAt,
    endAt: endAt,
    neededCount: neededCount,
    backupCount: backupCount,
    confirmedCount: confirmedCount,
    backupFilled: backupFilled,
    status: s,
    siteKind: siteKind,
    locationExposure: locationExposure,
    createdAt: createdAt,
    held: held,
    completedAt: completedAt,
    autoClosed: autoClosed,
  );

  bool get isPrivatePlace => siteKind == 'private_or_home';

  /// Active tab: live and under review. Filled has its own tab. Everything else is Past.
  bool get isActive => status == PostStatus.live || status == PostStatus.underReview;

  /// "Cancel job" is offered before the start (the server states the cost and has the last word).
  bool canCancel(DateTime nowUtc) =>
      (status == PostStatus.live || status == PostStatus.underReview || status == PostStatus.filled) &&
      startAt.isAfter(nowUtc);

  bool get hasConfirmed => confirmedCount > 0 || backupFilled > 0;

  static const String selectColumns =
      'id,category_slug,title,description,requirements,pay_type,pay_min_inr,start_at,end_at,needed_count,backup_count,'
      'confirmed_count,backup_filled,status,moderation_status,cancel_reason_code,site_kind,location_exposure,created_at,'
      'completed_at,auto_closed';

  /// Returns null for a row the app cannot show (a draft, or malformed).
  static MyPost? fromRow(Map<String, dynamic> r) {
    try {
      final status = r['status'] as String?;
      final moderation = r['moderation_status'] as String?;
      final cancel = r['cancel_reason_code'] as String?;
      final PostStatus? s;
      if (moderation == 'removed') {
        s = PostStatus.removed;
      } else {
        s = switch (status) {
          'open' => moderation == 'held' ? PostStatus.underReview : PostStatus.live,
          'filled' => PostStatus.filled,
          'completed' => PostStatus.ended,
          'cancelled' => cancel == 'expired' ? PostStatus.expired : PostStatus.cancelled,
          _ => null,
        };
      }
      if (s == null) return null;
      return MyPost(
        id: r['id'] as String,
        categorySlug: r['category_slug'] as String? ?? 'other',
        title: r['title'] as String? ?? '',
        description: r['description'] as String? ?? '',
        requirements: r['requirements'] as String? ?? '',
        payType: PayType.parse(r['pay_type'] as String?),
        amountInr: (r['pay_min_inr'] as num?)?.toInt() ?? 0,
        startAt: DateTime.parse(r['start_at'] as String).toUtc(),
        endAt: DateTime.parse(r['end_at'] as String).toUtc(),
        neededCount: (r['needed_count'] as num?)?.toInt() ?? 1,
        backupCount: (r['backup_count'] as num?)?.toInt() ?? 0,
        confirmedCount: (r['confirmed_count'] as num?)?.toInt() ?? 0,
        backupFilled: (r['backup_filled'] as num?)?.toInt() ?? 0,
        status: s,
        siteKind: r['site_kind'] as String? ?? 'business_premises',
        locationExposure: r['location_exposure'] as String? ?? 'approx',
        createdAt: DateTime.parse(r['created_at'] as String).toUtc(),
        held: moderation == 'held',
        completedAt: r['completed_at'] is String ? DateTime.tryParse(r['completed_at'] as String)?.toUtc() : null,
        autoClosed: r['auto_closed'] == true,
      );
    } catch (_) {
      return null;
    }
  }
}
