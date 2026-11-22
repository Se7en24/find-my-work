import 'models.dart';

/// Mock content for the UI shell. This is data (what a server would send),
/// not UI chrome, so it lives outside lib/features and lib/widgets and is
/// exempt from the "no hard-coded strings" test. Replaced by Supabase rows in
/// slice 2. Kottayam neighbourhood names are real; businesses are invented.
abstract final class MockData {
  static DateTime _at(DateTime now, int dayOffset, int hour, [int minute = 0]) =>
      DateTime(now.year, now.month, now.day + dayOffset, hour, minute);

  static List<Job> jobs(DateTime now) => [
    Job(
      id: 'j1',
      category: JobCategory.workshop,
      title: 'Workshop helper',
      pay: 800,
      period: PayPeriod.day,
      start: _at(now, 0, 16),
      end: _at(now, 0, 22),
      area: 'Thirunakkara',
      distanceKm: 1.2,
      rating: 4.6,
      ratingCount: 23,
      spotsLeft: 2,
      startingSoon: true,
    ),
    Job(
      id: 'j2',
      category: JobCategory.catering,
      title: 'Wedding waiter',
      pay: 900,
      period: PayPeriod.day,
      start: _at(now, 1, 10),
      end: _at(now, 1, 15, 30),
      area: 'Nagampadam',
      distanceKm: 3.4,
      rating: 4.8,
      ratingCount: 61,
      spotsLeft: 6,
    ),
    Job(
      id: 'j3',
      category: JobCategory.delivery,
      title: 'Evening delivery rider',
      pay: 120,
      period: PayPeriod.hour,
      start: _at(now, 0, 18),
      end: _at(now, 0, 22),
      area: 'Baker Junction',
      distanceKm: 2.1,
      rating: null,
      spotsLeft: 3,
    ),
    Job(
      id: 'j4',
      category: JobCategory.cleaning,
      title: 'House cleaning after function',
      pay: 1200,
      period: PayPeriod.fixed,
      start: _at(now, 2, 9),
      end: _at(now, 2, 13),
      area: 'Puthuppally',
      bandLow: 4,
      bandHigh: 6,
      rating: 4.2,
      ratingCount: 5,
      spotsLeft: 1,
    ),
    Job(
      id: 'j5',
      category: JobCategory.shop,
      title: 'Shop assistant, festival sale',
      pay: 650,
      period: PayPeriod.day,
      start: _at(now, 3, 9, 30),
      end: _at(now, 3, 18),
      area: 'Kanjikuzhy',
      distanceKm: 4.8,
      rating: 4.4,
      ratingCount: 12,
      spotsLeft: 2,
    ),
  ];

  static List<MyJob> myJobs(DateTime now) {
    final j = jobs(now);
    return [
      MyJob(job: j[0], state: MyJobState.confirmed),
      MyJob(job: j[1], state: MyJobState.pending),
      MyJob(job: j[3], state: MyJobState.standby, standbyNumber: 2),
      MyJob(job: j[4], state: MyJobState.done),
    ];
  }

  static const List<Applicant> applicants = [
    Applicant(
      name: 'Arun K.',
      area: 'Kottayam',
      rating: 4.8,
      ratingCount: 6,
      note: 'I have worked at two weddings.',
      isNew: false,
    ),
    Applicant(name: 'Binu M.', area: 'Changanassery', note: 'I can come on my own bike.', isNew: true),
    Applicant(
      name: 'Sajeev P.',
      area: 'Ettumanoor',
      rating: 3.9,
      ratingCount: 14,
      note: 'Available the whole day.',
      lowReliability: true,
    ),
  ];

  static List<EmployerPost> posts(DateTime now) => [
    EmployerPost(
      title: 'Wedding waiter',
      category: JobCategory.catering,
      start: _at(now, 1, 10),
      end: _at(now, 1, 15, 30),
      needed: 3,
      confirmed: 2,
      pending: 4,
    ),
    EmployerPost(
      title: 'Kitchen helper',
      category: JobCategory.kitchen,
      start: _at(now, 2, 7),
      end: _at(now, 2, 14),
      needed: 2,
      confirmed: 0,
      pending: 1,
    ),
  ];

  static List<AlertItem> alerts(DateTime now) => [
    AlertItem(
      title: 'You are confirmed for Workshop helper',
      context: 'Thirunakkara, today 4 PM',
      when: now.subtract(const Duration(minutes: 12)),
      unread: true,
    ),
    AlertItem(
      title: 'New job near you: Evening delivery rider',
      context: 'Baker Junction, Rs 120 / hour',
      when: now.subtract(const Duration(hours: 3)),
      unread: true,
    ),
    AlertItem(
      title: 'Rate your job at Hotel Anand',
      context: 'Done yesterday',
      when: now.subtract(const Duration(days: 1)),
    ),
  ];
}
