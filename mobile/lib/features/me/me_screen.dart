import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../app/router.dart';
import '../../core/app_config.dart';
import '../../core/icons.dart';
import '../../core/mode.dart';
import '../../core/tokens.dart';
import '../../core/typography.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/fmw_button.dart';
import '../../widgets/fmw_ink_well.dart';
import '../../widgets/fmw_mark.dart';
import '../../widgets/fmw_snackbar.dart';
import '../../widgets/fmw_top_bar.dart';
import '../../widgets/screen_frame.dart';

/// Me tab, shared by both modes. Holds the mode switch and, in debug builds
/// only, the entry to the component gallery.
class MeScreen extends ConsumerWidget {
  const MeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final mode = ref.watch(modeProvider);
    final seeker = mode == AppMode.seeker;

    void later() => showFmwSnack(context, l.snackLater);

    return ScreenFrame(
      topBar: FmwTopBar.title(title: l.navMe),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(FmwSizes.screenMargin, FmwSpacing.s2, FmwSizes.screenMargin, FmwSpacing.s6),
        children: [
          Row(
            children: [
              const FmwMark(size: 56),
              const SizedBox(width: FmwSpacing.s4),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(AppConfig.appName, style: FmwType.title2),
                    Text(seeker ? l.meYouAreFinding : l.meYouAreHiring, style: FmwType.secondary),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: FmwSpacing.s4),
          FmwButton(
            label: seeker ? l.meSwitchToHiring : l.meSwitchToFinding,
            kind: FmwButtonKind.secondary,
            icon: FmwIcons.swap,
            onPressed: () => ref.read(modeProvider.notifier).set(seeker ? AppMode.employer : AppMode.seeker),
          ),
          const SizedBox(height: FmwSpacing.s6),
          DecoratedBox(
            decoration: BoxDecoration(color: FmwColors.sage, borderRadius: BorderRadius.circular(FmwRadii.md)),
            child: Column(
              children: [
                _Row(icon: FmwIcons.me, title: l.meProfile, onTap: later),
                const _Rule(),
                _Row(icon: FmwIcons.safety, title: l.meSafety, onTap: later),
                const _Rule(),
                _Row(icon: FmwIcons.help, title: l.meHelp, onTap: later),
                const _Rule(),
                _Row(icon: FmwIcons.settings, title: l.meSettings, onTap: later),
                if (kDebugMode) ...[
                  const _Rule(),
                  _Row(icon: FmwIcons.gallery, title: l.meGallery, onTap: () => context.push(Routes.gallery)),
                ],
              ],
            ),
          ),
          const SizedBox(height: FmwSpacing.s4),
          FmwButton(label: l.meLogout, kind: FmwButtonKind.text, icon: FmwIcons.logout, onPressed: later),
        ],
      ),
    );
  }
}

/// Settings row (5.15): flat, 56 dp minimum, 24 dp leading icon in ink2.
class _Row extends StatelessWidget {
  const _Row({required this.icon, required this.title, required this.onTap});
  final IconData icon;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: title,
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
                Expanded(child: Text(title, style: FmwType.body)),
                const Icon(FmwIcons.chevronRight, size: FmwSizes.icon, color: FmwColors.ink2),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Rule extends StatelessWidget {
  const _Rule();

  @override
  Widget build(BuildContext context) => const Padding(padding: EdgeInsets.only(left: 56), child: Divider(height: 1));
}
