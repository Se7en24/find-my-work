import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../app/account_providers.dart';
import '../../app/session.dart';
import '../../core/icons.dart';
import '../../core/tokens.dart';
import '../../core/typography.dart';
import '../../data/account/account_api.dart';
import '../../data/identity/api_error.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/fmw_button.dart';
import '../../widgets/fmw_snackbar.dart';
import '../../widgets/onboarding_scaffold.dart';

String _day(DateTime d) => DateFormat('d MMM').format(d.toLocal());

/// Shown once, right after the account was closed and this phone signed out (UX 6.5).
class AccountClosedScreen extends ConsumerWidget {
  const AccountClosedScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final until = ref.watch(sessionProvider.select((s) => s.closedUntil));
    return OnboardingScaffold(
      title: l.delClosedTitle,
      onSystemBack: () {},
      primaryLabel: l.reportDone,
      onPrimary: () => ref.read(sessionProvider.notifier).acknowledgeClosed(),
      children: [
        const Align(alignment: Alignment.centerLeft, child: Icon(FmwIcons.info, size: 32, color: FmwColors.ink2)),
        const SizedBox(height: FmwSpacing.s3),
        if (until != null) Text(l.delClosedBody(_day(until)), style: FmwType.body),
      ],
    );
  }
}

/// The only screen of an account in its 7 day grace period (UX 6.5): Keep my account, or Log out.
class AccountClosingScreen extends ConsumerStatefulWidget {
  const AccountClosingScreen({super.key});

  @override
  ConsumerState<AccountClosingScreen> createState() => _AccountClosingScreenState();
}

class _AccountClosingScreenState extends ConsumerState<AccountClosingScreen> {
  DeletionStatus? _status;
  ApiError? _loadError;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    setState(() => _loadError = null);
    try {
      final s = await ref.read(accountApiProvider).status();
      if (mounted) setState(() => _status = s);
    } on ApiError catch (e) {
      if (mounted) setState(() => _loadError = e);
    }
  }

  Future<void> _keep() async {
    if (_busy) return;
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(sessionProvider.notifier).keepAccount();
      showFmwSnackOn(messenger, l.delGraceKept);
    } on ApiError catch (e) {
      if (mounted) setState(() => _error = e.code == ApiErrorCode.network ? l.commonNoInternetKept : l.commonServerError);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final purge = _status?.purgeAt;
    return OnboardingScaffold(
      title: l.delGraceTitle,
      onSystemBack: () {},
      errorMessage: _error ?? (_loadError == null ? null : (_loadError!.code == ApiErrorCode.network ? l.commonNoInternetKept : l.commonServerError)),
      loading: _busy,
      primaryLabel: l.delGraceKeep,
      onPrimary: _keep,
      extraActions: [
        Padding(
          padding: const EdgeInsets.only(top: FmwSpacing.s2),
          child: Text(l.delGraceNote, style: FmwType.secondary, textAlign: TextAlign.center),
        ),
        FmwButton(label: l.delGraceLogout, kind: FmwButtonKind.text, onPressed: () => ref.read(sessionProvider.notifier).logout()),
      ],
      children: [
        const Align(alignment: Alignment.centerLeft, child: Icon(FmwIcons.info, size: 32, color: FmwColors.ink2)),
        const SizedBox(height: FmwSpacing.s3),
        if (purge != null) Text(l.delGraceBody(_day(purge)), style: FmwType.body),
        if (_loadError != null)
          FmwButton(label: l.commonRetry, kind: FmwButtonKind.text, expand: false, onPressed: _load),
      ],
    );
  }
}
