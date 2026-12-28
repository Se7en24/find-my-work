import 'dart:async';

import 'package:find_my_work/data/account/account_api.dart';
import 'package:find_my_work/data/identity/api_error.dart';

/// Delete my account and the grace period in memory (the slice 7 round 2 contract).
class FakeAccountApi implements AccountApi {
  FakeAccountApi({DeletionPreview? preview, DateTime? purgeAt})
    : previewData = preview ?? const DeletionPreview(blockedByCompensation: false, workerBookings: [], employerJobs: [], graceDays: 7, workerOwed: 0),
      purgeAt = purgeAt ?? DateTime(2026, 11, 29, 11, 30);

  DeletionPreview previewData;
  DateTime purgeAt;
  final List<String> calls = [];
  ApiError? previewError;
  ApiError? requestError;
  ApiError? cancelError;
  ApiError? statusError;
  Completer<void>? holdRequest;

  @override
  Future<DeletionPreview> preview() async {
    calls.add('preview');
    if (previewError != null) throw previewError!;
    return previewData;
  }

  @override
  Future<DeletionStatus> requestDeletion() async {
    calls.add('request');
    if (holdRequest != null) await holdRequest!.future;
    if (requestError != null) throw requestError!;
    return DeletionStatus(status: 'pending_deletion', requestedAt: DateTime(2026, 11, 22, 11, 30), purgeAt: purgeAt);
  }

  @override
  Future<void> cancelDeletion() async {
    calls.add('cancel');
    if (cancelError != null) throw cancelError!;
  }

  @override
  Future<DeletionStatus> status() async {
    calls.add('status');
    if (statusError != null) throw statusError!;
    return DeletionStatus(status: 'pending_deletion', requestedAt: DateTime(2026, 11, 22, 11, 30), purgeAt: purgeAt);
  }
}
