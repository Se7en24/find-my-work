import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../app/providers.dart';
import '../../app/session.dart';
import '../../core/format.dart';
import '../../core/icons.dart';
import '../../core/mode.dart';
import '../../core/safe_report.dart';
import '../../core/tokens.dart';
import '../../core/typography.dart';
import '../../data/identity/api_error.dart';
import '../../data/work/work_models.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/fmw_ink_well.dart';

/// A slice 4 sheet. It covers the tab bar, and it closes by itself when the
/// space is switched so nothing unsent crosses over (D19, UX 2.19.0).
Future<T?> showWorkSheet<T>(BuildContext context, {required WidgetBuilder builder, bool dismissible = true}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    useRootNavigator: true,
    isDismissible: dismissible,
    enableDrag: dismissible,
    constraints: const BoxConstraints(maxWidth: FmwSizes.maxContentWidth),
    builder: (ctx) => _SpaceBound(child: builder(ctx)),
  );
}

class _SpaceBound extends ConsumerWidget {
  const _SpaceBound({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen<AppMode>(modeProvider, (_, _) {
      final route = ModalRoute.of(context);
      if (route != null && route.isActive) Navigator.of(context).removeRoute(route);
    });
    return child;
  }
}

/// "Mon 9 PM" in Kottayam time.
String whenShort(DateTime instant) {
  final w = FmwFormat.ist(instant);
  return '${DateFormat('EEE').format(w)} ${FmwFormat.time(w)}';
}

/// "today", "tomorrow" or "Sat 23 Nov" for the rescue day (`YYYY-MM-DD`, IST).
String rescueDayWord(AppLocalizations l, DateTime now, String ymd) {
  final d = DateTime.tryParse(ymd);
  if (d == null) return ymd;
  final today = FmwFormat.ist(now);
  final diff = DateTime(d.year, d.month, d.day).difference(DateTime(today.year, today.month, today.day)).inDays;
  if (diff == 0) return l.rescueDayToday;
  if (diff == 1) return l.rescueDayTomorrow;
  return FmwFormat.date(d);
}

/// The rescue line for a booked worker whose job was cancelled, or who was
/// removed, less than 24 hours before the start (display only, S5a-Q30).
String? rescueText(AppLocalizations l, MyApplication a, DateTime now) {
  final day = a.rescueDay;
  if (day == null || a.bucket != MyBucket.closed) return null;
  return l.rescueLine(rescueDayWord(l, now, day));
}

/// "Wed 16 Dec 9 PM": a deadline a week away needs its date, a weekday alone would read as today.
String whenDated(DateTime instant) {
  final w = FmwFormat.ist(instant);
  return '${DateFormat('EEE d MMM').format(w)} ${FmwFormat.time(w)}';
}

/// "just now", "10 minutes ago", "3 hours ago".
String agoText(AppLocalizations l, DateTime now, DateTime then) {
  final m = now.difference(then).inMinutes;
  if (m < 1) return l.timeAgoJustNow;
  if (m < 60) return l.timeAgoMinutes(m);
  return l.timeAgoHours(m ~/ 60);
}

/// One required choice out of a few (cancel and remove reasons): a radio group
/// of 48 dp rows with a check, never colour alone.
class ReasonList<T> extends StatelessWidget {
  const ReasonList({
    super.key,
    required this.groupLabel,
    required this.options,
    required this.labelOf,
    required this.selected,
    required this.onSelected,
  });

  final String groupLabel;
  final List<T> options;
  final String Function(T) labelOf;
  final T? selected;
  final ValueChanged<T>? onSelected;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: groupLabel,
      child: Column(
        children: [
          for (final o in options)
            Semantics(
              inMutuallyExclusiveGroup: true,
              checked: selected == o,
              button: true,
              label: labelOf(o),
              excludeSemantics: true,
              onTap: onSelected == null ? null : () => onSelected!(o),
              child: FmwInkWell(
                onTap: onSelected == null ? null : () => onSelected!(o),
                radius: FmwRadii.sm,
                overlay: FmwColors.pressOverlayOnLight,
                builder: (context, _) => ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: FmwSizes.tapTarget),
                  child: Row(
                    children: [
                      SizedBox(
                        width: FmwSizes.icon + FmwSpacing.s2,
                        child: selected == o
                            ? const Icon(FmwIcons.check, size: FmwSizes.icon, color: FmwColors.ink)
                            : null,
                      ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: FmwSpacing.s2),
                          child: Text(labelOf(o), style: selected == o ? FmwType.bodyStrong : FmwType.body),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// An icon beside a plain sentence (the notes and lock rows).
class NoteRow extends StatelessWidget {
  const NoteRow({super.key, required this.text, this.icon = FmwIcons.info, this.color = FmwColors.muted, this.spoken});

  final String text;
  final IconData icon;
  final Color color;

  /// What a screen reader says instead of [text].
  final String? spoken;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: spoken,
      excludeSemantics: spoken != null,
      child: Padding(
        padding: const EdgeInsets.only(top: FmwSpacing.s2),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Icon(icon, size: 16, color: color),
            ),
            const SizedBox(width: FmwSpacing.s2),
            Expanded(
              child: Text(text, style: FmwType.secondary.copyWith(color: color)),
            ),
          ],
        ),
      ),
    );
  }
}

/// The UI side of a failed write: an ended session goes to the login path and
/// an unexpected failure is reported by code only.
void reportUiError(WidgetRef ref, ApiError e, StackTrace s, String source) {
  if (e.code == ApiErrorCode.unauthorized) {
    unawaited(ref.read(sessionProvider.notifier).refresh().catchError((Object _) {}));
  } else if (e.code == ApiErrorCode.server || e.code == ApiErrorCode.unknown) {
    reportCaught(ref.read(crashReporterProvider), e, s, source: source);
  }
}
