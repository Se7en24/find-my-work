import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/alerts_providers.dart';
import '../../core/push_gateway.dart';
import '../../core/tokens.dart';
import '../../core/typography.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/fmw_button.dart';
import '../../widgets/fmw_sheet.dart';
import '../../widgets/fmw_snackbar.dart';
import '../work/work_common.dart';

/// "Get alerts about your jobs": our own sheet first, the phone's dialog only
/// when the person says yes (UX 2.2). Never at launch or sign-up; shown after
/// a worker's first Apply, after an employer's "Send for checking", and one
/// second chance, then never again.
Future<void> askForAlerts(BuildContext context, WidgetRef ref, AlertAsk trigger) async {
  final push = ref.read(pushProvider.notifier);
  // A new booking while alerts are off brings the banner back.
  if (!ref.read(pushProvider).on) unawaited(push.showBannerAgain());
  if (!await push.mayAsk() || !context.mounted) return;
  final l = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final employer = trigger == AlertAsk.afterSend;
  await push.noteAsked();
  if (!context.mounted) return;
  final yes = await showWorkSheet<bool>(
    context,
    builder: (_) => _PermissionSheet(employer: employer),
  );
  if (yes != true) return;
  final answer = await push.requestSystem();
  if (answer != PushPermission.granted) showFmwSnackOn(messenger, l.permDeniedSnack);
}

class _PermissionSheet extends StatelessWidget {
  const _PermissionSheet({required this.employer});
  final bool employer;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return FmwSheetBody(
      title: l.permAskTitle,
      actions: [
        FmwButton(label: l.permAskAllow, onPressed: () => Navigator.of(context).pop(true)),
        FmwButton(label: l.permAskLater, kind: FmwButtonKind.text, onPressed: () => Navigator.of(context).pop(false)),
      ],
      child: Text(employer ? l.permAskBodyEmployer : l.permAskBodyWorker, style: FmwType.body),
    );
  }
}

/// "Make sure alerts arrive": generic battery steps (Android). Shown once on
/// the first confirmed booking; the Settings row opens it again.
Future<void> showBatteryGuide(BuildContext context, WidgetRef ref) async {
  final push = ref.read(pushProvider.notifier);
  await push.markBatterySeen();
  if (!context.mounted) return;
  await showWorkSheet<void>(context, builder: (_) => const BatteryGuideSheet());
}

class BatteryGuideSheet extends ConsumerWidget {
  const BatteryGuideSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    return FmwSheetBody(
      title: l.batteryTitle,
      actions: [
        FmwButton(
          label: l.batteryOpen,
          onPressed: () async {
            final nav = Navigator.of(context);
            await ref.read(pushProvider.notifier).openBatterySettings();
            if (nav.mounted) nav.pop();
          },
        ),
        FmwButton(label: l.batteryLater, kind: FmwButtonKind.text, onPressed: () => Navigator.of(context).pop()),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l.batteryBody, style: FmwType.body),
          const SizedBox(height: FmwSpacing.s3),
          for (final s in [l.batteryStep1, l.batteryStep2, l.batteryStep3]) ...[
            Text(s, style: FmwType.bodyStrong),
            const SizedBox(height: FmwSpacing.s1),
          ],
          const SizedBox(height: FmwSpacing.s2),
          Text(l.batteryNote, style: FmwType.secondary),
        ],
      ),
    );
  }
}

/// "This is for your Hiring space": a push for the other space never switches
/// by itself (D19). Pops true when the person chose Switch.
Future<bool> showSwitchSpaceSheet(BuildContext context, {required bool toHiring}) async {
  final l = AppLocalizations.of(context);
  final yes = await showWorkSheet<bool>(
    context,
    builder: (_) => FmwSheetBody(
      title: toHiring ? l.switchSpaceTitleHiring : l.switchSpaceTitleWork,
      actions: [
        Builder(
          builder: (ctx) => FmwButton(label: l.switchSpaceSwitch, onPressed: () => Navigator.of(ctx).pop(true)),
        ),
        Builder(
          builder: (ctx) => FmwButton(
            label: l.switchSpaceNotNow,
            kind: FmwButtonKind.text,
            onPressed: () => Navigator.of(ctx).pop(false),
          ),
        ),
      ],
      child: Text(l.switchSpaceBody, style: FmwType.body),
    ),
  );
  return yes == true;
}
