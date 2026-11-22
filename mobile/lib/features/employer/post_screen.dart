import 'package:flutter/material.dart';

import '../../core/icons.dart';
import '../../core/labels.dart';
import '../../core/tokens.dart';
import '../../core/typography.dart';
import '../../data/models.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/fmw_button.dart';
import '../../widgets/fmw_chip.dart';
import '../../widgets/fmw_snackbar.dart';
import '../../widgets/fmw_stepper.dart';
import '../../widgets/fmw_text_field.dart';
import '../../widgets/fmw_top_bar.dart';
import '../../widgets/screen_frame.dart';

/// E03 Post a job (UX 2.9): placeholder form built from the real components.
/// Nothing is sent anywhere. The stepper cap logic follows the UX rules: the
/// "+" disables at the cap and the reason is on screen; an untouched backup
/// default drops by one with a visible note.
class PostScreen extends StatefulWidget {
  const PostScreen({super.key});

  @override
  State<PostScreen> createState() => _PostScreenState();
}

class _PostScreenState extends State<PostScreen> {
  static const int _cap = 5; // new-employer total (config in the real app)

  JobCategory? _category = JobCategory.catering;
  bool _today = false;
  int _needed = 2;
  int _backups = 0;
  bool _backupsTouched = false;
  bool _backupNote = false;
  final TextEditingController _title = TextEditingController();
  final TextEditingController _pay = TextEditingController();

  @override
  void dispose() {
    _title.dispose();
    _pay.dispose();
    super.dispose();
  }

  int get _total => _needed + _backups;

  void _setNeeded(int v) {
    setState(() {
      _needed = v < 1 ? 1 : v;
      _backupNote = false;
      if (!_backupsTouched) {
        final def = _needed >= 3 ? 1 : 0;
        final fit = (_cap - _needed).clamp(0, def);
        _backupNote = fit < def;
        _backups = fit;
      }
    });
  }

  void _setBackups(int v) {
    setState(() {
      _backupsTouched = true;
      _backupNote = false;
      _backups = v < 0 ? 0 : v;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final atCap = _total >= _cap;
    return ScreenFrame(
      topBar: FmwTopBar.title(title: l.postTitle),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(FmwSizes.screenMargin, FmwSpacing.s2, FmwSizes.screenMargin, FmwSpacing.s6),
        children: [
          Semantics(header: true, child: Text(l.postWhatWork, style: FmwType.title3)),
          const SizedBox(height: FmwSpacing.s2),
          Wrap(
            spacing: FmwSpacing.s2,
            children: [
              for (final c in JobCategory.values)
                FmwFilterChip(
                  label: c.label(l),
                  icon: FmwIcons.forCategory(c),
                  selected: _category == c,
                  onSelected: (_) => setState(() => _category = c),
                ),
            ],
          ),
          const SizedBox(height: FmwSpacing.s4),
          FmwTextField(label: l.postJobTitle, hint: l.postJobTitleHint, controller: _title),
          const SizedBox(height: FmwSpacing.s4),
          Text(l.postWhen, style: FmwType.secondaryStrong.copyWith(color: FmwColors.ink2)),
          Wrap(
            spacing: FmwSpacing.s2,
            children: [
              FmwFilterChip(label: l.timeToday, selected: _today, onSelected: (_) => setState(() => _today = true)),
              FmwFilterChip(
                label: l.timeTomorrow,
                selected: !_today,
                onSelected: (_) => setState(() => _today = false),
              ),
            ],
          ),
          const SizedBox(height: FmwSpacing.s2),
          FmwTextField(label: l.postPay, controller: _pay, prefixText: l.moneyRs, digitsOnly: true, large: true),
          Wrap(
            spacing: FmwSpacing.s2,
            children: [
              for (final v in const [700, 800, 1000])
                FmwFilterChip(
                  label: l.postPayHintChip(v),
                  selected: _pay.text == '$v',
                  onSelected: (_) => setState(() => _pay.text = '$v'),
                ),
            ],
          ),
          const SizedBox(height: FmwSpacing.s4),
          FmwStepper(label: l.postWorkersNeeded, value: _needed, min: 1, canIncrease: !atCap, onChanged: _setNeeded),
          FmwStepper(label: l.postBackups, value: _backups, canIncrease: !atCap, onChanged: _setBackups),
          Text(l.postBackupsNote, style: FmwType.secondary),
          const SizedBox(height: FmwSpacing.s2),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(FmwIcons.users, size: FmwSizes.icon, color: FmwColors.ink),
              const SizedBox(width: FmwSpacing.s2),
              Expanded(child: Text(l.postCapLine(_cap, _total), style: FmwType.secondaryStrong)),
            ],
          ),
          if (_backupNote) ...[const SizedBox(height: FmwSpacing.s2), _InfoRow(text: l.postBackupsAutoNote(_cap))],
          if (atCap) ...[const SizedBox(height: FmwSpacing.s2), _InfoRow(text: l.postCapReached(_cap))],
          const SizedBox(height: FmwSpacing.s6),
          FmwButton(label: l.postPreview, onPressed: () => showFmwSnack(context, l.snackShellOnly)),
        ],
      ),
    );
  }
}

/// Neutral information row (info icon, info colour, never employer blue).
class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(color: FmwColors.infoTint, borderRadius: BorderRadius.circular(FmwRadii.sm)),
      child: Padding(
        padding: const EdgeInsets.all(FmwSpacing.s3),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(FmwIcons.info, size: FmwSizes.icon, color: FmwColors.info),
            const SizedBox(width: FmwSpacing.s2),
            Expanded(
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: '${l.noteWord}  ',
                      style: FmwType.bodyStrong.copyWith(color: FmwColors.info),
                    ),
                    TextSpan(
                      text: text,
                      style: FmwType.body.copyWith(color: FmwColors.info),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
