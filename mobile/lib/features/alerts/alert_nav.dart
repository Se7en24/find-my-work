import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/alerts_providers.dart';
import '../../app/employer_providers.dart';
import '../../app/providers.dart';
import '../../app/router.dart';
import '../../app/session.dart';
import '../../app/work_providers.dart';
import '../../core/mode.dart';
import '../../data/alerts/alert_models.dart';
import '../../data/identity/models.dart' show AppModeWire;
import '../../l10n/app_localizations.dart';
import '../../widgets/fmw_snackbar.dart';
import 'alert_sheets.dart';
import 'alert_target.dart';

/// A tap on a row (or on a push, in 5b-2): marks it read, asks to switch space
/// when it belongs to the other one, then opens the screen in its current state.
Future<void> openAlert(BuildContext context, WidgetRef ref, AlertEntry item) async {
  final router = GoRouter.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final l = AppLocalizations.of(context);
  final mode = ref.read(modeProvider);

  if (item.space == spaceOf(mode)) {
    unawaited(ref.read(alertsProvider.notifier).markRead(item.id));
  } else {
    unawaited(_markOtherSpaceRead(ref, item));
  }

  if (item.space != spaceOf(mode)) {
    final yes = await showSwitchSpaceSheet(context, toHiring: item.space == AlertSpace.employer);
    if (!yes) return;
    if (!ref.read(sessionProvider.notifier).switchSpace(modeOf(item.space))) return;
    // The router moves to the other space's home first; then the target opens.
    await WidgetsBinding.instance.endOfFrame;
  }

  final comp = ref.read(compensationProvider);
  final target = alertTarget(
    item,
    recordApplication: (rec) => comp.worker.items.where((i) => i.recordId == rec).map((i) => i.applicationId).firstOrNull,
  );

  // An own post that is no longer in the list: the nearest list and one line.
  final jobId = target.jobId;
  final posts = ref.read(myPostsProvider);
  if (jobId != null && item.space == AlertSpace.employer && posts.posts != null && !posts.posts!.any((p) => p.id == jobId)) {
    showFmwSnackOn(messenger, l.alertTargetGone);
    router.go(Routes.posts);
    return;
  }

  if (target.myJobsChip != null) ref.read(myJobsChipRequestProvider.notifier).ask(target.myJobsChip!);
  if (target.tab) {
    router.go(target.path);
  } else {
    unawaited(router.push<void>(target.path, extra: target.sheet));
  }
}

Future<void> _markOtherSpaceRead(WidgetRef ref, AlertEntry item) async {
  try {
    await ref.read(alertsApiProvider).markRead([item.id]);
    unawaited(ref.read(unreadProvider.notifier).refresh());
  } catch (_) {
    // Reading stays in the list; the next open marks it again.
  }
}

/// The "{n} new in Hiring" line: the same sheet, then the other space's Alerts tab.
Future<void> openOtherSpaceAlerts(BuildContext context, WidgetRef ref) async {
  final router = GoRouter.of(context);
  final other = ref.read(modeProvider).other;
  final yes = await showSwitchSpaceSheet(context, toHiring: other == AppMode.employer);
  if (!yes) return;
  if (!ref.read(sessionProvider.notifier).switchSpace(other)) return;
  await WidgetsBinding.instance.endOfFrame;
  router.go(other == AppMode.employer ? Routes.employerAlerts : Routes.alerts);
}
