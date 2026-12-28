import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/hiring.dart';
import '../../app/providers.dart';
import '../../app/router.dart';
import '../../app/safety_providers.dart';
import '../../app/session.dart';
import '../../app/work_providers.dart';
import '../../core/icons.dart';
import '../../core/labels.dart';
import '../../core/mode.dart';
import '../../core/tokens.dart';
import '../../core/typography.dart';
import '../../data/identity/models.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/fmw_button.dart';
import '../../widgets/fmw_ink_well.dart';
import '../../widgets/fmw_mark.dart';
import '../../widgets/fmw_sheet.dart';
import '../../widgets/fmw_snackbar.dart';
import '../../widgets/fmw_top_bar.dart';
import '../../widgets/leave_dialog.dart';
import '../../widgets/screen_frame.dart';
import '../employer/approval/approval_text.dart';
import '../reliability/reliability_banner.dart';

/// Me tab, shared by both spaces, on real data (get_me). It holds the one
/// switch control of the app (D19), the profile summary and Log out. In debug
/// builds only it also holds the entry to the component gallery.
class MeScreen extends ConsumerWidget {
  const MeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final mode = ref.watch(modeProvider);
    final me = ref.watch(sessionProvider.select((s) => s.me));
    final areas = ref.watch(areasProvider).value ?? const <Area>[];
    final seeker = mode == AppMode.seeker;
    final other = mode.other;
    final otherReady = me?.hasSpace(other) ?? false;
    final money = ref.watch(compensationProvider).employer;
    final owedTotal = money?.open.fold<int>(0, (a, i) => a + (i.amountInr ?? 0)) ?? 0;
    final cancelsLate = money?.cancelsLate ?? false;

    void later() => showFmwSnack(context, l.snackLater);

    Future<void> switchOrSetUp() async {
      final messenger = ScaffoldMessenger.of(context);
      final ok = ref.read(sessionProvider.notifier).switchSpace(other);
      if (ok) {
        showFmwSnackOn(messenger, other == AppMode.employer ? l.spaceNowHiring : l.spaceNowFinding);
        return;
      }
      final start = await showFmwSheet<bool>(
        context: context,
        title: other == AppMode.employer ? l.setupTitleHiring : l.setupTitleFinding,
        builder: (_) => Text(l.setupIntro, style: FmwType.body),
        actions: [
          FmwButton(label: l.setupStart, onPressed: () => Navigator.of(context).pop(true)),
          const SizedBox(height: FmwSpacing.s2),
          FmwButton(label: l.setupLater, kind: FmwButtonKind.text, onPressed: () => Navigator.of(context).pop(false)),
        ],
      );
      if (start == true && context.mounted) context.push(Routes.setupFor(other));
    }

    Future<void> logout() async {
      final go = await showFmwConfirm(
        context,
        title: l.logoutTitle,
        body: l.logoutBody,
        stayLabel: l.logoutStay,
        goLabel: l.logoutConfirm,
      );
      if (go) await ref.read(sessionProvider.notifier).logout();
    }

    final summary = <String>[];
    if (me != null) {
      if (seeker && me.seeker != null) {
        final s = me.seeker!;
        final area = areas.where((a) => a.id == s.areaId).map((a) => a.name).firstOrNull;
        if (area != null) summary.add(l.meSummaryArea(area));
        final skills = [for (final slug in s.skills) ?skillLabel(l, slug)];
        if (skills.isNotEmpty) summary.add(l.meSummarySkills(skills.join(', ')));
        summary.add(l.meSummaryRadius(s.radiusKm));
      } else if (!seeker && me.employer != null) {
        final e = me.employer!;
        summary.add(l.meSummaryBusiness(e.businessName, e.type?.label(l) ?? ''));
        final area = areas.where((a) => a.id == e.areaId).map((a) => a.name).firstOrNull;
        if (area != null) summary.add(l.meSummaryArea(area));
      }
    }

    final otherTitle = other == AppMode.employer ? l.spaceCardHiring : l.spaceCardFinding;
    final switchLabel = otherReady
        ? (other == AppMode.employer ? l.meSwitchToHiring : l.meSwitchToFinding)
        : (other == AppMode.employer ? l.meSetupHiring : l.meSetupFinding);

    return ScreenFrame(
      topBar: FmwTopBar.title(title: l.navMe),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(FmwSizes.screenMargin, FmwSpacing.s2, FmwSizes.screenMargin, FmwSpacing.s6),
        children: [
          if (seeker) const ReliabilityBanner(margin: EdgeInsets.only(bottom: FmwSpacing.s3)),
          Row(
            children: [
              const FmwMark(size: 56),
              const SizedBox(width: FmwSpacing.s4),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(me?.displayName ?? '', style: FmwType.title2),
                    Text(seeker ? l.meYouAreFinding : l.meYouAreHiring, style: FmwType.secondary),
                    for (final line in summary) Text(line, style: FmwType.secondary),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: FmwSpacing.s4),
          DecoratedBox(
            decoration: BoxDecoration(
              color: FmwColors.card,
              borderRadius: BorderRadius.circular(FmwRadii.md),
              border: Border.all(color: FmwColors.hairline, width: FmwBorders.control),
            ),
            child: Padding(
              padding: const EdgeInsets.all(FmwSpacing.s4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(otherTitle, style: FmwType.bodyStrong),
                  Text(otherReady ? l.spaceCardReady : l.spaceCardNotSet, style: FmwType.secondary),
                  const SizedBox(height: FmwSpacing.s3),
                  FmwButton(
                    label: switchLabel,
                    kind: FmwButtonKind.secondary,
                    icon: FmwIcons.swap,
                    onPressed: switchOrSetUp,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: FmwSpacing.s2),
          Text(l.spaceKeptApart, style: FmwType.secondary),
          const SizedBox(height: FmwSpacing.s6),
          DecoratedBox(
            decoration: BoxDecoration(color: FmwColors.sage, borderRadius: BorderRadius.circular(FmwRadii.md)),
            child: Column(
              children: [
                if (!seeker && me?.employer != null) ...[
                  _Row(
                    icon: FmwIcons.me,
                    title: l.hiringDetailsTitle,
                    subtitle: hiringStatusWord(l, ref.watch(hiringGateProvider)),
                    onTap: () => context.push(Routes.hiringDetails),
                  ),
                  const _Rule(),
                  _Row(
                    icon: FmwIcons.rupee,
                    title: l.compMeTitle,
                    subtitle: owedTotal > 0 ? l.cardOwe(owedTotal) : null,
                    note: cancelsLate ? l.compRecordLine : null,
                    onTap: () => context.push(Routes.owed),
                  ),
                  const _Rule(),
                ],
                if (seeker) ...[
                  _Row(icon: FmwIcons.safety, title: l.reliabTitle, onTap: () => context.push(Routes.myReliability)),
                  const _Rule(),
                ],
                _Row(icon: FmwIcons.star, title: l.meRatings, onTap: () => context.push(Routes.myRatings)),
                const _Rule(),
                _Row(icon: FmwIcons.me, title: l.meProfile, onTap: later),
                const _Rule(),
                _Row(icon: FmwIcons.safety, title: l.meSafety, onTap: () => context.push(Routes.safety)),
                const _Rule(),
                _Row(icon: FmwIcons.help, title: l.meHelp, onTap: later),
                const _Rule(),
                if (ref.watch(blocksOnProvider)) ...[
                  _Row(icon: FmwIcons.lock, title: l.meBlocked, onTap: () => context.push(Routes.blockedPeople)),
                  const _Rule(),
                ],
                _Row(icon: FmwIcons.settings, title: l.meSettings, onTap: () => context.push(Routes.alertSettings)),
                const _Rule(),
                _Row(icon: FmwIcons.help, title: l.legalTermsTitle, onTap: () => context.push(Routes.legalTerms)),
                const _Rule(),
                _Row(icon: FmwIcons.lock, title: l.legalPrivacyTitle, onTap: () => context.push(Routes.legalPrivacy)),
                const _Rule(),
                _Row(icon: FmwIcons.warning, title: l.delRow, danger: true, onTap: () => context.push(Routes.deleteAccount)),
                if (kDebugMode) ...[
                  const _Rule(),
                  _Row(icon: FmwIcons.gallery, title: l.meGallery, onTap: () => context.push(Routes.gallery)),
                ],
              ],
            ),
          ),
          const SizedBox(height: FmwSpacing.s4),
          FmwButton(label: l.meLogout, kind: FmwButtonKind.text, icon: FmwIcons.logout, onPressed: logout),
        ],
      ),
    );
  }
}

/// Settings row (5.15): flat, 56 dp minimum, 24 dp leading icon in ink2.
class _Row extends StatelessWidget {
  const _Row({required this.icon, required this.title, required this.onTap, this.subtitle, this.note, this.danger = false});
  final IconData icon;
  final String title;
  final String? subtitle;
  final String? note;
  final bool danger;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: [title, ?subtitle, ?note].join(', '),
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
                Icon(icon, size: FmwSizes.icon, color: danger ? FmwColors.danger : FmwColors.ink2),
                const SizedBox(width: FmwSpacing.s4),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: danger ? FmwType.body.copyWith(color: FmwColors.danger) : FmwType.body),
                      if (subtitle != null) Text(subtitle!, style: FmwType.secondaryStrong),
                      if (note != null) Text(note!, style: FmwType.secondary),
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
}

class _Rule extends StatelessWidget {
  const _Rule();

  @override
  Widget build(BuildContext context) => const Padding(padding: EdgeInsets.only(left: 56), child: Divider(height: 1));
}
