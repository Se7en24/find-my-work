import 'models.dart';

/// Placeholder content for screens that are not built yet: applicants (slice
/// 4) and alerts (slice 5). There is NO job data here: the feed, the detail
/// and My Jobs never read from this file (test/no_mock_jobs_test.dart).
abstract final class MockData {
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

  static List<AlertItem> alerts(DateTime now) => [
    AlertItem(
      title: 'You are confirmed for a job',
      context: 'Today 4 PM',
      when: now.subtract(const Duration(minutes: 12)),
      unread: true,
    ),
    AlertItem(
      title: 'New job near you',
      context: 'Rs 120 / hour',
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
