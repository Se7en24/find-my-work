import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/session.dart';
import '../../core/app_config.dart';
import '../../core/safe_report.dart';
import '../../core/tokens.dart';
import '../../core/typography.dart';
import '../../data/identity/api_error.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/fmw_button.dart';
import '../../widgets/fmw_check_row.dart';
import '../../widgets/leave_dialog.dart';
import '../../widgets/onboarding_scaffold.dart';
import '../auth/error_text.dart';

/// S17 Terms and Privacy. Two separate tick boxes, never pre-ticked. A
/// returning user whose accepted version is old sees the "updated" variant.
class ConsentScreen extends ConsumerStatefulWidget {
  const ConsentScreen({super.key});

  @override
  ConsumerState<ConsentScreen> createState() => _ConsentScreenState();
}

class _ConsentScreenState extends ConsumerState<ConsentScreen> {
  bool _terms = false;
  bool _privacy = false;
  bool _declined = false;
  bool _saving = false;
  String? _error;

  Future<void> _leave() async {
    final l = AppLocalizations.of(context);
    final go = await showFmwConfirm(
      context,
      title: l.onboardingLeaveTitle,
      body: l.onboardingLeaveBody,
      stayLabel: l.onboardingLeaveStay,
      goLabel: l.onboardingLeaveGo,
    );
    if (go && mounted) await ref.read(sessionProvider.notifier).logout();
  }

  Future<void> _agree() async {
    final me = ref.read(sessionProvider).me;
    final l = AppLocalizations.of(context);
    if (me == null) return;
    final t = me.termsToAccept?.termsVersion ?? me.termsVersion;
    final p = me.termsToAccept?.privacyVersion ?? me.privacyVersion;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(identityApiProvider).acceptTerms(termsVersion: t, privacyVersion: p);
      await ref.read(sessionProvider.notifier).refresh();
    } on ApiError catch (e, s) {
      if (e.code == ApiErrorCode.server || e.code == ApiErrorCode.unknown) {
        reportCaught(ref.read(crashReporterProvider), e, s, source: 'consent');
      }
      if (e.code == ApiErrorCode.versionMismatch) {
        _terms = false;
        _privacy = false;
        try {
          await ref.read(sessionProvider.notifier).refresh();
        } on ApiError {
          // the message below still tells the user what to do
        }
      }
      if (mounted) setState(() => _error = errorMessage(l, e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final me = ref.watch(sessionProvider.select((s) => s.me));
    final update = me?.activeMode != null;
    final tv = me?.termsToAccept?.termsVersion ?? me?.termsVersion ?? '';
    final pv = me?.termsToAccept?.privacyVersion ?? me?.privacyVersion ?? '';

    if (_declined) {
      return OnboardingScaffold(
        title: l.consentDeclinedTitle,
        onSystemBack: () => setState(() => _declined = false),
        primaryLabel: l.consentDeclinedBack,
        onPrimary: () => setState(() => _declined = false),
        extraActions: [
          const SizedBox(height: FmwSpacing.s2),
          FmwButton(
            label: l.meLogout,
            kind: FmwButtonKind.text,
            onPressed: () => ref.read(sessionProvider.notifier).logout(),
          ),
        ],
        children: [Text(l.consentDeclinedBody)],
      );
    }

    final both = _terms && _privacy;
    return OnboardingScaffold(
      title: update ? l.consentUpdatedTitle : l.consentTitle,
      onSystemBack: _leave,
      primaryLabel: l.consentCta,
      onPrimary: both && !_saving ? _agree : null,
      loading: _saving,
      disabledReason: l.consentTickBoth,
      errorMessage: _error,
      extraActions: [
        const SizedBox(height: FmwSpacing.s1),
        FmwButton(
          label: l.consentDecline,
          kind: FmwButtonKind.text,
          onPressed: _saving ? null : () => setState(() => _declined = true),
        ),
      ],
      children: [
        if (update)
          Text(l.consentUpdatedBody, style: FmwType.body)
        else ...[
          Text(l.consentIntro(AppConfig.appName), style: FmwType.body),
          const SizedBox(height: FmwSpacing.s3),
          _Point(l.consentPoint1),
          _Point(l.consentPoint2),
          _Point(l.consentPoint3),
        ],
        const SizedBox(height: FmwSpacing.s4),
        FmwCheckRow(
          label: l.consentTermsCheck,
          detail: l.consentVersion(tv),
          checked: _terms,
          onChanged: (v) => setState(() => _terms = v),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: FmwButton(
            label: l.consentReadTerms,
            kind: FmwButtonKind.text,
            expand: false,
            onPressed: () => context.push(Routes.legalTerms),
          ),
        ),
        FmwCheckRow(
          label: l.consentPrivacyCheck,
          detail: l.consentVersion(pv),
          checked: _privacy,
          onChanged: (v) => setState(() => _privacy = v),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: FmwButton(
            label: l.consentReadPrivacy,
            kind: FmwButtonKind.text,
            expand: false,
            onPressed: () => context.push(Routes.legalPrivacy),
          ),
        ),
      ],
    );
  }
}

class _Point extends StatelessWidget {
  const _Point(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: FmwSpacing.s1),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('• '),
        Expanded(child: Text(text, style: FmwType.body)),
      ],
    ),
  );
}
