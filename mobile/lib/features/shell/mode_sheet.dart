import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../core/app_config.dart';
import '../../core/icons.dart';
import '../../core/mode.dart';
import '../../core/tokens.dart';
import '../../core/typography.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/fmw_ink_well.dart';
import '../../widgets/fmw_sheet.dart';

/// Opens the mode sheet (UX 2.2 role pick, design system 5.10): two large
/// cards, check on the active one. Choosing one flips [modeProvider].
Future<void> showModeSheet(BuildContext context, WidgetRef ref) {
  final l = AppLocalizations.of(context);
  return showFmwSheet<void>(
    context: context,
    title: l.modeSheetTitle(AppConfig.appName),
    builder: (sheetContext) => _ModeChoices(ref: ref),
  );
}

class _ModeChoices extends StatelessWidget {
  const _ModeChoices({required this.ref});
  final WidgetRef ref;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final current = ref.read(modeProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ModeCard(
          title: l.modeSeekerTitle,
          body: l.modeSeekerBody,
          selected: current == AppMode.seeker,
          mode: AppMode.seeker,
          onTap: () => _pick(context, AppMode.seeker),
        ),
        const SizedBox(height: FmwSpacing.s3),
        _ModeCard(
          title: l.modeEmployerTitle,
          body: l.modeEmployerBody,
          selected: current == AppMode.employer,
          mode: AppMode.employer,
          onTap: () => _pick(context, AppMode.employer),
        ),
        const SizedBox(height: FmwSpacing.s3),
        Text(l.modeSwitchNote, style: FmwType.secondary),
      ],
    );
  }

  void _pick(BuildContext context, AppMode mode) {
    ref.read(modeProvider.notifier).set(mode);
    Navigator.of(context).pop();
  }
}

class _ModeCard extends StatelessWidget {
  const _ModeCard({
    required this.title,
    required this.body,
    required this.selected,
    required this.mode,
    required this.onTap,
  });

  final String title;
  final String body;
  final bool selected;
  final AppMode mode;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final m = FmwMode.of(mode);
    return Semantics(
      button: true,
      selected: selected,
      label: '$title, $body',
      excludeSemantics: true,
      onTap: onTap,
      child: FmwInkWell(
        onTap: onTap,
        radius: FmwRadii.md,
        overlay: FmwColors.pressOverlayOnLight,
        builder: (context, pressed) => ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 120),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: selected ? m.selectedFill : FmwColors.card,
              borderRadius: BorderRadius.circular(FmwRadii.md),
              border: Border.all(
                color: selected ? m.selectedBorder : FmwColors.edge,
                width: selected ? FmwBorders.selected : FmwBorders.control,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(FmwSpacing.s4),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(title, style: FmwType.title2),
                        const SizedBox(height: FmwSpacing.s1),
                        Text(body, style: FmwType.body.copyWith(color: FmwColors.ink2)),
                      ],
                    ),
                  ),
                  if (selected) ...[
                    const SizedBox(width: FmwSpacing.s3),
                    const Icon(FmwIcons.check, size: FmwSizes.iconCard, color: FmwColors.ink),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
