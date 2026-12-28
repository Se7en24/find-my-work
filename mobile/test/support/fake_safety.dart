import 'package:find_my_work/data/identity/api_error.dart';
import 'package:find_my_work/data/safety/safety_api.dart';

/// Report, block and the blocked list in memory (the slice 7 round 1 contract).
class FakeSafetyApi implements SafetyApi {
  FakeSafetyApi({List<BlockedPerson>? blocked}) : blocked = blocked ?? [];

  List<BlockedPerson> blocked;
  final List<String> calls = [];
  final List<({ReportTarget type, String id, ReportReason reason, String? note})> reports = [];
  final List<String> blockedIds = [];
  final List<String> unblockedIds = [];

  ApiError? reportError;
  ApiError? blockError;
  ApiError? unblockError;
  ApiError? listError;

  @override
  Future<void> report(ReportTarget type, String targetId, ReportReason reason, {String? note}) async {
    calls.add('report');
    if (reportError != null) throw reportError!;
    reports.add((type: type, id: targetId, reason: reason, note: note));
  }

  @override
  Future<BlockResult> block(String userId) async {
    calls.add('block');
    if (blockError != null) throw blockError!;
    blockedIds.add(userId);
    return const BlockResult();
  }

  @override
  Future<void> unblock(String userId) async {
    calls.add('unblock');
    if (unblockError != null) throw unblockError!;
    unblockedIds.add(userId);
    blocked = [for (final b in blocked) if (b.userId != userId) b];
  }

  @override
  Future<List<BlockedPerson>> blocks() async {
    calls.add('list');
    if (listError != null) throw listError!;
    return blocked;
  }
}
