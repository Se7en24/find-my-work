import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/icons.dart';
import '../core/tokens.dart';
import '../core/typography.dart';
import '../l10n/app_localizations.dart';
import 'fmw_ink_well.dart';

/// Number stepper for "Workers needed" and "Backup workers" (design system
/// 5.6): 48 dp buttons, value in title2 tabular. Long press repeats at 400 ms
/// then every 120 ms. The caller sets [canIncrease] false at a cap and shows
/// the reason on screen.
class FmwStepper extends StatelessWidget {
  const FmwStepper({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.min = 0,
    this.canIncrease = true,
  });

  final String label;
  final int value;
  final ValueChanged<int> onChanged;
  final int min;
  final bool canIncrease;

  bool get _canDecrease => value > min;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Semantics(
      container: true,
      label: label,
      value: '$value',
      increasedValue: canIncrease ? '${value + 1}' : null,
      decreasedValue: _canDecrease ? '${value - 1}' : null,
      onIncrease: canIncrease ? () => onChanged(value + 1) : null,
      onDecrease: _canDecrease ? () => onChanged(value - 1) : null,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 64),
        child: Row(
          children: [
            Expanded(
              child: ExcludeSemantics(child: Text(label, style: FmwType.body)),
            ),
            _StepButton(
              icon: FmwIcons.minus,
              semanticLabel: l.stepperDecrease(label),
              enabled: _canDecrease,
              onStep: () => onChanged(value - 1),
            ),
            SizedBox(
              width: 56,
              child: ExcludeSemantics(
                child: Text(
                  '$value',
                  textAlign: TextAlign.center,
                  style: FmwType.title2.copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
                ),
              ),
            ),
            _StepButton(
              icon: FmwIcons.plus,
              semanticLabel: l.stepperIncrease(label),
              enabled: canIncrease,
              onStep: () => onChanged(value + 1),
            ),
          ],
        ),
      ),
    );
  }
}

class _StepButton extends StatefulWidget {
  const _StepButton({required this.icon, required this.semanticLabel, required this.enabled, required this.onStep});

  final IconData icon;
  final String semanticLabel;
  final bool enabled;
  final VoidCallback onStep;

  @override
  State<_StepButton> createState() => _StepButtonState();
}

class _StepButtonState extends State<_StepButton> {
  Timer? _timer;

  void _step() {
    HapticFeedback.selectionClick();
    widget.onStep();
  }

  void _startRepeat() {
    _step();
    _timer = Timer(const Duration(milliseconds: 400), () {
      _timer = Timer.periodic(const Duration(milliseconds: 120), (_) {
        if (!mounted || !widget.enabled) {
          _stopRepeat();
          return;
        }
        _step();
      });
    });
  }

  void _stopRepeat() {
    _timer?.cancel();
    _timer = null;
  }

  @override
  void dispose() {
    _stopRepeat();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: widget.enabled,
      label: widget.semanticLabel,
      excludeSemantics: true,
      child: FmwInkWell(
        onTap: widget.enabled ? _step : null,
        onLongPress: widget.enabled ? _startRepeat : null,
        overlay: null,
        builder: (context, pressed) {
          final enabled = widget.enabled;
          return Listener(
            onPointerUp: (_) => _stopRepeat(),
            onPointerCancel: (_) => _stopRepeat(),
            child: Container(
              width: FmwSizes.stepperButton,
              height: FmwSizes.stepperButton,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: !enabled ? FmwColors.disabledBg : (pressed ? FmwColors.sagePressed : FmwColors.card),
                borderRadius: BorderRadius.circular(FmwRadii.md),
                border: Border.all(color: enabled ? FmwColors.edge : FmwColors.hairline, width: FmwBorders.control),
              ),
              child: Icon(widget.icon, size: FmwSizes.icon, color: enabled ? FmwColors.ink : FmwColors.disabledFg),
            ),
          );
        },
      ),
    );
  }
}
