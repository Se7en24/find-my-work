import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/session.dart';
import '../../core/app_config.dart';
import '../../core/tokens.dart';
import '../../core/typography.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/onboarding_scaffold.dart';
import '../../widgets/status_banner.dart';

enum LegalDoc { terms, privacy }

/// S23: the Terms or the Privacy notice as a plain scrolling page with no
/// accept button. The text is bundled, so it opens without internet. It is
/// placeholder text until a lawyer writes the real one.
class LegalTextScreen extends ConsumerWidget {
  const LegalTextScreen({super.key, required this.doc});

  final LegalDoc doc;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final me = ref.watch(sessionProvider.select((s) => s.me));
    final config = ref.watch(publicConfigProvider).value;
    final version = doc == LegalDoc.terms
        ? (me?.termsToAccept?.termsVersion ?? me?.termsVersion ?? config?.termsVersion ?? '')
        : (me?.termsToAccept?.privacyVersion ?? me?.privacyVersion ?? config?.privacyVersion ?? '');
    final title = doc == LegalDoc.terms ? l.legalTermsTitle : l.legalPrivacyTitle;
    final text = doc == LegalDoc.terms ? l.legalTermsText(AppConfig.appName) : l.legalPrivacyText(AppConfig.appName);
    return OnboardingScaffold(
      title: title,
      onBack: () => context.pop(),
      children: [
        Text(l.legalVersionLine(version), style: FmwType.secondary),
        const SizedBox(height: FmwSpacing.s3),
        if (AppConfig.showLegalDraftStrip && l.legalTextStatus == 'draft') ...[
          StatusBanner(message: l.legalDraftStrip, kind: StatusBannerKind.info),
          const SizedBox(height: FmwSpacing.s4),
        ],
        for (final p in text.split('\n\n')) ...[Text(p, style: FmwType.body), const SizedBox(height: FmwSpacing.s3)],
      ],
    );
  }
}
