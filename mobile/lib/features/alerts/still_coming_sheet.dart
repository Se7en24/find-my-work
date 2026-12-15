import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/alerts_providers.dart';
import '../../app/work_providers.dart';
import '../../core/tokens.dart';
import '../../core/typography.dart';
import '../../data/identity/api_error.dart';
import '../../data/work/work_models.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/fmw_button.dart';
import '../../widgets/fmw_sheet.dart';
import '../../widgets/status_banner.dart';
import '../work/work_common.dart';

/// Hours before the start of a job: the "cancel before" line (the early and
/// late line, D15) and the time the employer may use a backup (the "No reply"
/// flag, D31 item 3, config `reminders.flag_hours_before`). The server does not
/// send the flag time yet, so the phone shows the configured default.
const int stillComingEarlyHours = 24;
const int stillComingFlagHours = 18;

enum StillComingResult { yes, cannot }

/// K16 "Still coming?" (UX 5.2). The same action and server call as the
/// "Yes, I'm coming" button on the booking page. No action inside the push:
/// the answer is always given here, with the deadline in front of the person.
class StillComingSheet extends ConsumerStatefulWidget {
  const StillComingSheet({super.key, required this.app});

  final MyApplication app;

  @override
  ConsumerState<StillComingSheet> createState() => _StillComingSheetState();
}

class _StillComingSheetState extends ConsumerState<StillComingSheet> {
  bool _busy = false;
  String? _error;

  Future<void> _yes() async {
    if (_busy) return;
    final l = AppLocalizations.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    final e = await ref.read(myJobsProvider.notifier).confirmComing(widget.app.id);
    if (!mounted) return;
    if (e == null || e.code == ApiErrorCode.invalidState) {
      Navigator.of(context).pop(StillComingResult.yes);
      return;
    }
    setState(() {
      _busy = false;
      _error = e.code == ApiErrorCode.network ? l.commonNoInternetKept : l.stillComingError;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final app = widget.app;
    final off = ref.watch(pushProvider.select((s) => s.loaded && !s.on));
    final early = app.startAt.subtract(const Duration(hours: stillComingEarlyHours));
    final flag = app.startAt.subtract(const Duration(hours: stillComingFlagHours));
    return FmwSheetBody(
      title: l.stillComingTitle,
      actions: [
        if (_error != null) StatusBanner(message: _error!),
        FmwButton(label: l.stillComingYes, loading: _busy, onPressed: _yes),
        FmwButton(
          label: l.stillComingNo,
          kind: FmwButtonKind.secondary,
          onPressed: _busy ? null : () => Navigator.of(context).pop(StillComingResult.cannot),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l.stillComingJobLine(app.title, whenShort(app.startAt)), style: FmwType.bodyStrong),
          if (app.employerName.isNotEmpty) Text(app.employerName, style: FmwType.secondary),
          const SizedBox(height: FmwSpacing.s3),
          Text(l.stillComingEarly(whenShort(early)), style: FmwType.body),
          const SizedBox(height: FmwSpacing.s2),
          Text(l.stillComingAnswerBy(whenShort(flag)), style: FmwType.body),
          if (off) ...[
            const SizedBox(height: FmwSpacing.s2),
            Text(l.stillComingAlertsOff(whenShort(flag)), style: FmwType.secondaryStrong),
          ],
        ],
      ),
    );
  }
}
