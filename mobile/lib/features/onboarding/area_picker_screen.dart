import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/feed_providers.dart';
import '../../app/session.dart';
import '../../data/identity/api_error.dart';
import '../auth/error_text.dart';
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
///
/// In [changeMode] (UX 2.18.6) the current area is already chosen, the button
/// stays off until a different area is chosen, and Save writes the new area
/// through `set_seeker_area` before it pops. The old area stays on a failure.
class AreaPickerScreen extends ConsumerStatefulWidget {
  const AreaPickerScreen({super.key, this.changeMode = false});

  final bool changeMode;

  @override
  ConsumerState<AreaPickerScreen> createState() => _AreaPickerScreenState();
}

class _AreaPickerScreenState extends ConsumerState<AreaPickerScreen> {
  Area? _chosen;
  bool _saving = false;
  String? _error;

  Future<void> _save(Area area) async {
    setState(() {
      _saving = true;
      _error = null;
    });
    final l = AppLocalizations.of(context);
    try {
      await ref.read(feedApiProvider).setSeekerArea(area.id);
      if (!mounted) return;
      // Close first, then tell the session: a session change while this screen
      // is still on the stack makes the router rebuild it.
      final session = ref.read(sessionProvider.notifier);
      context.pop(area);
      session.applySeekerArea(area.id);
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = errorMessage(l, e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final areas = ref.watch(areasProvider);
    final currentId = widget.changeMode ? ref.watch(seekerPlaceProvider).areaId : null;
    final different = _chosen != null && _chosen!.id != currentId;
    return OnboardingScaffold(
      title: widget.changeMode && currentId != null ? l.areaChangeTitle : l.areaPickerTitle,
      onBack: _saving ? null : () => context.pop(),
      primaryLabel: l.areaSave,
      onPrimary: !different || _saving ? null : () => widget.changeMode ? _save(_chosen!) : context.pop(_chosen),
      loading: _saving,
      errorMessage: _error,
      disabledReason: widget.changeMode && currentId != null ? l.areaChangeNeed : l.areaPickerNeed,
      children: [
        Text(widget.changeMode ? l.areaChangeBody : l.areaPickerBody, style: FmwType.body),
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
                  _AreaRow(
                    area: a,
                    selected: (_chosen?.id ?? currentId) == a.id,
                    onTap: _saving ? () {} : () => setState(() => _chosen = a),
                  ),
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
