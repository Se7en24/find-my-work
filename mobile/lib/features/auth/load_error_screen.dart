import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/session.dart';
import '../../core/tokens.dart';
import '../../data/identity/api_error.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/fmw_button.dart';
import '../../widgets/onboarding_scaffold.dart';
import 'error_text.dart';

/// A saved login exists but the server could not be reached or answered with
/// an error. Retry asks again; "Log out" is the way out.
class LoadErrorScreen extends ConsumerStatefulWidget {
  const LoadErrorScreen({super.key});

  @override
  ConsumerState<LoadErrorScreen> createState() => _LoadErrorScreenState();
}

class _LoadErrorScreenState extends ConsumerState<LoadErrorScreen> {
  bool _busy = false;

  Future<void> _retry() async {
    setState(() => _busy = true);
    try {
      await ref.read(sessionProvider.notifier).refresh();
    } on ApiError {
      // the session keeps the failure state for the next build
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final err = ref.watch(sessionProvider.select((s) => s.error));
    final message = errorMessage(l, err ?? const ApiError(ApiErrorCode.server), context: ErrorContext.load);
    return OnboardingScaffold(
      title: l.loadErrorTitle,
      primaryLabel: l.commonRetry,
      onPrimary: _busy ? null : _retry,
      loading: _busy,
      extraActions: [
        const SizedBox(height: FmwSpacing.s2),
        FmwButton(
          label: l.meLogout,
          kind: FmwButtonKind.text,
          onPressed: () => ref.read(sessionProvider.notifier).logout(),
        ),
      ],
      children: [Text(message)],
    );
  }
}
