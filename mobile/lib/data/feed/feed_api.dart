import 'feed_models.dart';

/// The worker's side of jobs: the feed, the detail, the saved area and the
/// category names. Implemented on Supabase in the app and by a fake in widget
/// tests. All methods throw `ApiError` on failure.
abstract interface class FeedApi {
  /// `nearby_jobs`. Sends an area id and a distance, never coordinates.
  Future<List<FeedJob>> nearbyJobs(FeedQuery query);

  /// `get_job`. Throws `ApiErrorCode.jobNotFound` for every reason a job is
  /// not visible (the server answer is the same for all of them).
  Future<JobDetail> getJob(String jobId, {required int areaId});

  /// `set_seeker_area`: saves the worker's area, nothing else changes.
  Future<void> setSeekerArea(int areaId);

  /// Active categories with names from `categories.label_en`, in table order.
  Future<List<FeedCategory>> categories();
}
