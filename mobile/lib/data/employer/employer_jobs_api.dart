import 'job_models.dart';

/// The employer side of jobs: post, list my posts, categories. Cancelling goes
/// through `WorkApi.cancelJob` (it needs the tier and money reads beside it).
/// Implemented on Supabase in the app and by a fake in widget tests (no
/// network in tests). All methods throw `ApiError` on failure.
abstract interface class EmployerJobsApi {
  /// `post_job`. [clientRequestId] makes a retry safe: the same id returns the
  /// first job again with `replayed` set.
  Future<PostResult> postJob(PostRequest request, {required String clientRequestId});

  /// My own posts, newest first (a plain select of safe columns under RLS).
  Future<List<MyPost>> myPosts();

  /// The category list with names from `categories.label_en`.
  Future<List<PostCategory>> categories();
}
