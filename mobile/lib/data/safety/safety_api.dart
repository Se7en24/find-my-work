/// The six report reasons (D33 #1). The codes are what the server stores; the words are ARB strings.
enum ReportReason {
  scam('scam'),
  feeAsked('fee_asked'),
  inappropriate('inappropriate'),
  underage('underage'),
  unpaid('unpaid'),
  other('other');

  const ReportReason(this.wire);
  final String wire;
}

/// What `report_content` reports about: a job, or a person.
enum ReportTarget { job, user }

/// What `block_user` answered. Never shown to the blocked person.
class BlockResult {
  const BlockResult({this.changed = true, this.cancelled = 0});
  final bool changed;
  final int cancelled;
}

/// One row of `list_blocks`: a name only (the place label or first name and initial). No phone, no rating.
class BlockedPerson {
  const BlockedPerson({required this.userId, required this.isEmployer, required this.name, this.blockedAt});
  final String userId;
  final bool isEmployer;
  final String name;
  final DateTime? blockedAt;

  static BlockedPerson? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['user_id'];
    if (id is! String) return null;
    return BlockedPerson(
      userId: id,
      isEmployer: raw['role'] == 'employer',
      name: (raw['name'] as String?) ?? '',
      blockedAt: DateTime.tryParse('${raw['blocked_at']}')?.toUtc(),
    );
  }
}

/// Report, block, unblock, the blocked list (slice 7 round 1). Every method throws `ApiError`; nothing is queued offline.
abstract interface class SafetyApi {
  /// `report_content`. The answer is the same for every accepted-looking case (a target that is gone or
  /// out of reach stores nothing), so success tells the reporter nothing about the target.
  Future<void> report(ReportTarget type, String targetId, ReportReason reason, {String? note});

  /// `block_user`. Silent: the other person is never told.
  Future<BlockResult> block(String userId);

  /// `unblock_user`. Nothing cancelled comes back.
  Future<void> unblock(String userId);

  /// `list_blocks`, newest first, at most 200.
  Future<List<BlockedPerson>> blocks();
}
