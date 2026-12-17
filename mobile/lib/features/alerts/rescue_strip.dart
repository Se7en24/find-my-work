import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/alerts_providers.dart';
import '../../app/feed_providers.dart';
import '../../data/identity/api_error.dart';
import '../../app/session.dart';
import '../../core/icons.dart';
import '../../core/mode.dart';
import '../../core/tokens.dart';
import '../../core/typography.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/fmw_button.dart';
import '../../widgets/fmw_snackbar.dart';
import '../work/work_common.dart';

/// Hides the same-day group on the server (`hide_rescue`), so it holds on every phone:
/// "Hidden. Undo" for 6 seconds. The feed stops boosting while it is hidden.
Future<void> hideRescue(BuildContext context, WidgetRef ref) async {
  final l = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final api = ref.read(alertsApiProvider);
  Future<void> set(bool hidden) async {
    try {
      await api.hideRescue(hidden);
    } on ApiError {
      // The strip stays as the server last said; the next refresh shows the truth.
    }
    ref.invalidate(rescueProvider);
    await ref.read(feedControllerProvider.notifier).refresh();
  }

  await set(true);
  showFmwSnackOn(messenger, l.rescueStripHidden, actionLabel: l.rescueStripUndo, onAction: () => set(false), duration: const Duration(seconds: 6));
}

/// The "no jobs are open {day} yet" note (UX 5.4), shown on the Jobs tab while
/// a cancelled or removed booking opened a same-day window with nothing in it.
/// With jobs in the window, the feed's own "Same-day work for you" group is the
/// strip (it has the same Hide button).
class RescueStrip extends ConsumerWidget {
  const RescueStrip({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = ref.watch(rescueProvider).value;
    if (r == null || r.day == null || r.jobs.isNotEmpty || r.hidden) return const SizedBox.shrink();
    final l = AppLocalizations.of(context);
    final word = rescueDayWord(l, ref.watch(clockProvider)(), r.day!);
    return Padding(
      padding: const EdgeInsets.fromLTRB(FmwSizes.screenMargin, FmwSpacing.s1, FmwSizes.screenMargin, FmwSpacing.s2),
      child: DecoratedBox(
        decoration: BoxDecoration(color: context.fmw.accentTint, borderRadius: BorderRadius.circular(FmwRadii.md)),
        child: Padding(
          padding: const EdgeInsets.all(FmwSpacing.s3),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const ExcludeSemantics(child: Icon(FmwIcons.jobs, size: FmwSizes.icon, color: FmwColors.ink)),
                  const SizedBox(width: FmwSpacing.s2),
                  Expanded(child: Semantics(header: true, child: Text(l.feedRescueHeader, style: FmwType.bodyStrong))),
                ],
              ),
              const SizedBox(height: FmwSpacing.s1),
              Text(l.rescueNone(word), style: FmwType.body),
              Align(
                alignment: Alignment.centerRight,
                child: FmwButton(
                  label: l.rescueStripHide,
                  kind: FmwButtonKind.text,
                  expand: false,
                  onPressed: () => hideRescue(context, ref),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
