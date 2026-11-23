import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/icons.dart';
import '../core/tokens.dart';
import '../core/typography.dart';
import '../l10n/app_localizations.dart';

/// Six-box OTP input (design system 5.8). One hidden numeric TextField drives
/// six painted boxes, so focus, paste and autofill work as one field, and
/// TalkBack sees a single "6 digit code, N entered" text field.
class OtpField extends StatefulWidget {
  const OtpField({
    super.key,
    this.controller,
    this.onCompleted,
    this.onChanged,
    this.hasError = false,
    this.enabled = true,
    this.success = false,
    this.autofocus = false,
    this.length = 6,
  });

  final TextEditingController? controller;
  final ValueChanged<String>? onCompleted;
  final ValueChanged<String>? onChanged;
  final bool hasError;
  final bool enabled;

  /// W02: boxes fill with lime and ink digits (the code was verified).
  final bool success;

  /// Opens the keypad as soon as the field is shown.
  final bool autofocus;
  final int length;

  @override
  State<OtpField> createState() => _OtpFieldState();
}

class _OtpFieldState extends State<OtpField> {
  late final TextEditingController _controller = widget.controller ?? TextEditingController();
  final FocusNode _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onText);
    _focus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _controller.removeListener(_onText);
    if (widget.controller == null) _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _onText() {
    setState(() {});
    widget.onChanged?.call(_controller.text);
    if (_controller.text.length == widget.length) widget.onCompleted?.call(_controller.text);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final text = _controller.text;
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = FmwSpacing.s2;
        final natural = widget.length * FmwSizes.otpBoxW + (widget.length - 1) * gap;
        final boxW = constraints.maxWidth.isFinite && constraints.maxWidth < natural
            ? (constraints.maxWidth - (widget.length - 1) * gap) / widget.length
            : FmwSizes.otpBoxW;
        return Semantics(
          textField: true,
          enabled: widget.enabled,
          focused: _focus.hasFocus,
          label: l.otpSemantics(widget.length, text.length),
          onTap: widget.enabled ? _focus.requestFocus : null,
          excludeSemantics: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.enabled ? _focus.requestFocus : null,
            child: Stack(
              alignment: Alignment.centerLeft,
              children: [
                // Hidden driver field: 1x1, transparent.
                SizedBox(
                  width: 1,
                  height: 1,
                  child: Opacity(
                    opacity: 0,
                    child: TextField(
                      controller: _controller,
                      focusNode: _focus,
                      autofocus: widget.autofocus,
                      enabled: widget.enabled,
                      autofillHints: const [AutofillHints.oneTimeCode],
                      keyboardType: TextInputType.number,
                      autocorrect: false,
                      enableSuggestions: false,
                      enableIMEPersonalizedLearning: false,
                      textInputAction: TextInputAction.done,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(widget.length),
                      ],
                      showCursor: false,
                      enableInteractiveSelection: false,
                    ),
                  ),
                ),
                // Digits are clamped to 1.5x so the fixed boxes never overflow.
                MediaQuery.withClampedTextScaling(
                  maxScaleFactor: 1.5,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var i = 0; i < widget.length; i++) ...[
                        if (i > 0) const SizedBox(width: gap),
                        _Box(
                          width: boxW,
                          char: i < text.length ? text[i] : null,
                          active: _focus.hasFocus && widget.enabled && i == text.length.clamp(0, widget.length - 1),
                          error: widget.hasError,
                          enabled: widget.enabled,
                          success: widget.success,
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Box extends StatelessWidget {
  const _Box({
    required this.width,
    required this.char,
    required this.active,
    required this.error,
    required this.enabled,
    this.success = false,
  });

  final double width;
  final String? char;
  final bool active;
  final bool error;
  final bool enabled;
  final bool success;

  @override
  Widget build(BuildContext context) {
    Color border = FmwColors.edge;
    double bw = FmwBorders.control;
    if (!enabled) {
      border = FmwColors.hairline;
      bw = FmwBorders.hairline;
    } else if (error) {
      border = FmwColors.danger;
      bw = FmwBorders.selected;
    } else if (active) {
      border = FmwColors.ink;
      bw = FmwBorders.selected;
    }
    return Container(
      width: width,
      height: FmwSizes.otpBoxH,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: success ? FmwColors.lime : (enabled ? FmwColors.card : FmwColors.disabledBg),
        borderRadius: BorderRadius.circular(FmwRadii.md),
        border: Border.all(color: border, width: bw),
      ),
      child: char != null
          ? Text(char!, style: FmwType.otp.copyWith(color: (enabled || success) ? FmwColors.ink : FmwColors.disabledFg))
          : (active ? const SizedBox(width: 2, height: 28, child: ColoredBox(color: FmwColors.ink)) : null),
    );
  }
}

/// Message row shown under an OTP field in error (icon + words, never colour only).
class OtpErrorMessage extends StatelessWidget {
  const OtpErrorMessage({super.key, required this.message});
  final String message;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Icon(FmwIcons.error, size: 16, color: FmwColors.danger),
      const SizedBox(width: FmwSpacing.s1),
      Expanded(
        child: Text(message, style: FmwType.secondary.copyWith(color: FmwColors.danger)),
      ),
    ],
  );
}
