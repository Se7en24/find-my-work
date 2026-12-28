import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/safety_providers.dart';
import '../../app/work_providers.dart';
import '../../data/safety/safety_api.dart';
import '../safety/safety_menu.dart';
import '../../core/tokens.dart';
import '../../core/typography.dart';
import '../../data/identity/api_error.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/fmw_button.dart';
import '../../widgets/fmw_chip.dart';
import '../../widgets/fmw_sheet.dart';
import '../../widgets/status_banner.dart';
import '../work/work_common.dart';
import 'rating_parts.dart';

/// What the sheet ended with.
enum RatingResult { sent, closed, already, notRateable }

/// K10 and E13: rate one slot (UX 3.3). Five stars, one optional positive tag at
/// 4 and 5 stars, the privacy and "cannot change" lines, no free text. The write is
/// never queued: offline keeps the choice on screen and says so.
class RatingSheet extends ConsumerStatefulWidget {
  const RatingSheet({
    super.key,
    required this.applicationId,
    required this.subject,
    required this.jobLine,
    required this.until,
    required this.forWorker,
    this.progress,
    this.reportJobId,
  });

  /// The worker's rating of an employer: the job the Report line (1 or 2 stars) reports. Null hides the line.
  final String? reportJobId;

  final String applicationId;

  /// The employer label (a worker rating) or the worker's first name and initial.
  final String subject;
  final String jobLine;
  final DateTime until;

  /// The rater is the worker: the tags are the employer ones.
  final bool forWorker;

  /// "2 of 3" for an employer rating several workers in a row.
  final ({int n, int total})? progress;

  @override
  ConsumerState<RatingSheet> createState() => _RatingSheetState();
}

class _RatingSheetState extends ConsumerState<RatingSheet> {
  int _stars = 0;
  String? _tag;
  bool _busy = false;
  String? _error;
  RatingResult? _blocked;

  Future<void> _send() async {
    if (_busy || _stars == 0) return;
    final l = AppLocalizations.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(workApiProvider).submitRating(widget.applicationId, _stars, tag: _stars >= 4 ? _tag : null);
      if (mounted) Navigator.of(context).pop(RatingResult.sent);
    } on ApiError catch (e) {
      if (!mounted) return;
      switch (e.code) {
        case ApiErrorCode.ratingWindowClosed:
          setState(() {
            _busy = false;
            _blocked = RatingResult.closed;
            _error = l.rateClosed;
          });
        case ApiErrorCode.alreadyRated:
          setState(() {
            _busy = false;
            _blocked = RatingResult.already;
            _error = l.rateAlready;
          });
        case ApiErrorCode.notRateable || ApiErrorCode.notFound || ApiErrorCode.invalidState:
          setState(() {
            _busy = false;
            _blocked = RatingResult.notRateable;
            _error = l.rateNotAvailable;
          });
        default:
          setState(() {
            _busy = false;
            _error = e.code == ApiErrorCode.network ? l.noInternetSend : l.rateError;
          });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final tags = widget.forWorker ? workerSideTags : employerSideTags;
    final blocked = _blocked != null;
    return FmwSheetBody(
      title: l.rateTitle(widget.subject),
      onClose: _busy ? () {} : () => Navigator.of(context).pop(_blocked),
      closeLabel: l.commonClose,
      actions: [
        if (_error != null) StatusBanner(message: _error!),
        if (blocked)
          FmwButton(label: l.sheetClose, onPressed: () => Navigator.of(context).pop(_blocked))
        else ...[
          FmwButton(
            label: l.rateSend,
            loading: _busy,
            onPressed: _stars == 0 ? null : _send,
            disabledReason: _stars == 0 ? l.rateChoose : null,
          ),
          FmwButton(label: l.rateNotNow, kind: FmwButtonKind.text, onPressed: _busy ? null : () => Navigator.of(context).pop()),
        ],
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.progress != null) Text(l.rateProgress(widget.progress!.n, widget.progress!.total), style: FmwType.secondary),
          Text(widget.jobLine, style: FmwType.body),
          const SizedBox(height: FmwSpacing.s3),
          StarPicker(value: _stars, onChanged: _busy || blocked ? null : (v) => setState(() => _stars = v)),
          const SizedBox(height: FmwSpacing.s1),
          Text(_stars == 0 ? l.rateChoose : l.rateValue(_stars, starWord(l, _stars)), style: FmwType.secondaryStrong),
          if (_stars > 0 && _stars <= 2 && !blocked && widget.reportJobId != null && ref.watch(reportsOnProvider)) ...[
            const SizedBox(height: FmwSpacing.s3),
            Text(l.rateProblem, style: FmwType.body),
            Align(
              alignment: Alignment.centerLeft,
              child: FmwButton(
                label: l.rateProblemButton,
                kind: FmwButtonKind.text,
                expand: false,
                onPressed: _busy
                    ? null
                    : () => runReportFlow(context, ref, target: ReportTarget.job, targetId: widget.reportJobId!, forWorker: true),
              ),
            ),
          ],
          if (_stars >= 4 && !blocked) ...[
            const SizedBox(height: FmwSpacing.s3),
            Text(l.rateTagsTitle, style: FmwType.secondaryStrong),
            const SizedBox(height: FmwSpacing.s2),
            Wrap(
              spacing: FmwSpacing.s2,
              runSpacing: FmwSpacing.s2,
              children: [
                for (final t in tags)
                  FmwFilterChip(
                    label: t.label(l),
                    selected: _tag == t.slug,
                    onSelected: _busy ? null : (_) => setState(() => _tag = _tag == t.slug ? null : t.slug),
                  ),
              ],
            ),
          ],
          const SizedBox(height: FmwSpacing.s3),
          Text(l.ratePrivate(widget.subject, whenDated(widget.until)), style: FmwType.body),
          const SizedBox(height: FmwSpacing.s1),
          Text(l.rateFinal, style: FmwType.bodyStrong),
        ],
      ),
    );
  }
}

/// Opens the sheet over the current screen; null when it was left with Not now.
Future<RatingResult?> showRatingSheet(
  BuildContext context, {
  required String applicationId,
  required String subject,
  required String jobLine,
  required DateTime until,
  required bool forWorker,
  ({int n, int total})? progress,
  String? reportJobId,
}) => showWorkSheet<RatingResult>(
  context,
  dismissible: false,
  builder: (_) => RatingSheet(
    applicationId: applicationId,
    subject: subject,
    jobLine: jobLine,
    until: until,
    forWorker: forWorker,
    progress: progress,
    reportJobId: reportJobId,
  ),
);
