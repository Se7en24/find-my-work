import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../core/icons.dart';
import '../../core/mode.dart';
import '../../core/theme.dart';
import '../../core/tokens.dart';
import '../../core/typography.dart';
import '../../data/mock_data.dart';
import '../../data/models.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/alert_row.dart';
import '../../widgets/applicant_card.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/fmw_bottom_bar.dart';
import '../../widgets/fmw_button.dart';
import '../../widgets/fmw_chip.dart';
import '../../widgets/fmw_mark.dart';
import '../../widgets/fmw_sheet.dart';
import '../../widgets/fmw_snackbar.dart';
import '../../widgets/fmw_stepper.dart';
import '../../widgets/fmw_text_field.dart';
import '../../widgets/fmw_top_bar.dart';
import '../../widgets/job_card.dart';
import '../../widgets/money_text.dart';
import '../../widgets/otp_field.dart';
import '../../widgets/screen_frame.dart';
import '../../widgets/skeleton.dart';
import '../../widgets/status_pill.dart';
import '../../widgets/when_text.dart';

/// Debug-only component gallery: every design-system component and state in
/// one scroll, under both mode colourways where the accent matters. Pressed
/// and focused states are interactive (press and hold, or Tab with a keyboard).
class ComponentGalleryScreen extends ConsumerWidget {
  const ComponentGalleryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final now = ref.watch(nowProvider);
    final jobs = MockData.jobs(now);

    return Scaffold(
      body: ScreenFrame(
        topBar: FmwTopBar.title(title: l.galleryTitle, onBack: () => context.pop()),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(FmwSizes.screenMargin, 0, FmwSizes.screenMargin, FmwSpacing.s8),
          children: [
            Text(l.galleryIntro, style: FmwType.secondary),

            _Section(
              title: l.galleryButtons,
              child: _Both(
                builder: (context, mode) => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FmwButton(label: l.galleryPrimary, onPressed: () {}),
                    _gap,
                    FmwButton(label: l.galleryDisabled, onPressed: null, disabledReason: l.galleryDisabledReason),
                    _gap,
                    FmwButton(label: l.galleryLoading, onPressed: () {}, loading: true),
                    _gap,
                    FmwButton(label: l.gallerySerious, onPressed: () {}, serious: true),
                    _gap,
                    FmwButton(label: l.gallerySecondary, kind: FmwButtonKind.secondary, onPressed: () {}),
                    _gap,
                    FmwButton(label: l.galleryDisabled, kind: FmwButtonKind.secondary, onPressed: null),
                    _gap,
                    Row(
                      children: [
                        FmwButton(label: l.galleryText, kind: FmwButtonKind.text, expand: false, onPressed: () {}),
                        FmwButton(label: l.galleryDisabled, kind: FmwButtonKind.text, expand: false, onPressed: null),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            _Section(
              title: l.galleryChips,
              child: _Both(
                builder: (context, mode) => Wrap(
                  spacing: FmwSpacing.s2,
                  children: [
                    FmwFilterChip(label: l.galleryDefault, selected: false, onSelected: (_) {}),
                    FmwFilterChip(label: l.gallerySelected, selected: true, onSelected: (_) {}),
                    FmwFilterChip(label: l.galleryDisabled, selected: false, onSelected: null),
                    FmwFilterChip(
                      label: l.categoryCatering,
                      icon: FmwIcons.forCategory(JobCategory.catering),
                      selected: false,
                      onSelected: (_) {},
                    ),
                  ],
                ),
              ),
            ),

            _Section(
              title: l.galleryStatusPills,
              child: Wrap(
                spacing: FmwSpacing.s3,
                runSpacing: FmwSpacing.s3,
                children: [
                  StatusPill(status: PillStatus.pending, label: l.statusPending),
                  StatusPill(status: PillStatus.confirmed, label: l.statusConfirmed),
                  StatusPill(status: PillStatus.standby, label: l.statusStandby(1)),
                  StatusPill(status: PillStatus.waiting, label: l.statusWaiting),
                  StatusPill(status: PillStatus.done, label: l.statusDone),
                  StatusPill(status: PillStatus.closed, label: l.statusClosed),
                  StatusPill(status: PillStatus.fresh, label: l.statusNew),
                  StatusPill(status: PillStatus.lowReliability, label: l.statusLowReliability),
                  StatusPill(status: PillStatus.owed, label: l.statusOwed(200)),
                  StatusPill(status: PillStatus.received, label: l.statusReceived),
                ],
              ),
            ),

            _Section(
              title: l.galleryJobCards,
              child: Column(
                children: [
                  JobCard(job: jobs[0], now: now),
                  _gap,
                  JobCard(job: jobs[3], now: now),
                  _gap,
                  JobCard(job: jobs[2], now: now, greyedReason: l.galleryGreyedReason),
                  _gap,
                  const SkeletonScope(child: SkeletonJobCard()),
                ],
              ),
            ),

            _Section(
              title: l.galleryApplicantCard,
              child: Column(
                children: [
                  ApplicantCard(applicant: MockData.applicants[0], onAccept: () {}, onReject: () {}),
                  _gap,
                  ApplicantCard(
                    applicant: MockData.applicants[2],
                    acceptDisabledReason: l.galleryAcceptDisabled,
                    onReject: () {},
                  ),
                ],
              ),
            ),

            _Section(
              title: l.galleryTextFields,
              child: Column(
                children: [
                  FmwTextField(label: l.galleryDefault, hint: l.galleryHint, helper: l.galleryHelper),
                  _gap,
                  FmwTextField(
                    label: l.galleryError,
                    error: l.galleryErrorMessage,
                    controller: TextEditingController(text: '12'),
                  ),
                  _gap,
                  FmwTextField(
                    label: l.galleryDisabled,
                    enabled: false,
                    controller: TextEditingController(text: '800'),
                  ),
                  _gap,
                  FmwTextField(label: l.galleryLoading, loading: true),
                  _gap,
                  FmwTextField(label: l.postPay, prefixText: l.moneyRs, digitsOnly: true, large: true),
                ],
              ),
            ),

            _Section(
              title: l.galleryOtp,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const OtpField(),
                  _gap,
                  const OtpField(hasError: true),
                  const SizedBox(height: FmwSpacing.s2),
                  OtpErrorMessage(message: l.otpError),
                  _gap,
                  const OtpField(enabled: false),
                ],
              ),
            ),

            _Section(title: l.galleryStepper, child: const _StepperDemo()),

            _Section(
              title: l.galleryMoneyTime,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  MoneyText(amount: 800, period: l.payPerDay, semanticPeriod: l.payPerDaySpoken),
                  _gap,
                  MoneyText(amount: 12500, style: FmwType.displayPay),
                  _gap,
                  const MoneyText(amount: 200, color: FmwColors.warning),
                  _gap,
                  WhenText(start: jobs[0].start, end: jobs[0].end, now: now),
                  _gap,
                  WhenText(start: jobs[1].start, end: jobs[1].end, now: now, showIcon: false),
                  _gap,
                  const RatingText(rating: 4.6, count: 23),
                ],
              ),
            ),

            _Section(
              title: l.galleryNav,
              child: Column(
                children: [_Both(builder: (context, mode) => _NavDemo(mode: mode))],
              ),
            ),

            _Section(
              title: l.galleryTopBars,
              child: Column(
                children: [
                  FmwTopBar.home(mode: AppMode.seeker, onModeTap: () {}, area: l.galleryArea, onBellTap: () {}),
                  FmwTopBar.home(mode: AppMode.employer, onModeTap: () {}, area: l.galleryArea, onBellTap: () {}),
                  FmwTopBar.title(title: l.navPost, onBack: () {}),
                ],
              ),
            ),

            _Section(
              title: l.gallerySheetsSnacks,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FmwButton(
                    label: l.galleryOpenSheet,
                    kind: FmwButtonKind.secondary,
                    onPressed: () => showFmwSheet<void>(
                      context: context,
                      title: l.gallerySheetTitle,
                      builder: (_) => Text(l.gallerySheetBody, style: FmwType.body),
                      actions: [
                        FmwButton(
                          label: l.gallerySheetAction,
                          serious: true,
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                        const FmwSheetClose(),
                      ],
                    ),
                  ),
                  _gap,
                  FmwButton(
                    label: l.galleryShowSnack,
                    kind: FmwButtonKind.secondary,
                    onPressed: () =>
                        showFmwSnack(context, l.gallerySnackMessage, actionLabel: l.snackUndo, onAction: () {}),
                  ),
                ],
              ),
            ),

            _Section(
              title: l.galleryAlertRows,
              child: Column(children: [for (final a in MockData.alerts(now)) AlertRow(item: a)]),
            ),

            _Section(
              title: l.galleryEmptyState,
              child: _Both(
                builder: (context, mode) => SizedBox(
                  height: 360,
                  child: EmptyState(
                    title: l.emptyMyJobsTitle,
                    body: l.emptyMyJobsBody,
                    actionLabel: l.emptyMyJobsAction,
                    onAction: () {},
                  ),
                ),
              ),
            ),

            _Section(
              title: l.gallerySkeleton,
              child: const SkeletonScope(
                child: Column(
                  children: [
                    SkeletonJobCard(),
                    SizedBox(height: FmwSpacing.s3),
                    SkeletonJobCard(),
                  ],
                ),
              ),
            ),

            _Section(
              title: l.galleryMark,
              child: const Row(
                children: [
                  FmwMark(size: 96),
                  SizedBox(width: FmwSpacing.s4),
                  FmwMark(size: 48),
                  SizedBox(width: FmwSpacing.s4),
                  FmwMark(size: 24),
                ],
              ),
            ),

            _Section(
              title: l.galleryType,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l.galleryTypeSample, style: FmwType.displayPay),
                  Text(l.galleryTypeSample, style: FmwType.title1),
                  Text(l.galleryTypeSample, style: FmwType.title2),
                  Text(l.galleryTypeSample, style: FmwType.title3),
                  Text(l.galleryTypeSample, style: FmwType.body),
                  Text(l.galleryTypeSample, style: FmwType.bodyStrong),
                  Text(l.galleryTypeSample, style: FmwType.secondary),
                  Text(l.galleryTypeSample, style: FmwType.caption),
                  Text(l.galleryTypeDigits, style: FmwType.payCard),
                  Text(l.galleryTypeDigits, style: FmwType.otp),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

const SizedBox _gap = SizedBox(height: FmwSpacing.s3);

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child});
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: FmwSpacing.s6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(header: true, child: Text(title, style: FmwType.title2)),
          const SizedBox(height: FmwSpacing.s3),
          child,
        ],
      ),
    );
  }
}

/// Renders [builder] twice, under the seeker and employer colourways.
class _Both extends StatelessWidget {
  const _Both({required this.builder});
  final Widget Function(BuildContext context, AppMode mode) builder;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final mode in AppMode.values) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: FmwSpacing.s2),
            child: Text(
              mode == AppMode.seeker ? l.modeSeeker : l.modeEmployer,
              style: FmwType.overline.copyWith(color: FmwColors.ink2),
            ),
          ),
          Theme(
            data: buildFmwTheme(mode),
            child: Builder(builder: (context) => builder(context, mode)),
          ),
          const SizedBox(height: FmwSpacing.s4),
        ],
      ],
    );
  }
}

class _StepperDemo extends StatefulWidget {
  const _StepperDemo();

  @override
  State<_StepperDemo> createState() => _StepperDemoState();
}

class _StepperDemoState extends State<_StepperDemo> {
  int _a = 3;
  int _b = 5;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Column(
      children: [
        FmwStepper(label: l.postWorkersNeeded, value: _a, min: 1, onChanged: (v) => setState(() => _a = v)),
        FmwStepper(
          label: l.galleryStepperAtCap,
          value: _b,
          canIncrease: _b < 5,
          onChanged: (v) => setState(() => _b = v),
        ),
      ],
    );
  }
}

class _NavDemo extends StatelessWidget {
  const _NavDemo({required this.mode});
  final AppMode mode;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final seeker = mode == AppMode.seeker;
    return ClipRect(
      child: FmwBottomBar(
        currentIndex: 0,
        raisedIndex: seeker ? null : 1,
        onTap: (_) {},
        items: seeker
            ? [
                FmwNavItem(icon: FmwIcons.jobs, label: l.navJobs),
                FmwNavItem(icon: FmwIcons.myJobs, label: l.navMyJobs),
                FmwNavItem(
                  icon: FmwIcons.alerts,
                  label: l.navAlerts,
                  badgeCount: 3,
                  badgeSemantics: l.alertsBadgeSemantics(3),
                ),
                FmwNavItem(icon: FmwIcons.me, label: l.navMe),
              ]
            : [
                FmwNavItem(icon: FmwIcons.myJobs, label: l.navMyPosts),
                FmwNavItem(icon: FmwIcons.plus, label: l.navPost),
                FmwNavItem(icon: FmwIcons.alerts, label: l.navAlerts),
                FmwNavItem(icon: FmwIcons.me, label: l.navMe),
              ],
      ),
    );
  }
}
