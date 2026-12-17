import 'package:flutter/material.dart';

import '../../core/icons.dart';
import '../../core/mode.dart';
import '../../core/tokens.dart';
import '../../core/typography.dart';
import '../../data/work/work_models.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/fmw_button.dart';
import '../work/work_common.dart';

/// The booking that waits for "Still coming?" (the server gives a `flag_at`
/// only while the answer is due), as a card at the top of K08 and K09.
bool stillComingDue(MyApplication a) =>
    a.bucket == MyBucket.confirmed && a.canConfirm && a.confirmedAt == null && a.flagAt != null;

class StillComingCard extends StatelessWidget {
  const StillComingCard({
    super.key,
    required this.app,
    required this.onAnswer,
    this.margin = const EdgeInsets.fromLTRB(FmwSizes.screenMargin, FmwSpacing.s2, FmwSizes.screenMargin, FmwSpacing.s2),
  });

  final EdgeInsets margin;

  final MyApplication app;
  final VoidCallback onAnswer;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Padding(
      padding: margin,
      child: DecoratedBox(
        decoration: BoxDecoration(color: context.fmw.accentTint, borderRadius: BorderRadius.circular(FmwRadii.md)),
        child: Padding(
          padding: const EdgeInsets.all(FmwSpacing.s3),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const ExcludeSemantics(child: Icon(FmwIcons.clock, size: FmwSizes.icon, color: FmwColors.ink)),
                  const SizedBox(width: FmwSpacing.s2),
                  Expanded(child: Semantics(header: true, child: Text(l.stillComingTitle, style: FmwType.bodyStrong))),
                ],
              ),
              const SizedBox(height: FmwSpacing.s1),
              Text(l.stillComingCardBody(app.title, whenShort(app.startAt), whenShort(app.flagAt!)), style: FmwType.body),
              Align(
                alignment: Alignment.centerLeft,
                child: FmwButton(label: l.stillComingCardCta, kind: FmwButtonKind.secondary, expand: false, onPressed: onAnswer),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
