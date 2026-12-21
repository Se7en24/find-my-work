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
import '../../widgets/fmw_top_bar.dart';
import '../../widgets/screen_frame.dart';
import '../../widgets/skeleton.dart';
import '../ratings/dispute_sheet.dart';
import '../seeker/feed/feed_parts.dart' show StatusBlock;
import 'reliability_parts.dart';

/// S16 My reliability (UX 5.3): five named steps, no numbers anywhere, what helps, what hurts, what has no
/// effect, the rating, the pause end date, and up to three No-shows the worker may still dispute.
class ReliabilityScreen extends ConsumerStatefulWidget {
  const ReliabilityScreen({super.key});

  @override
  ConsumerState<ReliabilityScreen> createState() => _ReliabilityScreenState();
}

class _ReliabilityScreenState extends ConsumerState<ReliabilityScreen> {
  @override
  void initState() {
    super.initState();
    // Always the server's latest step (the app never trusts a cached one).
    Future.microtask(() {
      if (mounted) ref.invalidate(standingProvider);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final data = ref.watch(standingProvider);
    return Scaffold(
      backgroundColor: FmwColors.paper,
      body: ScreenFrame(
        topBar: FmwTopBar.title(title: l.reliabTitle, onBack: () => context.canPop() ? context.pop() : context.go(Routes.me)),
        child: data.when(
          loading: () => const Padding(
            padding: EdgeInsets.all(FmwSizes.screenMargin),
            child: SkeletonScope(child: Column(children: [SkeletonBox(height: 72), SizedBox(height: 12), SkeletonBox(height: 120)])),
          ),
          error: (_, _) => StatusBlock(
            icon: FmwIcons.error,
            title: l.reliabError,
            body: '',
            actions: [FmwButton(label: l.commonRetry, kind: FmwButtonKind.secondary, expand: false, onPressed: () => ref.invalidate(standingProvider))],
          ),
          data: (s) => RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(standingProvider);
              await ref.read(standingProvider.future).catchError((Object _) => Standing.unknown);
            },
            child: _Body(standing: s),
          ),
        ),
      ),
    );
  }
}

String _stepWord(AppLocalizations l, StandingStep s) => switch (s) {
  StandingStep.newWorker => l.reliabStepNew,
  StandingStep.good => l.reliabStepGood,
  StandingStep.low => l.reliabStepLow,
  StandingStep.limited => l.reliabStepLimited,
  StandingStep.paused => l.reliabStepPaused,
};

String _stepName(AppLocalizations l, StandingStep s) => switch (s) {
  StandingStep.newWorker => l.reliabNameNew,
  StandingStep.good => l.reliabNameGood,
  StandingStep.low => l.reliabNameLow,
  StandingStep.limited => l.reliabNameLimited,
  StandingStep.paused => l.reliabNamePaused,
};

String _sentence(AppLocalizations l, Standing s) => switch (s.step) {
  StandingStep.newWorker => l.reliabNewBody,
  StandingStep.good => l.reliabGoodBody,
  StandingStep.low => l.reliabLowBody,
  StandingStep.limited => l.reliabLimitedBody,
  StandingStep.paused => s.pausedUntil == null ? l.reliabPausedBodyNoDateBanner : l.reliabPausedBody(pauseDate(s.pausedUntil!)),
};

/// A code from the server to its plain words; a code this build does not know is left out.
String? _helps(AppLocalizations l, String c) => switch (c) {
  'attend' => l.reliabHelpAttend,
  'cancel_early' => l.reliabHelpCancelEarly,
  'answer_still_coming' => l.reliabHelpStillComing,
  _ => null,
};

String? _hurts(AppLocalizations l, String c) => switch (c) {
  'no_show' => l.reliabHurtNoShow,
  'cancel_late' => l.reliabHurtCancelLate,
  'cancel_early' => l.reliabHurtCancelEarly,
  _ => null,
};

String? _noEffect(AppLocalizations l, String c) => switch (c) {
  'first_cancel_in_30_days' => l.reliabNoEffFirstCancel,
  'employer_cancelled' => l.reliabNoEffEmployerCancel,
  'moved_to_standby' => l.reliabNoEffStandby,
  'unused_standby' => l.reliabNoEffUnusedStandby,
  'declined_changed_job' => l.reliabNoEffDeclined,
  'disputed_no_show' => l.reliabNoEffDisputed,
  _ => null,
};

class _Body extends ConsumerWidget {
  const _Body({required this.standing});
  final Standing standing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final s = standing;
    final helps = [for (final c in s.helps) ?_helps(l, c)];
    final hurts = [for (final c in s.hurts) ?_hurts(l, c)];
    final none = [for (final c in s.noEffect) ?_noEffect(l, c)];
    Widget list(String title, List<String> items) => items.isEmpty
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(top: FmwSpacing.s4),
            child: Semantics(
              container: true,
              explicitChildNodes: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(header: true, child: Text(title, style: FmwType.title3)),
                  const SizedBox(height: FmwSpacing.s1),
                  for (final i in items)
                    Padding(
                      padding: const EdgeInsets.only(bottom: FmwSpacing.s1),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const ExcludeSemantics(child: Text('•  ')),
                          Expanded(child: Text(i, style: FmwType.body)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          );

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(FmwSizes.screenMargin, FmwSpacing.s2, FmwSizes.screenMargin, FmwSpacing.s6),
      children: [
        _Meter(current: s.step),
        const SizedBox(height: FmwSpacing.s4),
        Semantics(header: true, child: Text(l.reliabWhere(_stepName(l, s.step)), style: FmwType.title2)),
        const SizedBox(height: FmwSpacing.s1),
        Text(_sentence(l, s), style: FmwType.body),
        if (s.step != StandingStep.good && s.step != StandingStep.newWorker) ...[
          const SizedBox(height: FmwSpacing.s2),
          Text(l.reliabRecover, style: FmwType.body),
        ],
        const SizedBox(height: FmwSpacing.s3),
        Text(
          s.ratingAvg == null || s.ratingCount == 0 ? l.reliabNoRating : l.reliabRatingLine(s.ratingAvg!.toStringAsFixed(1), s.ratingCount),
          style: FmwType.bodyStrong,
        ),
        list(l.reliabHelpsTitle, helps),
        list(l.reliabHurtsTitle, hurts),
        list(l.reliabNoEffectTitle, none),
        if (helps.isNotEmpty || hurts.isNotEmpty || none.isNotEmpty) ...[
          const SizedBox(height: FmwSpacing.s3),
          Text(l.reliabOlder, style: FmwType.secondary),
        ],
        if (s.disputable.isNotEmpty) ...[
          const SizedBox(height: FmwSpacing.s4),
          Semantics(header: true, child: Text(l.reliabDisputeTitle, style: FmwType.title3)),
          const SizedBox(height: FmwSpacing.s2),
          for (final d in s.disputable) ...[
            FmwButton(
              label: d.jobTitle.isEmpty ? l.disputeOpen : d.jobTitle,
              kind: FmwButtonKind.secondary,
              onPressed: () async {
                final sent = await showDisputeSheet(context, d.applicationId);
                if (sent == true) ref.invalidate(standingProvider);
              },
            ),
            const SizedBox(height: FmwSpacing.s2),
          ],
        ],
      ],
    );
  }
}

/// Five labelled steps in a row; a stacked list at large text. The current step has a filled marker and the
/// words "you are here" (never colour alone). A list of rows for a screen reader, not a slider.
class _Meter extends StatelessWidget {
  const _Meter({required this.current});
  final StandingStep current;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final big = bigText(context);
    Widget cell(StandingStep st) {
      final here = st == current;
      final word = _stepWord(l, st);
      return Semantics(
        container: true,
        selected: here,
        label: here ? l.reliabMeterHere(word) : word,
        excludeSemantics: true,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: FmwSpacing.s1),
          child: Row(
            mainAxisSize: big ? MainAxisSize.max : MainAxisSize.min,
            children: [
              Icon(here ? Icons.circle : Icons.circle_outlined, size: 16, color: FmwColors.ink),
              const SizedBox(width: FmwSpacing.s1),
              Flexible(child: Text(here && big ? l.reliabMeterHere(word) : word, style: here ? FmwType.bodyStrong : FmwType.body)),
            ],
          ),
        ),
      );
    }

    const steps = StandingStep.values;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: l.reliabMeterLabel,
      child: big
          ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [for (final st in steps) cell(st)])
          : Wrap(spacing: FmwSpacing.s3, runSpacing: FmwSpacing.s1, children: [for (final st in steps) cell(st)]),
    );
  }
}
