import 'package:flutter/material.dart';

import '../../../core/format.dart';
import '../../../core/icons.dart';
import '../../../core/tokens.dart';
import '../../../core/typography.dart';
import '../../../l10n/app_localizations.dart';
import '../../../widgets/fmw_ink_well.dart';
import '../../../widgets/fmw_sheet.dart';
import 'post_logic.dart';

/// One 30 minute row of the time sheet.
class TimeSlot {
  const TimeSlot({required this.minutes, required this.enabled, this.tomorrow = false});

  /// Minutes after midnight, India time.
  final int minutes;
  final bool enabled;

  /// The row is after midnight of the start day ("4:00 AM tomorrow").
  final bool tomorrow;
}

/// All 48 start slots of a day; slots before the earliest allowed start are
/// kept but disabled and say "Too soon" (UX 2.9.1).
List<TimeSlot> startSlots(PostRules rules, DateTime nowUtc, DateTime day) => [
  for (var m = 0; m < 24 * 60; m += 30) TimeSlot(minutes: m, enabled: rules.slotAllowed(nowUtc, day, m)),
];

/// End slots: from 30 minutes after the start up to 24 hours later, wrapping
/// past midnight with "tomorrow" on those rows.
List<TimeSlot> endSlots(PostRules rules, int startMin) => [
  for (var off = 30; off <= 24 * 60; off += 30)
    TimeSlot(minutes: (startMin + off) % (24 * 60), enabled: off <= rules.maxMinutes, tomorrow: startMin + off >= 24 * 60),
];

/// Opens the slot list as a bottom sheet and returns the chosen minutes.
Future<int?> showTimeSlotSheet({
  required BuildContext context,
  required String title,
  required List<TimeSlot> slots,
  required int? selected,
}) {
  return showFmwSheet<int>(
    context: context,
    title: title,
    builder: (sheetContext) => _SlotList(slots: slots, selected: selected),
    actions: const [FmwSheetClose()],
  );
}

class _SlotList extends StatefulWidget {
  const _SlotList({required this.slots, required this.selected});
  final List<TimeSlot> slots;
  final int? selected;

  @override
  State<_SlotList> createState() => _SlotListState();
}

class _SlotListState extends State<_SlotList> {
  final GlobalKey _selectedKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _selectedKey.currentContext;
      if (ctx != null) Scrollable.ensureVisible(ctx, alignment: 0.3);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    var selectedUsed = false;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final s in widget.slots)
          Builder(
            builder: (context) {
              final isSelected = !selectedUsed && s.minutes == widget.selected;
              if (isSelected) selectedUsed = true;
              final time = FmwFormat.time(Ist.clock(s.minutes));
              final label = s.tomorrow ? l.postSlotTomorrow(time) : time;
              final spoken = !s.enabled
                  ? l.postSlotSemanticsTooSoon(label)
                  : (isSelected ? l.postSlotSemanticsSelected(label) : l.postSlotSemantics(label));
              return Semantics(
                key: isSelected ? _selectedKey : null,
                button: true,
                enabled: s.enabled,
                selected: isSelected,
                label: spoken,
                excludeSemantics: true,
                onTap: s.enabled ? () => Navigator.of(context).pop(s.minutes) : null,
                child: FmwInkWell(
                  onTap: s.enabled ? () => Navigator.of(context).pop(s.minutes) : null,
                  radius: FmwRadii.sm,
                  overlay: FmwColors.pressOverlayOnLight,
                  builder: (context, _) => ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: FmwSizes.tapTarget),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: FmwSpacing.s2, vertical: FmwSpacing.s2),
                      child: Row(
                        children: [
                          SizedBox(
                            width: FmwSizes.icon,
                            child: isSelected ? const Icon(FmwIcons.check, size: FmwSizes.icon, color: FmwColors.ink) : null,
                          ),
                          const SizedBox(width: FmwSpacing.s3),
                          Expanded(
                            child: Text(
                              label,
                              style: FmwType.body.copyWith(color: s.enabled ? FmwColors.ink : FmwColors.disabledFg),
                            ),
                          ),
                          if (!s.enabled) Text(l.postSlotTooSoon, style: FmwType.secondaryStrong.copyWith(color: FmwColors.muted)),
                          if (isSelected) Text(l.postSlotSelected, style: FmwType.secondaryStrong),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
      ],
    );
  }
}
