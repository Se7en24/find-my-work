import 'package:flutter/material.dart';

import '../core/icons.dart';
import '../core/tokens.dart';
import '../core/typography.dart';

enum StatusBannerKind { error, info }

/// Inline status banner (UX 2.1.0 shared states): icon plus words, never
/// colour only. Errors that need an action live here, not in a snackbar. It is
/// a live region so a screen reader announces it when it appears.
class StatusBanner extends StatelessWidget {
  const StatusBanner({super.key, required this.message, this.kind = StatusBannerKind.error});

  final String message;
  final StatusBannerKind kind;

  @override
  Widget build(BuildContext context) {
    final isError = kind == StatusBannerKind.error;
    return Semantics(
      liveRegion: true,
      container: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: isError ? FmwColors.dangerTint : FmwColors.infoTint,
          borderRadius: BorderRadius.circular(FmwRadii.md),
        ),
        child: Padding(
          padding: const EdgeInsets.all(FmwSpacing.s3),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                isError ? FmwIcons.error : FmwIcons.info,
                size: FmwSizes.icon,
                color: isError ? FmwColors.danger : FmwColors.info,
              ),
              const SizedBox(width: FmwSpacing.s3),
              Expanded(child: Text(message, style: FmwType.body)),
            ],
          ),
        ),
      ),
    );
  }
}

/// A quiet note with the info icon (for example the "Why we ask" block).
class InfoNote extends StatelessWidget {
  const InfoNote({super.key, required this.title, required this.body});

  final String? title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(color: FmwColors.sage, borderRadius: BorderRadius.circular(FmwRadii.md)),
      child: Padding(
        padding: const EdgeInsets.all(FmwSpacing.s4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(FmwIcons.info, size: FmwSizes.icon, color: FmwColors.ink2),
            const SizedBox(width: FmwSpacing.s3),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (title != null) ...[Text(title!, style: FmwType.bodyStrong), const SizedBox(height: FmwSpacing.s1)],
                  Text(body, style: FmwType.body.copyWith(color: FmwColors.ink2)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
