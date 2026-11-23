import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/icons.dart';
import '../core/tokens.dart';
import '../core/typography.dart';

/// Text field with the label always above (design system 5.7): 56 dp, card
/// fill, 1.5 dp edge border, 2 dp ink border when focused, 2 dp danger border
/// plus icon and message when in error. Use [prefixText] for "Rs" and
/// [digitsOnly] for amounts.
class FmwTextField extends StatelessWidget {
  const FmwTextField({
    super.key,
    required this.label,
    this.controller,
    this.hint,
    this.helper,
    this.error,
    this.prefixText,
    this.enabled = true,
    this.loading = false,
    this.digitsOnly = false,
    this.keyboardType,
    this.onChanged,
    this.large = false,
    this.autofocus = false,
    this.focusNode,
    this.maxLines = 1,
    this.textCapitalization = TextCapitalization.none,
    this.plainText = false,
    this.textInputAction,
  });

  final String label;
  final TextEditingController? controller;
  final String? hint;
  final String? helper;
  final String? error;
  final String? prefixText;
  final bool enabled;
  final bool loading;
  final bool digitsOnly;
  final TextInputType? keyboardType;
  final ValueChanged<String>? onChanged;

  /// 20 sp tabular text (pay fields).
  final bool large;
  final bool autofocus;
  final FocusNode? focusNode;
  final int maxLines;
  final TextCapitalization textCapitalization;

  /// For personal data (name, phone, address): no autocorrect, no suggestions
  /// and no keyboard learning (Android IME no-personalized-learning flag), so
  /// the keyboard never stores what was typed (PII_SECURITY_NOTES F-11).
  final bool plainText;

  final TextInputAction? textInputAction;

  @override
  Widget build(BuildContext context) {
    final hasError = error != null;
    final textStyle =
        (large ? FmwType.title2.copyWith(fontFeatures: const [FontFeature.tabularFigures()]) : FmwType.body).copyWith(
          color: enabled ? FmwColors.ink : FmwColors.disabledFg,
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: FmwType.secondaryStrong.copyWith(color: FmwColors.ink2)),
        const SizedBox(height: FmwSpacing.s1),
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: FmwSizes.input),
          child: TextField(
            controller: controller,
            enabled: enabled,
            autofocus: autofocus,
            focusNode: focusNode,
            maxLines: maxLines,
            minLines: maxLines > 1 ? maxLines : null,
            textCapitalization: textCapitalization,
            autocorrect: !plainText,
            enableSuggestions: !plainText,
            enableIMEPersonalizedLearning: !plainText,
            textInputAction: textInputAction,
            onChanged: onChanged,
            style: textStyle,
            keyboardType: digitsOnly ? TextInputType.number : keyboardType,
            inputFormatters: digitsOnly ? [FilteringTextInputFormatter.digitsOnly] : null,
            cursorColor: FmwColors.ink,
            decoration: InputDecoration(
              hintText: hint,
              filled: true,
              fillColor: enabled ? FmwColors.card : FmwColors.disabledBg,
              contentPadding: const EdgeInsets.symmetric(horizontal: FmwSpacing.s4, vertical: FmwSpacing.s4),
              // A widget prefix (not prefixText) so "Rs" shows before focus.
              prefix: prefixText == null
                  ? null
                  : Padding(
                      padding: const EdgeInsets.only(right: FmwSpacing.s2),
                      child: Text(prefixText!, style: FmwType.bodyStrong.copyWith(color: FmwColors.ink2)),
                    ),
              suffixIcon: loading
                  ? const Padding(
                      padding: EdgeInsets.all(FmwSpacing.s4),
                      child: SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2.5, color: FmwColors.ink),
                      ),
                    )
                  : (hasError ? const Icon(FmwIcons.error, color: FmwColors.danger) : null),
              enabledBorder: hasError ? _b(FmwColors.danger, FmwBorders.selected) : null,
              focusedBorder: hasError ? _b(FmwColors.danger, FmwBorders.selected) : null,
            ),
          ),
        ),
        if (hasError) ...[
          const SizedBox(height: FmwSpacing.s1),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(FmwIcons.error, size: 16, color: FmwColors.danger),
              const SizedBox(width: FmwSpacing.s1),
              Expanded(
                child: Text(error!, style: FmwType.secondary.copyWith(color: FmwColors.danger)),
              ),
            ],
          ),
        ] else if (helper != null) ...[
          const SizedBox(height: FmwSpacing.s1),
          Text(helper!, style: FmwType.secondary),
        ],
      ],
    );
  }

  OutlineInputBorder _b(Color c, double w) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(FmwRadii.sm),
    borderSide: BorderSide(color: c, width: w),
  );
}
