import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../app/router.dart';
import '../../app/session.dart';
import '../../core/app_config.dart';
import '../../core/icons.dart';
import '../../core/mode.dart';
import '../../core/safe_report.dart';
import '../../core/tokens.dart';
import '../../core/typography.dart';
import '../../data/identity/api_error.dart';
import '../../data/identity/models.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/fmw_button.dart';
import '../../widgets/fmw_sheet.dart';
import '../../widgets/leave_dialog.dart';
import '../../widgets/onboarding_scaffold.dart';
import '../../widgets/status_banner.dart';
import '../auth/error_text.dart';
import 'dob_rules.dart';

/// S05 Date of birth, asked once. Three numeric boxes, no calendar picker.
class DobScreen extends ConsumerStatefulWidget {
  const DobScreen({super.key});

  @override
  ConsumerState<DobScreen> createState() => _DobScreenState();
}

class _DobScreenState extends ConsumerState<DobScreen> {
  final _day = TextEditingController();
  final _month = TextEditingController();
  final _year = TextEditingController();
  final _fDay = FocusNode();
  final _fMonth = FocusNode();
  final _fYear = FocusNode();
  DobCheck? _shown;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _fMonth.onKeyEvent = (n, e) => _backspace(e, _month, _fDay);
    _fYear.onKeyEvent = (n, e) => _backspace(e, _year, _fMonth);
    for (final c in [_day, _month, _year]) {
      c.addListener(() => setState(() {}));
    }
  }

  KeyEventResult _backspace(KeyEvent e, TextEditingController c, FocusNode previous) {
    if (e is KeyDownEvent && e.logicalKey == LogicalKeyboardKey.backspace && c.text.isEmpty) {
      previous.requestFocus();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  void dispose() {
    for (final c in [_day, _month, _year]) {
      c.dispose();
    }
    for (final f in [_fDay, _fMonth, _fYear]) {
      f.dispose();
    }
    super.dispose();
  }

  DateTime _now() => ref.read(clockProvider)();

  void _typed(TextEditingController c, int len, FocusNode? next) {
    // Extra digits (a paste, or fast typing before the focus has moved) flow
    // on into the following boxes instead of being lost.
    if (c.text.length > len) {
      final extra = c.text.substring(len);
      c.value = TextEditingValue(
        text: c.text.substring(0, len),
        selection: TextSelection.collapsed(offset: len),
      );
      if (c == _day) {
        _month.text = extra;
        _typed(_month, 2, _fYear);
        return;
      }
      if (c == _month) {
        _year.text = extra.length > 4 ? extra.substring(0, 4) : extra;
        _typed(_year, 4, null);
        return;
      }
    }
    if (c == _year && c.text.length > len) {
      c.value = TextEditingValue(text: c.text.substring(0, len), selection: const TextSelection.collapsed(offset: 4));
    }
    if (c.text.length == len) next?.requestFocus();
    setState(() {
      _shown = null;
      _error = null;
    });
    if (_day.text.length == 2 && _month.text.length == 2 && _year.text.length == 4) _validate();
  }

  bool _validate() {
    final r = checkDob(_day.text, _month.text, _year.text, _now());
    setState(() => _shown = r == DobCheck.ok ? null : r);
    return r == DobCheck.ok;
  }

  Future<void> _continue() async {
    if (!_validate()) return;
    final dob = DateTime(int.parse(_year.text), int.parse(_month.text), int.parse(_day.text));
    final l = AppLocalizations.of(context);
    final spelled = DateFormat('d MMMM y', 'en').format(dob);
    final yes = await showFmwSheet<bool>(
      context: context,
      title: l.dobConfirmTitle,
      builder: (_) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(spelled, style: FmwType.title1),
          const SizedBox(height: FmwSpacing.s2),
          Text(l.dobConfirmBody, style: FmwType.body),
        ],
      ),
      actions: [
        FmwButton(label: l.dobConfirmYes, onPressed: () => Navigator.of(context).pop(true)),
        const SizedBox(height: FmwSpacing.s2),
        FmwButton(
          label: l.dobConfirmNo,
          kind: FmwButtonKind.secondary,
          onPressed: () => Navigator.of(context).pop(false),
        ),
      ],
    );
    if (yes != true || !mounted) return;
    ref.read(onboardingDraftProvider.notifier).setDob(dob);
    if (isAdult(dob, _now().toUtc())) {
      context.push(Routes.role);
      return;
    }
    await _recordUnderAge(dob);
  }

  /// The date is saved only by complete_onboarding. For an under 18 date the
  /// server must still record the refusal (so a second try cannot succeed),
  /// so one call is made with an empty name: the age check runs first and
  /// nothing is written.
  Future<void> _recordUnderAge(DateTime dob) async {
    final l = AppLocalizations.of(context);
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final r = await ref
          .read(identityApiProvider)
          .completeOnboarding(OnboardingInput(mode: AppMode.seeker, displayName: '', dateOfBirth: dob));
      if (!mounted) return;
      if (r == WriteResult.ageNotEligible) {
        ref.read(sessionProvider.notifier).markUnder18();
      } else {
        context.push(Routes.role);
      }
    } on ApiError catch (e, s) {
      if (!mounted) return;
      if (e.code == ApiErrorCode.invalidName) {
        // The server thinks this date is 18 or older: carry on.
        context.push(Routes.role);
      } else {
        if (e.code != ApiErrorCode.network) reportCaught(ref.read(crashReporterProvider), e, s, source: 'dob');
        setState(() => _error = errorMessage(l, e));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _leave() async {
    final l = AppLocalizations.of(context);
    final go = await showFmwConfirm(
      context,
      title: l.onboardingLeaveTitle,
      body: l.onboardingLeaveBody,
      stayLabel: l.onboardingLeaveStay,
      goLabel: l.onboardingLeaveGo,
    );
    if (go && mounted) await ref.read(sessionProvider.notifier).logout();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final shownError = switch (_shown) {
      DobCheck.incomplete => l.dobErrIncomplete,
      DobCheck.notADate => l.dobErrDate,
      DobCheck.future => l.dobErrFuture,
      DobCheck.tooOld => l.dobErrYear,
      _ => null,
    };
    return OnboardingScaffold(
      title: l.dobTitle,
      onSystemBack: _leave,
      primaryLabel: l.dobCta,
      onPrimary: _saving ? null : _continue,
      loading: _saving,
      errorMessage: _error,
      children: [
        Text(l.dobIntro, style: FmwType.body),
        const SizedBox(height: FmwSpacing.s4),
        Semantics(
          container: true,
          label: l.dobGroupSemantics,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _DateBox(
                label: l.dobDay,
                hint: l.dobHintDay,
                controller: _day,
                focus: _fDay,
                length: 2,
                autofocus: true,
                enabled: !_saving,
                onChanged: () => _typed(_day, 2, _fMonth),
              ),
              const SizedBox(width: FmwSpacing.s3),
              _DateBox(
                label: l.dobMonth,
                hint: l.dobHintMonth,
                controller: _month,
                focus: _fMonth,
                length: 2,
                enabled: !_saving,
                onChanged: () => _typed(_month, 2, _fYear),
              ),
              const SizedBox(width: FmwSpacing.s3),
              _DateBox(
                label: l.dobYear,
                hint: l.dobHintYear,
                controller: _year,
                focus: _fYear,
                length: 4,
                wide: true,
                enabled: !_saving,
                onChanged: () => _typed(_year, 4, null),
              ),
            ],
          ),
        ),
        if (shownError != null) ...[
          const SizedBox(height: FmwSpacing.s2),
          Semantics(
            liveRegion: true,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(FmwIcons.error, size: 16, color: FmwColors.danger),
                const SizedBox(width: FmwSpacing.s1),
                Expanded(
                  child: Text(shownError, style: FmwType.secondary.copyWith(color: FmwColors.danger)),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: FmwSpacing.s6),
        InfoNote(title: l.dobWhyTitle, body: l.dobWhyBody(AppConfig.appName)),
      ],
    );
  }
}

/// One fixed-width numeric box with its label above. Digits clamp at 1.5x text
/// scale (the box geometry is fixed); the label keeps growing.
class _DateBox extends StatelessWidget {
  const _DateBox({
    required this.label,
    required this.hint,
    required this.controller,
    required this.focus,
    required this.length,
    required this.onChanged,
    this.wide = false,
    this.autofocus = false,
    this.enabled = true,
  });

  final String label;
  final String hint;
  final TextEditingController controller;
  final FocusNode focus;
  final int length;
  final bool wide;
  final bool autofocus;
  final bool enabled;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    return Flexible(
      flex: wide ? 3 : 2,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: FmwType.secondaryStrong.copyWith(color: FmwColors.ink2)),
          const SizedBox(height: FmwSpacing.s1),
          MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.5,
            child: SizedBox(
              height: FmwSizes.input,
              child: Semantics(
                textField: true,
                label: '$label, $hint',
                excludeSemantics: true,
                child: TextField(
                  controller: controller,
                  focusNode: focus,
                  enabled: enabled,
                  autofocus: autofocus,
                  keyboardType: TextInputType.number,
                  autocorrect: false,
                  enableSuggestions: false,
                  enableIMEPersonalizedLearning: false,
                  textInputAction: TextInputAction.next,
                  textAlign: TextAlign.center,
                  style: FmwType.title2,
                  cursorColor: FmwColors.ink,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(8)],
                  onChanged: (_) => onChanged(),
                  decoration: InputDecoration(
                    hintText: hint,
                    hintStyle: FmwType.title2.copyWith(color: FmwColors.disabledFg),
                    filled: true,
                    fillColor: FmwColors.card,
                    contentPadding: const EdgeInsets.symmetric(horizontal: FmwSpacing.s2, vertical: FmwSpacing.s4),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
