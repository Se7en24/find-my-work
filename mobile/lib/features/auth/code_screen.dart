import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/session.dart';
import '../../core/icons.dart';
import '../../core/safe_report.dart';
import '../../core/tokens.dart';
import '../../core/typography.dart';
import '../../data/identity/api_error.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/fmw_button.dart';
import '../../widgets/fmw_sheet.dart';
import '../../widgets/onboarding_scaffold.dart';
import '../../widgets/otp_field.dart';
import 'error_text.dart';
import 'phone_rules.dart';

enum _Stage { typing, checking, success, wrong, locked, serverError, offline }

/// S04 Code entry. Timing is kept as end timestamps (in [LoginState]), so the
/// screen is right after the app goes to the background and comes back.
class CodeScreen extends ConsumerStatefulWidget {
  const CodeScreen({super.key});

  @override
  ConsumerState<CodeScreen> createState() => _CodeScreenState();
}

class _CodeScreenState extends ConsumerState<CodeScreen> with SingleTickerProviderStateMixin {
  final TextEditingController _code = TextEditingController();
  late final AnimationController _shake = AnimationController(vsync: this, duration: const Duration(milliseconds: 240));
  Timer? _tick;
  _Stage _stage = _Stage.typing;
  bool _resending = false;
  bool _justResent = false;
  ApiError? _resendError;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
    _code.addListener(_onText);
  }

  @override
  void dispose() {
    _tick?.cancel();
    _shake.dispose();
    _code.removeListener(_onText);
    _code.dispose();
    super.dispose();
  }

  DateTime _now() => ref.read(clockProvider)();

  void _onText() {
    // Typing clears the error and the "new code sent" line.
    if (_stage == _Stage.wrong || _stage == _Stage.serverError || _stage == _Stage.offline) {
      setState(() => _stage = _Stage.typing);
    }
    if (_justResent && _code.text.isNotEmpty) setState(() => _justResent = false);
  }

  Future<void> _verify() async {
    if (_code.text.length != 6 || _stage == _Stage.checking || _stage == _Stage.success) return;
    final flow = ref.read(loginFlowProvider.notifier);
    setState(() {
      _stage = _Stage.checking;
      _resendError = null;
    });
    try {
      final outcome = await flow.verify(_code.text);
      if (!mounted) return;
      switch (outcome) {
        case VerifyOutcome.success:
          setState(() => _stage = _Stage.success);
          unawaited(HapticFeedback.lightImpact());
          final reduce = MediaQuery.disableAnimationsOf(context);
          if (!reduce) await Future<void>.delayed(const Duration(milliseconds: 440));
          if (!mounted) return;
          await ref.read(sessionProvider.notifier).afterCodeAccepted();
        case VerifyOutcome.wrong:
          _code.clear();
          setState(() => _stage = _Stage.wrong);
          if (!MediaQuery.disableAnimationsOf(context)) unawaited(_shake.forward(from: 0));
        case VerifyOutcome.expired:
          _code.clear();
          setState(() => _stage = _Stage.typing);
        case VerifyOutcome.locked:
          _code.clear();
          setState(() => _stage = _Stage.locked);
      }
    } on ApiError catch (e, s) {
      if (!mounted) return;
      if (e.code != ApiErrorCode.network) reportCaught(ref.read(crashReporterProvider), e, s, source: 'code');
      setState(() => _stage = e.code == ApiErrorCode.network ? _Stage.offline : _Stage.serverError);
    }
  }

  Future<void> _resend() async {
    final phone = ref.read(loginFlowProvider).phone10;
    if (phone == null) return;
    setState(() {
      _resending = true;
      _resendError = null;
    });
    try {
      await ref.read(loginFlowProvider.notifier).requestCode(phone);
      if (!mounted) return;
      _code.clear();
      setState(() {
        _stage = _Stage.typing;
        _justResent = true;
      });
    } on ApiError catch (e) {
      if (mounted) setState(() => _resendError = e);
    } finally {
      if (mounted) setState(() => _resending = false);
    }
  }

  void _showHelp(String phone) {
    final l = AppLocalizations.of(context);
    showFmwSheet<void>(
      context: context,
      title: l.otpNotReceived,
      builder: (_) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l.otpHelpCheck(phone), style: FmwType.body),
          const SizedBox(height: FmwSpacing.s3),
          Text(l.otpHelpWait, style: FmwType.body),
          const SizedBox(height: FmwSpacing.s3),
          Text(l.otpHelpLater, style: FmwType.body),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final login = ref.watch(loginFlowProvider);
    final phone10 = login.phone10;
    if (phone10 == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) context.go(Routes.phone);
      });
      return const SizedBox.shrink();
    }
    final now = _now();
    final phone = formatPhone(phone10);
    final locked = login.lockedUntil != null && login.lockedUntil!.isAfter(now);
    final sent = login.sentAt;
    final expired = !locked && sent != null && now.difference(sent) >= codeLifetime;
    final resendLeft = login.resendAt == null ? Duration.zero : login.resendAt!.difference(now);
    final canResend = !locked && resendLeft <= Duration.zero;
    final showNotReceived = !locked && sent != null && now.difference(sent) >= const Duration(seconds: 30);

    final stage = locked && _stage != _Stage.checking && _stage != _Stage.success ? _Stage.locked : _stage;
    final fieldEnabled = !locked && !expired && stage != _Stage.checking && stage != _Stage.success;

    String? status;
    IconData? statusIcon;
    var statusIsError = true;
    if (stage == _Stage.checking) {
      status = l.otpChecking;
      statusIsError = false;
    } else if (stage == _Stage.success) {
      status = l.otpVerified;
      statusIsError = false;
    } else if (stage == _Stage.locked) {
      status = l.otpLocked(timeLeftText(l, login.lockedUntil!.difference(now)));
    } else if (expired) {
      status = l.otpExpired;
    } else if (stage == _Stage.wrong) {
      status = '${l.otpError} ${l.otpTriesLeft(maxWrongCodes - login.wrongTries)}';
    } else if (stage == _Stage.offline) {
      status = l.otpOffline;
    } else if (stage == _Stage.serverError) {
      status = l.otpServerError;
    } else if (_justResent) {
      status = l.otpResent;
      statusIsError = false;
    }
    statusIcon = statusIsError ? FmwIcons.error : null;

    String? resendMessage;
    final re = _resendError;
    if (re != null) {
      resendMessage = re.code == ApiErrorCode.otpRateLimited
          ? l.phoneErrLimit(timeLeftText(l, re.retryAfter ?? const Duration(minutes: 1)))
          : errorMessage(l, re, context: ErrorContext.code);
    }

    final reduce = MediaQuery.disableAnimationsOf(context);
    return OnboardingScaffold(
      title: l.otpTitle,
      onBack: () {
        ref.read(loginFlowProvider.notifier).changeNumber();
        context.pop();
      },
      primaryLabel: l.otpVerify,
      onPrimary: _code.text.length == 6 && fieldEnabled ? _verify : null,
      loading: stage == _Stage.checking,
      children: [
        Text(l.otpSentTo(phone), style: FmwType.body),
        Align(
          alignment: Alignment.centerLeft,
          child: FmwButton(
            label: l.otpWrongNumber,
            kind: FmwButtonKind.text,
            expand: false,
            onPressed: () {
              ref.read(loginFlowProvider.notifier).changeNumber();
              context.pop();
            },
          ),
        ),
        const SizedBox(height: FmwSpacing.s4),
        AnimatedBuilder(
          animation: _shake,
          builder: (context, child) {
            // Two short shakes, 6 dp, 240 ms in total. None with reduce-motion.
            final dx = reduce ? 0.0 : 6 * _sine(_shake.value);
            return Transform.translate(offset: Offset(dx, 0), child: child);
          },
          child: Align(
            alignment: Alignment.centerLeft,
            child: OtpField(
              controller: _code,
              autofocus: true,
              enabled: fieldEnabled,
              hasError: stage == _Stage.wrong,
              success: stage == _Stage.success,
              onCompleted: (_) => _verify(),
            ),
          ),
        ),
        const SizedBox(height: FmwSpacing.s3),
        if (status != null)
          Semantics(
            liveRegion: true,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (statusIcon != null) ...[
                  const Icon(FmwIcons.error, size: 16, color: FmwColors.danger),
                  const SizedBox(width: FmwSpacing.s1),
                ],
                Expanded(
                  child: Text(
                    status,
                    style: FmwType.secondary.copyWith(color: statusIsError ? FmwColors.danger : FmwColors.muted),
                  ),
                ),
              ],
            ),
          ),
        if (resendMessage != null) ...[
          const SizedBox(height: FmwSpacing.s2),
          Text(resendMessage, style: FmwType.secondary.copyWith(color: FmwColors.danger)),
        ],
        const SizedBox(height: FmwSpacing.s4),
        if (!locked)
          canResend
              ? Semantics(
                  liveRegion: true,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: FmwButton(
                      label: l.otpResend,
                      kind: FmwButtonKind.text,
                      expand: false,
                      loading: _resending,
                      onPressed: _resend,
                    ),
                  ),
                )
              : Semantics(
                  label: l.otpResendA11yStart,
                  excludeSemantics: true,
                  child: Text(l.otpResendIn(timeLeftText(l, resendLeft)), style: FmwType.secondary),
                ),
        if (showNotReceived)
          Align(
            alignment: Alignment.centerLeft,
            child: FmwButton(
              label: l.otpNotReceived,
              kind: FmwButtonKind.text,
              expand: false,
              onPressed: () => _showHelp(phone),
            ),
          ),
      ],
    );
  }

  /// Two full sine cycles over 0..1.
  double _sine(double t) => t == 0 || t == 1 ? 0 : (t < 0.5 ? 1 : -1) * (1 - ((t * 4) % 2 - 1).abs());
}
