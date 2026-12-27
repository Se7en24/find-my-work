import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../app/account_providers.dart';
import '../../app/router.dart';
import '../../app/session.dart';
import '../../core/icons.dart';
import '../../core/safe_report.dart';
import '../../core/tokens.dart';
import '../../core/typography.dart';
import '../../data/account/account_api.dart';
import '../../data/identity/api_error.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/fmw_button.dart';
import '../../widgets/fmw_sheet.dart';
import '../../widgets/onboarding_scaffold.dart';
import '../../widgets/otp_field.dart';
import '../../widgets/status_banner.dart';
import '../work/work_common.dart';

/// Wrong codes before the step locks, and how long it stays locked (UX 6.4).
const int deleteMaxWrongCodes = 5;
const Duration deleteLockLength = Duration(minutes: 10);
const Duration deleteResendWait = Duration(seconds: 30);

/// The code the server accepts is under 5 minutes old (`assert_fresh_otp(300)`).
const Duration deleteCodeLifetime = Duration(minutes: 5);

enum _Step { what, code }

/// S15 Delete account: what will happen, a fresh phone code, then one last confirm. The server checks the code
/// from the login token (it must be under 5 minutes old), so the screen only has to get a new login from the
/// code. Nothing here is kept after the screen closes.
class DeleteAccountScreen extends ConsumerStatefulWidget {
  const DeleteAccountScreen({super.key});

  @override
  ConsumerState<DeleteAccountScreen> createState() => _DeleteAccountScreenState();
}

class _DeleteAccountScreenState extends ConsumerState<DeleteAccountScreen> {
  _Step _step = _Step.what;
  DeletionPreview? _preview;
  ApiError? _loadError;
  bool _loading = true;
  bool _busy = false;
  String? _error;
  bool _verified = false;
  int _wrong = 0;

  /// A new key makes a fresh code field that takes the focus again (the field is switched off while a code is checked).
  int _fieldKey = 0;
  DateTime? _sentAt;
  DateTime? _lockedUntil;
  final TextEditingController _code = TextEditingController();
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      // Only while the "send a new code" countdown runs, so the screen can settle.
      final sent = _sentAt;
      if (mounted && _step == _Step.code && sent != null && _now().difference(sent) < deleteResendWait + const Duration(seconds: 2)) {
        setState(() {});
      }
    });
    unawaited(_load());
  }

  @override
  void dispose() {
    _tick?.cancel();
    _code.dispose();
    super.dispose();
  }

  DateTime _now() => ref.read(clockProvider)();

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
      _step = _Step.what;
      _verified = false;
    });
    try {
      final p = await ref.read(accountApiProvider).preview();
      if (!mounted) return;
      setState(() {
        _preview = p;
        _loading = false;
      });
    } on ApiError catch (e, s) {
      if (!mounted) return;
      if (e.code != ApiErrorCode.network) reportCaught(ref.read(crashReporterProvider), e, s, source: 'delete');
      setState(() {
        _loadError = e;
        _loading = false;
      });
    }
  }

  String _failText(AppLocalizations l, ApiError e) => switch (e.code) {
    ApiErrorCode.network => l.commonNoInternetKept,
    ApiErrorCode.rateLimited || ApiErrorCode.otpRateLimited => l.errRateLimited,
    _ => l.commonServerError,
  };

  Future<void> _guarded(Future<void> Function() body) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await body();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Step 1 to 2: a new code goes to the number on the account.
  Future<void> _continue() => _guarded(() async {
    final l = AppLocalizations.of(context);
    final phone = ref.read(authRepositoryProvider).ownPhone;
    if (phone == null) {
      setState(() => _error = l.commonServerError);
      return;
    }
    try {
      await ref.read(authRepositoryProvider).requestCode(phone);
      if (!mounted) return;
      _code.clear();
      setState(() {
        _step = _Step.code;
        _sentAt = _now();
        _wrong = 0;
        _verified = false;
      });
    } on ApiError catch (e) {
      if (mounted) setState(() => _error = _failText(l, e));
    }
  });

  Future<void> _resend() => _guarded(() async {
    final l = AppLocalizations.of(context);
    final phone = ref.read(authRepositoryProvider).ownPhone;
    if (phone == null) return;
    try {
      await ref.read(authRepositoryProvider).requestCode(phone);
      if (!mounted) return;
      _code.clear();
      setState(() {
        _sentAt = _now();
        _wrong = 0;
        _fieldKey++;
      });
    } on ApiError catch (e) {
      if (mounted) setState(() => _error = _failText(l, e));
    }
  });

  bool get _locked => _lockedUntil != null && _lockedUntil!.isAfter(_now());

  Future<void> _check(String code) async {
    if (code.length != 6 || _busy || _locked) return;
    await _guarded(() async {
      final l = AppLocalizations.of(context);
      final phone = ref.read(authRepositoryProvider).ownPhone;
      if (phone == null) return;
      try {
        await ref.read(authRepositoryProvider).verifyCode(phone, code);
        if (!mounted) return;
        setState(() => _verified = true);
      } on ApiError catch (e) {
        if (!mounted) return;
        if (e.code != ApiErrorCode.otpInvalid) {
          setState(() => _error = _failText(l, e));
          return;
        }
        _code.clear();
        _fieldKey++;
        final sent = _sentAt;
        if (sent != null && _now().difference(sent) >= deleteCodeLifetime) {
          setState(() => _error = l.delErrExpired);
          return;
        }
        _wrong += 1;
        if (_wrong >= deleteMaxWrongCodes) {
          setState(() {
            _lockedUntil = _now().add(deleteLockLength);
            _error = l.delErrLocked;
          });
        } else {
          setState(() => _error = l.delErrCode);
        }
      }
    });
    // The last question opens after the spinner has stopped.
    if (mounted && _verified) await _confirm();
  }

  /// Step 3: the last question. The destructive button says what it does; no typing "DELETE".
  Future<void> _confirm() async {
    final l = AppLocalizations.of(context);
    final purge = _now().add(Duration(days: _preview?.graceDays ?? 7));
    final go = await showFmwSheet<bool>(
      context: context,
      title: l.delConfirmTitle,
      builder: (_) => Text(l.delConfirmBody(_date(purge)), style: FmwType.body),
      actions: [
        Builder(
          builder: (ctx) => FmwButton(
            label: l.delConfirmButton,
            icon: FmwIcons.warning,
            serious: true,
            onPressed: () => Navigator.of(ctx).pop(true),
          ),
        ),
        const SizedBox(height: FmwSpacing.s2),
        Builder(
          builder: (ctx) => FmwButton(label: l.delKeep, kind: FmwButtonKind.text, onPressed: () => Navigator.of(ctx).pop(false)),
        ),
      ],
    );
    if (!mounted) return;
    if (go == true) await _guarded(_submit);
    if (go == false && mounted) context.pop();
  }

  Future<void> _submit() async {
    final l = AppLocalizations.of(context);
    try {
      final result = await ref.read(accountApiProvider).requestDeletion();
      if (!mounted) return;
      final when = result.purgeAt ?? _now().add(const Duration(days: 7));
      ref.read(sessionProvider.notifier).deletionRequested(when);
    } on ApiError catch (e, s) {
      if (!mounted) return;
      switch (e.code) {
        case ApiErrorCode.reauthRequired:
          // The code was too old by the time the person confirmed: ask for a new one.
          _code.clear();
          setState(() {
            _fieldKey++;
            _verified = false;
            _error = l.delErrExpired;
          });
        case ApiErrorCode.compensationOwed:
          await _load();
          if (mounted) setState(() => _error = l.delErrChanged);
        default:
          if (e.code == ApiErrorCode.server || e.code == ApiErrorCode.unknown) {
            reportCaught(ref.read(crashReporterProvider), e, s, source: 'delete');
          }
          setState(() => _error = _failText(l, e));
      }
    }
  }

  String _date(DateTime d) => DateFormat('d MMM').format(d.toLocal());

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final step = _step == _Step.what ? 1 : 2;
    final stepName = _step == _Step.what ? l.delTitle : l.delOtpTitle;
    final header = Semantics(
      header: true,
      label: l.delStepSpoken(step, stepName),
      excludeSemantics: true,
      child: Text(l.delStep(step), style: FmwType.secondary),
    );
    if (_step == _Step.code) return _codeStep(l, header);
    return _whatStep(l, header);
  }

  Widget _whatStep(AppLocalizations l, Widget header) {
    final p = _preview;
    if (_loading || p == null) {
      return OnboardingScaffold(
        title: l.delTitle,
        onBack: () => context.pop(),
        errorMessage: _loadError == null ? null : _failText(l, _loadError!),
        primaryLabel: _loadError == null ? null : l.commonRetry,
        onPrimary: _loadError == null ? null : _load,
        loading: _loading,
        children: [header],
      );
    }
    final owedStays = p.workerOwed > 0 || p.employerOwes > 0;
    return OnboardingScaffold(
      title: l.delTitle,
      onBack: () => context.pop(),
      // The sticky bar (and its error line) is absent while Continue is hidden: show the line in the page instead.
      errorMessage: p.blockedByCompensation ? null : _error,
      loading: _busy,
      primaryLabel: p.blockedByCompensation ? null : l.delContinue,
      onPrimary: p.blockedByCompensation ? null : _continue,
      extraActions: [
        FmwButton(label: l.delKeep, kind: FmwButtonKind.text, onPressed: () => context.pop()),
      ],
      children: [
        header,
        if (p.blockedByCompensation && _error != null) ...[const SizedBox(height: FmwSpacing.s3), StatusBanner(message: _error!)],
        const SizedBox(height: FmwSpacing.s3),
        Text(l.delIntro, style: FmwType.body),
        if (p.blockedByCompensation) ...[
          const SizedBox(height: FmwSpacing.s4),
          StatusBanner(message: l.delOwedBlock),
          const SizedBox(height: FmwSpacing.s2),
          FmwButton(label: l.delOwedSee, kind: FmwButtonKind.secondary, onPressed: () => context.push(Routes.owed)),
        ],
        const SizedBox(height: FmwSpacing.s4),
        Semantics(header: true, child: Text(l.delGoneHeading, style: FmwType.title3)),
        const SizedBox(height: FmwSpacing.s1),
        Text(l.delGoneBody, style: FmwType.body),
        const SizedBox(height: FmwSpacing.s4),
        Semantics(header: true, child: Text(l.delStaysHeading, style: FmwType.title3)),
        const SizedBox(height: FmwSpacing.s1),
        Text(l.delStaysRatings, style: FmwType.body),
        const SizedBox(height: FmwSpacing.s1),
        Text(l.delStaysHash, style: FmwType.body),
        if (owedStays) ...[const SizedBox(height: FmwSpacing.s1), Text(l.delStaysOwed, style: FmwType.body)],
        if (p.activeCount > 0) ...[const SizedBox(height: FmwSpacing.s4), ..._active(l, p)],
        const SizedBox(height: FmwSpacing.s3),
        Align(
          alignment: Alignment.centerLeft,
          child: FmwButton(
            label: l.delPrivacyLink,
            kind: FmwButtonKind.text,
            expand: false,
            onPressed: () => context.push(Routes.legalPrivacy),
          ),
        ),
      ],
    );
  }

  List<Widget> _active(AppLocalizations l, DeletionPreview p) {
    Widget row(String title, DateTime? at, String effect) => Padding(
      padding: const EdgeInsets.only(bottom: FmwSpacing.s3),
      child: Semantics(
        container: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: FmwType.bodyStrong),
            if (at != null) Text(whenDated(at), style: FmwType.secondary),
            Text(effect, style: FmwType.body),
          ],
        ),
      ),
    );
    final cap = ref.watch(publicConfigProvider).value?.cancelCapInr ?? 300;
    final hasLate = p.workerBookings.any((b) => b.effect == CancelEffect.late);
    return [
      Semantics(header: true, child: Text(l.delActiveTitle(p.activeCount), style: FmwType.title3)),
      const SizedBox(height: FmwSpacing.s2),
      for (final b in p.workerBookings)
        row(
          b.jobTitle,
          b.startAt,
          switch (b.effect) {
            CancelEffect.early => l.delActiveWorkerEarly,
            CancelEffect.late => l.delActiveWorkerLate,
            CancelEffect.none => l.delActiveWorkerWithdrawn,
          },
        ),
      if (hasLate) Padding(padding: const EdgeInsets.only(bottom: FmwSpacing.s3), child: Text(l.delActiveLateNote, style: FmwType.secondary)),
      for (final j in p.employerJobs)
        row(
          j.jobTitle,
          j.startAt,
          switch (j.tier) {
            <= 0 => l.delActiveEmployerFree,
            1 => l.delActiveEmployerLogged,
            2 => l.delActiveEmployerOwes25(cap),
            _ => l.delActiveEmployerOwes50(cap),
          },
        ),
      if (p.employerOwes > 0) Padding(padding: const EdgeInsets.only(bottom: FmwSpacing.s2), child: Text(l.delActiveEmployerTotal(p.employerOwes), style: FmwType.bodyStrong)),
      if (p.employerJobs.isNotEmpty)
        Align(
          alignment: Alignment.centerLeft,
          child: FmwButton(
            label: l.delFinishFirst,
            kind: FmwButtonKind.text,
            expand: false,
            onPressed: () => context.go(Routes.posts),
          ),
        ),
    ];
  }

  Widget _codeStep(AppLocalizations l, Widget header) {
    final phone = ref.read(authRepositoryProvider).ownPhone ?? '';
    final last = phone.length >= 3 ? phone.substring(phone.length - 3) : phone;
    final sent = _sentAt;
    final waitLeft = sent == null ? Duration.zero : deleteResendWait - _now().difference(sent);
    final canResend = waitLeft <= Duration.zero && !_busy;
    return OnboardingScaffold(
      title: l.delOtpTitle,
      onBack: () => setState(() {
        _step = _Step.what;
        _error = null;
        _verified = false;
      }),
      errorMessage: _verified ? _error : null,
      loading: _busy,
      primaryLabel: _verified ? l.delConfirmButton : null,
      onPrimary: _verified ? _confirm : null,
      children: [
        header,
        if (!_verified && _error != null) ...[const SizedBox(height: FmwSpacing.s3), StatusBanner(message: _error!)],
        const SizedBox(height: FmwSpacing.s3),
        Text(l.delOtpBody(last), style: FmwType.body),
        const SizedBox(height: FmwSpacing.s4),
        OtpField(
          key: ValueKey(_fieldKey),
          controller: _code,
          autofocus: true,
          enabled: !_busy && !_locked && !_verified,
          hasError: _error != null && !_verified,
          success: _verified,
          onCompleted: _check,
        ),
        const SizedBox(height: FmwSpacing.s3),
        Align(
          alignment: Alignment.centerLeft,
          child: FmwButton(
            label: canResend ? l.delOtpResend : l.delOtpResendIn(waitLeft.inSeconds.clamp(0, 999) + 1),
            kind: FmwButtonKind.text,
            expand: false,
            onPressed: canResend && !_locked ? _resend : null,
          ),
        ),
      ],
    );
  }
}
