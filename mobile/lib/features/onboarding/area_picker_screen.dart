import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/session.dart';
import '../../core/icons.dart';
import '../../core/tokens.dart';
import '../../core/typography.dart';
import '../../data/identity/models.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/fmw_button.dart';
import '../../widgets/fmw_ink_well.dart';
import '../../widgets/onboarding_scaffold.dart';
import '../../widgets/skeleton.dart';

/// S08 Area picker: one single-choice list. Pops with the chosen [Area].
class AreaPickerScreen extends ConsumerStatefulWidget {
  const AreaPickerScreen({super.key});

  @override
  ConsumerState<AreaPickerScreen> createState() => _AreaPickerScreenState();
}

class _AreaPickerScreenState extends ConsumerState<AreaPickerScreen> {
  Area? _chosen;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final areas = ref.watch(areasProvider);
    return OnboardingScaffold(
      title: l.areaPickerTitle,
      onBack: () => context.pop(),
      primaryLabel: l.areaSave,
      onPrimary: _chosen == null ? null : () => context.pop(_chosen),
      disabledReason: l.areaPickerNeed,
      children: [
        Text(l.areaPickerBody, style: FmwType.body),
        const SizedBox(height: FmwSpacing.s4),
        areas.when(
          loading: () => const SkeletonScope(
            child: Column(
              children: [
                SkeletonBox(height: 56),
                SizedBox(height: FmwSpacing.s2),
                SkeletonBox(height: 56),
                SizedBox(height: FmwSpacing.s2),
                SkeletonBox(height: 56),
              ],
            ),
          ),
          error: (e, _) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l.areaLoadError, style: FmwType.body),
              FmwButton(
                label: l.commonRetry,
                kind: FmwButtonKind.secondary,
                expand: false,
                onPressed: () => ref.invalidate(areasProvider),
              ),
            ],
          ),
          data: (list) => Semantics(
            container: true,
            explicitChildNodes: true,
            label: l.areaGroupSemantics(list.length),
            child: Column(
              children: [
                for (final a in list) ...[
                  _AreaRow(area: a, selected: _chosen?.id == a.id, onTap: () => setState(() => _chosen = a)),
                  const SizedBox(height: FmwSpacing.s2),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _AreaRow extends StatelessWidget {
  const _AreaRow({required this.area, required this.selected, required this.onTap});

  final Area area;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      inMutuallyExclusiveGroup: true,
      selected: selected,
      checked: selected,
      button: true,
      label: area.name,
      excludeSemantics: true,
      onTap: onTap,
      child: FmwInkWell(
        onTap: onTap,
        radius: FmwRadii.md,
        overlay: FmwColors.pressOverlayOnLight,
        builder: (context, _) => ConstrainedBox(
          constraints: const BoxConstraints(minHeight: FmwSizes.listTileMin),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: selected ? FmwColors.limeTint : FmwColors.card,
              borderRadius: BorderRadius.circular(FmwRadii.md),
              border: Border.all(
                color: selected ? FmwColors.ink : FmwColors.edge,
                width: selected ? FmwBorders.selected : FmwBorders.control,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: FmwSpacing.s4, vertical: FmwSpacing.s2),
              child: Row(
                children: [
                  Expanded(child: Text(area.name, style: FmwType.body)),
                  if (selected) const Icon(FmwIcons.check, size: FmwSizes.icon, color: FmwColors.ink),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

