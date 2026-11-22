import 'package:flutter/foundation.dart';

/// Plain data models for the mock-data shell. No networking, no JSON yet.
/// These mirror the shape of the real feed rows that slice 2 will provide.
enum JobCategory { catering, kitchen, workshop, automotive, shop, delivery, event, loading, farm, cleaning, other }

enum PayPeriod { day, hour, fixed }

@immutable
class Job {
  const Job({
    required this.id,
    required this.category,
    required this.title,
    required this.pay,
    required this.period,
    required this.start,
    required this.end,
    required this.area,
    this.distanceKm,
    this.bandLow,
    this.bandHigh,
    this.rating,
    this.ratingCount = 0,
    required this.spotsLeft,
    this.startingSoon = false,
  });

  final String id;
  final JobCategory category;
  final String title;
  final int pay;
  final PayPeriod period;
  final DateTime start;
  final DateTime end;
  final String area;

  /// Exact distance (business premises). Null when the job is approximate.
  final double? distanceKm;

  /// Approximate band, e.g. 4 to 6 km, for home-based jobs (D12).
  final int? bandLow;
  final int? bandHigh;

  final double? rating;
  final int ratingCount;
  final int spotsLeft;
  final bool startingSoon;

  bool get isApproximate => distanceKm == null;
}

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

enum MyJobState { confirmed, pending, standby, done, closed }

@immutable
class MyJob {
  const MyJob({required this.job, required this.state, this.standbyNumber = 1});
  final Job job;
  final MyJobState state;
  final int standbyNumber;
}

@immutable
class EmployerPost {
  const EmployerPost({
    required this.title,
    required this.category,
    required this.start,
    required this.end,
    required this.needed,
    required this.confirmed,
    required this.pending,
  });

  final String title;
  final JobCategory category;
  final DateTime start;
  final DateTime end;
  final int needed;
  final int confirmed;
  final int pending;
}

@immutable
class AlertItem {
  const AlertItem({required this.title, required this.context, required this.when, this.unread = false});

  final String title;
  final String context;
  final DateTime when;
  final bool unread;
}
