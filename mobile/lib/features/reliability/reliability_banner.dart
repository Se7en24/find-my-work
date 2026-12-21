import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/work_providers.dart';
import '../../core/icons.dart';
import '../../core/tokens.dart';
import '../../core/typography.dart';
import '../../data/work/work_models.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/fmw_button.dart';
import '../../widgets/fmw_ink_well.dart';
import 'reliability_parts.dart';

/// One banner at a time, the most serious (UX 5.2): Low, Limited or Paused. Icon plus words, never colour
/// alone. "See details" opens My reliability. Closed for this session only. Never a score, a count, a date of
/// an old event or a reason. A failed load shows nothing (the server judges every action anyway).
class ReliabilityBanner extends ConsumerWidget {
  const ReliabilityBanner({super.key, this.margin});

  /// Where the screen already has its own margin (Me), pass a smaller one.
  final EdgeInsets? margin;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final closed = ref.watch(reliabilityBannerClosedProvider);
    final s = ref.watch(standingProvider).value;
    if (closed || s == null || !s.hasBanner) return const SizedBox.shrink();
    final l = AppLocalizations.of(context);
    final until = s.pausedUntil;
    final text = switch (s.step) {
      StandingStep.low => l.reliabLowBanner,
      StandingStep.limited => l.reliabLimitedBanner,
      _ => until == null ? l.reliabPausedBodyNoDateBanner : l.reliabPausedBanner(pauseDate(until)),
    };
    final big = bigText(context);
    final icon = ExcludeSemantics(
      child: Icon(s.step == StandingStep.low ? FmwIcons.info : FmwIcons.warning, size: FmwSizes.icon, color: FmwColors.warning),
    );
    final close = Semantics(
      button: true,
      label: l.reliabBannerClose,
      excludeSemantics: true,
      onTap: () => ref.read(reliabilityBannerClosedProvider.notifier).close(),
      child: FmwInkWell(
        onTap: () => ref.read(reliabilityBannerClosedProvider.notifier).close(),
        overlay: FmwColors.pressOverlayOnLight,
        builder: (context, _) => const SizedBox(
          width: FmwSizes.tapTarget,
          height: FmwSizes.tapTarget,
          child: Icon(FmwIcons.close, size: FmwSizes.icon, color: FmwColors.ink),
        ),
      ),
    );
    final words = Text(text, style: FmwType.body);
    final cta = FmwButton(
      label: l.reliabBannerDetails,
      kind: FmwButtonKind.secondary,
      expand: big,
      onPressed: () => context.push(Routes.myReliability),
    );
    return Padding(
      padding: margin ?? bannerMargin,
      child: Semantics(
        container: true,
        liveRegion: true,
        child: DecoratedBox(
          decoration: BoxDecoration(color: FmwColors.infoTint, borderRadius: BorderRadius.circular(FmwRadii.md)),
          child: Padding(
            padding: const EdgeInsets.all(FmwSpacing.s3),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (!big) ...[icon, const SizedBox(width: FmwSpacing.s3)],
                    Expanded(
                      child: big ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [icon, const SizedBox(height: FmwSpacing.s1), words]) : words,
                    ),
                    close,
                  ],
                ),
                const SizedBox(height: FmwSpacing.s2),
                big ? cta : Align(alignment: Alignment.centerLeft, child: cta),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
