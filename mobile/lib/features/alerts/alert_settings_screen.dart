import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/alerts_providers.dart';
import '../../app/router.dart';
import '../../core/icons.dart';
import '../../core/tokens.dart';
import '../../core/typography.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/fmw_ink_well.dart';
import '../../widgets/fmw_snackbar.dart';
import '../../widgets/fmw_top_bar.dart';
import '../../widgets/screen_frame.dart';
import '../../widgets/visible_refresh.dart';
import 'alert_channels.dart';
import 'alert_sheets.dart';

/// Settings (S11) holds only the alert rows: no per-event switches, because
/// "Still coming?" and cancel notices must not be switchable off (UX 2.3).
class AlertSettingsScreen extends ConsumerStatefulWidget {
  const AlertSettingsScreen({super.key});

  @override
  ConsumerState<AlertSettingsScreen> createState() => _AlertSettingsScreenState();
}

class _AlertSettingsScreenState extends ConsumerState<AlertSettingsScreen> {
  bool _saving = false;

  Future<void> _toggle(bool value) async {
    if (_saving) return;
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _saving = true);
    final ok = await ref.read(pushProvider.notifier).setShowDetails(value);
    if (!mounted) return;
    setState(() => _saving = false);
    if (!ok) showFmwSnackOn(messenger, l.settingsAlertsSaveFailed);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final push = ref.watch(pushProvider);
    final notifier = ref.read(pushProvider.notifier);
    final onWord = push.on ? l.settingsAlertsOn : l.settingsAlertsOff;
    return Scaffold(
      backgroundColor: FmwColors.paper,
      body: ScreenFrame(
        topBar: FmwTopBar.title(title: l.meSettings, onBack: () => context.canPop() ? context.pop() : context.go(Routes.alerts)),
        // The word On or Off follows the phone: it is read again on return from the phone's own page.
        child: VisibleRefresh(
          onRefresh: notifier.refreshPermission,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(FmwSizes.screenMargin, FmwSpacing.s2, FmwSizes.screenMargin, FmwSpacing.s6),
            children: [
              DecoratedBox(
                decoration: BoxDecoration(color: FmwColors.sage, borderRadius: BorderRadius.circular(FmwRadii.md)),
                child: Column(
                  children: [
                    if (push.available) ...[
                      _SettingsRow(
                        icon: FmwIcons.alerts,
                        title: l.settingsAlertsRow,
                        value: onWord,
                        onTap: () => push.on ? notifier.openAlertSettings() : notifier.turnOn(),
                      ),
                      const Padding(padding: EdgeInsets.only(left: 56), child: Divider(height: 1)),
                    ],
                    _SwitchRow(
                      title: l.settingsAlertDetails,
                      help: l.settingsAlertDetailsHelp,
                      value: push.showDetails,
                      onChanged: _saving ? null : _toggle,
                    ),
                    if (notifier.supportsBatteryGuide) ...[
                      const Padding(padding: EdgeInsets.only(left: 56), child: Divider(height: 1)),
                      _SettingsRow(
                        icon: FmwIcons.clock,
                        title: l.settingsBatteryRow,
                        onTap: () => showBatteryGuide(context, ref),
                      ),
                    ],
                  ],
                ),
              ),
              if (!push.showDetails) ...[
                const SizedBox(height: FmwSpacing.s3),
                Builder(
                  builder: (context) {
                    final h = hiddenAlertText(l, HiddenAlertKind.general);
                    return Text(l.settingsAlertDetailsOff(h.title, h.body), style: FmwType.secondary);
                  },
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _SettingsRow extends StatelessWidget {
  const _SettingsRow({required this.icon, required this.title, required this.onTap, this.value});
  final IconData icon;
  final String title;
  final String? value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: [title, ?value].join(', '),
    excludeSemantics: true,
    onTap: onTap,
    child: FmwInkWell(
      onTap: onTap,
      radius: FmwRadii.md,
      overlay: FmwColors.pressOverlayOnLight,
      builder: (context, _) => ConstrainedBox(
        constraints: const BoxConstraints(minHeight: FmwSizes.listTileMin),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: FmwSpacing.s4, vertical: FmwSpacing.s2),
          child: Row(
            children: [
              Icon(icon, size: FmwSizes.icon, color: FmwColors.ink2),
              const SizedBox(width: FmwSpacing.s4),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: FmwType.body),
                    if (value != null) Text(value!, style: FmwType.secondaryStrong),
                  ],
                ),
              ),
              const Icon(FmwIcons.chevronRight, size: FmwSizes.icon, color: FmwColors.ink2),
            ],
          ),
        ),
      ),
    ),
  );
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({required this.title, required this.help, required this.value, required this.onChanged});
  final String title;
  final String help;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final toggle = onChanged == null ? null : () => onChanged!(!value);
    return MergeSemantics(
      child: Semantics(
        toggled: value,
        onTap: toggle,
        label: title,
        hint: help,
        child: FmwInkWell(
          onTap: toggle,
          radius: FmwRadii.md,
          overlay: FmwColors.pressOverlayOnLight,
          builder: (context, _) => ConstrainedBox(
            constraints: const BoxConstraints(minHeight: FmwSizes.listTileMin),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: FmwSpacing.s4, vertical: FmwSpacing.s2),
              child: Row(
                children: [
                  const Icon(FmwIcons.lock, size: FmwSizes.icon, color: FmwColors.ink2),
                  const SizedBox(width: FmwSpacing.s4),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, style: FmwType.body),
                        Text(help, style: FmwType.secondary),
                      ],
                    ),
                  ),
                  ExcludeSemantics(child: Switch(value: value, onChanged: onChanged)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
