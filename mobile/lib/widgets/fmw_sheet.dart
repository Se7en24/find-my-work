import 'package:flutter/material.dart';

import '../core/tokens.dart';
import '../core/typography.dart';
import '../l10n/app_localizations.dart';
import 'fmw_button.dart';

/// Bottom sheet (design system 5.11): card surface, 20 dp top corners, 32 x 4
/// drag handle, title, scrolling content and a pinned action area. Max 90%
/// height. Pass [dismissible] false for consequence sheets that hold input.
Future<T?> showFmwSheet<T>({
  required BuildContext context,
  required String title,
  required WidgetBuilder builder,
  List<Widget> actions = const [],
  bool dismissible = true,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    isDismissible: dismissible,
    enableDrag: dismissible,
    constraints: const BoxConstraints(maxWidth: FmwSizes.maxContentWidth),
    builder: (sheetContext) => FmwSheetBody(title: title, actions: actions, child: builder(sheetContext)),
  );
}

class FmwSheetBody extends StatelessWidget {
  const FmwSheetBody({super.key, required this.title, required this.child, this.actions = const []});

  final String title;
  final Widget child;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final maxH = MediaQuery.sizeOf(context).height * 0.9;
    return Semantics(
      scopesRoute: true,
      explicitChildNodes: true,
      namesRoute: true,
      label: title,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxH),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: FmwSpacing.s3),
            const ExcludeSemantics(
              child: Center(
                child: SizedBox(
                  width: 32,
                  height: 4,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: FmwColors.edge,
                      borderRadius: BorderRadius.all(Radius.circular(2)),
                    ),
                  ),
                ),
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(FmwSpacing.s4, FmwSpacing.s6, FmwSpacing.s4, FmwSpacing.s4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(header: true, child: Text(title, style: FmwType.title2)),
                    const SizedBox(height: FmwSpacing.s4),
                    child,
                  ],
                ),
              ),
            ),
            if (actions.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(FmwSpacing.s4, FmwSpacing.s2, FmwSpacing.s4, FmwSpacing.s4),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < actions.length; i++) ...[
                      if (i > 0) const SizedBox(height: FmwSpacing.s2),
                      actions[i],
                    ],
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Convenience close button for sheets.
class FmwSheetClose extends StatelessWidget {
  const FmwSheetClose({super.key});

  @override
  Widget build(BuildContext context) => FmwButton(
    label: AppLocalizations.of(context).sheetClose,
    kind: FmwButtonKind.text,
    onPressed: () => Navigator.of(context).pop(),
  );
}
