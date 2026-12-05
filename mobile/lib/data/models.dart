import 'package:flutter/foundation.dart';

/// Plain data models for the screens that still run on placeholder data
/// (applicants and alerts; slices 4 and 5). Jobs are real since slice 3:
/// see data/feed/feed_models.dart.
enum JobCategory { catering, kitchen, workshop, automotive, shop, delivery, event, loading, farm, cleaning, other }

@immutable
class Applicant {
  const Applicant({
    required this.name,
    required this.area,
    this.rating,
    this.ratingCount = 0,
    required this.note,
    this.isNew = false,
    this.lowReliability = false,
  });

  final String name;
  final String area;
  final double? rating;
  final int ratingCount;
  final String note;
  final bool isNew;
  final bool lowReliability;
}

@immutable
class AlertItem {
  const AlertItem({required this.title, required this.context, required this.when, this.unread = false});

  final String title;
  final String context;
  final DateTime when;
  final bool unread;
}
