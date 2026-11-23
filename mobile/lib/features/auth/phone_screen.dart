import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/session.dart';
import '../../core/safe_report.dart';
import '../../core/tokens.dart';
import '../../core/typography.dart';
import '../../data/identity/api_error.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/fmw_text_field.dart';
import '../../widgets/onboarding_scaffold.dart';
import 'error_text.dart';
import 'phone_rules.dart';

/// S03 Phone entry. The +91 part is fixed; the field takes 10 digits.
class PhoneScreen extends ConsumerStatefulWidget {
  const PhoneScreen({super.key});

  @override
  ConsumerState<PhoneScreen> createState() => _PhoneScreenState();
}

class _PhoneScreenState extends ConsumerState<PhoneScreen> {
  late final TextEditingController _controller = TextEditingController(text: ref.read(loginFlowProvider).phone10 ?? '');
  bool _sending = false;
  ApiError? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String raw) {
    final d = normalisePhone(raw);
    if (d != raw) {
      _controller.value = TextEditingValue(text: d, selection: TextSelection.collapsed(offset: d.length));
    }
    setState(() => _error = null);
  }

  Future<void> _send() async {
    final digits = _controller.text;
    setState(() {
      _sending = true;
      _error = null;
    });
    final flow = ref.read(loginFlowProvider.notifier);
    final reporter = ref.read(crashReporterProvider);
    try {
      await flow.requestCode(digits);
      if (mounted) context.push(Routes.code);
    } on ApiError catch (e, s) {
      if (e.code == ApiErrorCode.server || e.code == ApiErrorCode.unknown) {
        reportCaught(reporter, e, s, source: 'phone');
      }
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  String? _serverMessage(AppLocalizations l) {
    final e = _error;
    if (e == null) return null;
    switch (e.code) {
      case ApiErrorCode.otpRateLimited:
        final wait = e.retryAfter ?? const Duration(minutes: 1);
        final t = timeLeftText(l, wait);
        return wait <= resendWait ? l.phoneErrWait(t) : l.phoneErrLimit(t);
      case ApiErrorCode.otpSmsFailed:
        return l.phoneErrSms;
      default:
        return errorMessage(l, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final digits = _controller.text;
    final check = checkPhone(digits);
    final fieldError = switch (check) {
      PhoneCheck.badStart => l.phoneErrStart,
      PhoneCheck.tooLong => l.phoneErrLong,
      _ => null,
    };
    return OnboardingScaffold(
      title: l.phoneTitle,
      onBack: () => context.pop(),
      primaryLabel: _sending ? l.phoneSending : l.phoneCta,
      onPrimary: check == PhoneCheck.ok ? _send : null,
      loading: _sending,
      errorMessage: _serverMessage(l),
      children: [
        Text(l.phoneBody, style: FmwType.body),
        const SizedBox(height: FmwSpacing.s6),
        Semantics(
          label: l.phoneSemantics,
          container: true,
          child: FmwTextField(
            label: l.phoneLabel,
            controller: _controller,
            prefixText: '+91',
            digitsOnly: true,
            plainText: true,
            textInputAction: TextInputAction.done,
            autofocus: true,
            enabled: !_sending,
            helper: l.phoneHelper,
            error: fieldError,
            onChanged: _onChanged,
          ),
        ),
      ],
    );
  }
}
