import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/safety_providers.dart';
import '../../app/work_providers.dart';
import '../../core/icons.dart';
import '../../core/tokens.dart';
import '../../core/typography.dart';
import '../../data/identity/models.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/fmw_button.dart';
import '../../widgets/fmw_snackbar.dart';
import '../../widgets/fmw_top_bar.dart';
import '../../widgets/screen_frame.dart';
import '../../widgets/status_banner.dart';

/// S14 Safety (Me > Safety): the help line block first, then the plain tips (UX 4).
class SafetyScreen extends ConsumerWidget {
  const SafetyScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final tips = [l.safetyTipPublic, l.safetyTipFee, l.safetyTipOtp, l.safetyTipTell];
    return Scaffold(
      backgroundColor: FmwColors.paper,
      body: ScreenFrame(
        topBar: FmwTopBar.title(title: l.meSafety, onBack: () => context.canPop() ? context.pop() : context.go(Routes.me)),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(FmwSizes.screenMargin, FmwSpacing.s2, FmwSizes.screenMargin, FmwSpacing.s6),
          children: [
            if (ref.watch(safetyHelpVisibleProvider)) ...[const SafetyHelpBlock(), const SizedBox(height: FmwSpacing.s6)],
            Semantics(header: true, child: Text(l.safetyTipsTitle, style: FmwType.title3)),
            const SizedBox(height: FmwSpacing.s2),
            for (final t in tips)
              Padding(
                padding: const EdgeInsets.only(bottom: FmwSpacing.s2),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(top: 2),
                      child: Icon(FmwIcons.check, size: 20, color: FmwColors.ink2),
                    ),
                    const SizedBox(width: FmwSpacing.s3),
                    Expanded(child: Text(t, style: FmwType.body)),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// "If you are in danger": one tap-to-dial button per line from the config. The app only opens the phone's
/// dialler with the number typed in; it never places the call and needs no phone permission.
class SafetyHelpBlock extends ConsumerWidget {
  const SafetyHelpBlock({super.key});

  String? _line(AppLocalizations l, HelpLine h) => switch (h.code) {
    'emergency' => l.safetyHelpEmergency(h.number),
    'women' => l.safetyHelpWomen(h.number),
    'child' => l.safetyHelpChild(h.number),
    'cyber' => l.safetyHelpCyber(h.number),
    _ => null,
  };

  Future<void> _call(BuildContext context, WidgetRef ref, String number) async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final opened = await ref.read(contactLauncherProvider).dial(number);
    if (!opened) showFmwSnackOn(messenger, l.safetyHelpNoDial(number));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final help = ref.watch(safetyHelpProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(header: true, container: true, child: Text(l.safetyHelpTitle, style: FmwType.title2)),
        const SizedBox(height: FmwSpacing.s3),
        if (!help.verified) ...[
          StatusBanner(message: l.safetyHelpUnchecked, kind: StatusBannerKind.info),
          const SizedBox(height: FmwSpacing.s3),
        ],
        for (final h in help.lines)
          if (_line(l, h) case final text?) ...[
            Semantics(container: true, child: Text(text, style: FmwType.body)),
            const SizedBox(height: FmwSpacing.s2),
            Semantics(
              button: true,
              label: l.safetyHelpCallSpoken(h.number),
              excludeSemantics: true,
              child: FmwButton(
                label: l.safetyHelpCall(h.number),
                icon: FmwIcons.phone,
                kind: FmwButtonKind.secondary,
                onPressed: () => _call(context, ref, h.number),
              ),
            ),
            const SizedBox(height: FmwSpacing.s4),
          ],
        Semantics(container: true, child: Text(l.safetyHelpNote, style: FmwType.secondary)),
      ],
    );
  }
}
