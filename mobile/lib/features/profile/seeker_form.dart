import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/session.dart';
import '../../core/icons.dart';
import '../../core/labels.dart';
import '../../core/safe_report.dart';
import '../../core/tokens.dart';
import '../../core/typography.dart';
import '../../data/identity/api_error.dart';
import '../../data/identity/models.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/fmw_chip.dart';
import '../../widgets/fmw_ink_well.dart';
import '../../widgets/fmw_text_field.dart';
import '../../widgets/onboarding_scaffold.dart';
import '../auth/error_text.dart';
import 'profile_rules.dart';

@immutable
class SeekerFormValue {
  const SeekerFormValue({required this.name, required this.area, required this.skills, required this.radiusKm});
  final String name;
  final Area area;
  final List<String> skills;
  final int radiusKm;
}

/// K01 seeker details. [setup] is the one-time setup variant (S21): no name
/// (the name is on the account already) and at least one skill (the server
/// requires it there).
class SeekerProfileForm extends ConsumerStatefulWidget {
  const SeekerProfileForm({
    super.key,
    required this.title,
    required this.submitLabel,
    required this.onSubmit,
    this.setup = false,
    this.onBack,
    this.onSystemBack,
    this.intro,
  });

  final String title;
  final String submitLabel;
  final bool setup;
  final String? intro;
  final VoidCallback? onBack;
  final VoidCallback? onSystemBack;

  /// Saves the profile. Throws [ApiError]; returns the server's refusal otherwise.
  final Future<WriteResult> Function(SeekerFormValue value) onSubmit;

  @override
  ConsumerState<SeekerProfileForm> createState() => _SeekerProfileFormState();
}

class _SeekerProfileFormState extends ConsumerState<SeekerProfileForm> {
  final _name = TextEditingController();
  final _nameFocus = FocusNode();
  Area? _area;
  final Set<String> _skills = {};
  int _radius = 10;
  bool _nameTouched = false;
  bool _saving = false;
  bool _rejected = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _nameFocus.addListener(() {
      if (!_nameFocus.hasFocus && _name.text.isNotEmpty) setState(() => _nameTouched = true);
    });
    _name.addListener(() => setState(() {
      _rejected = false;
    }));
  }

  @override
  void dispose() {
    _name.dispose();
    _nameFocus.dispose();
    super.dispose();
  }

  NameCheck get _nameCheck => widget.setup ? NameCheck.ok : checkPersonName(_name.text);

  bool get _valid => _nameCheck == NameCheck.ok && _area != null && (!widget.setup || _skills.isNotEmpty);

  Future<void> _pickArea() async {
    final a = await context.push<Area>(Routes.area);
    if (a != null && mounted) setState(() => _area = a);
  }

  Future<void> _save() async {
    final area = _area;
    if (!_valid || area == null) return;
    final l = AppLocalizations.of(context);
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final r = await widget.onSubmit(
        SeekerFormValue(
          name: _name.text.trim(),
          area: area,
          skills: _skills.toList(),
          radiusKm: _radius,
        ),
      );
      if (!mounted) return;
      if (r == WriteResult.textRejected) setState(() => _rejected = true);
    } on ApiError catch (e, s) {
      if (!mounted) return;
      if (e.code == ApiErrorCode.server || e.code == ApiErrorCode.unknown) {
        reportCaught(ref.read(crashReporterProvider), e, s, source: 'seeker_form');
      }
      setState(() => _error = e.code == ApiErrorCode.invalidName ? l.seekerNameErrChars : errorMessage(l, e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final slugs = ref.watch(categorySlugsProvider).value ?? knownSkillSlugs;
    final nameError = _rejected
        ? l.seekerNameErrReserved
        : (_nameTouched
              ? switch (_nameCheck) {
                  NameCheck.empty => l.seekerNameErrEmpty,
                  NameCheck.chars => l.seekerNameErrChars,
                  NameCheck.tooLong => l.seekerNameErrLong,
                  NameCheck.ok => null,
                }
              : null);
    final atMax = _skills.length >= maxSkills;
    return OnboardingScaffold(
      title: widget.title,
      onBack: widget.onBack,
      onSystemBack: widget.onSystemBack,
      primaryLabel: widget.submitLabel,
      onPrimary: _valid && !_saving ? _save : null,
      loading: _saving,
      disabledReason: widget.setup ? l.seekerNeedSetup : l.seekerNeed,
      errorMessage: _error,
      children: [
        if (widget.intro != null) ...[Text(widget.intro!, style: FmwType.body), const SizedBox(height: FmwSpacing.s4)],
        if (!widget.setup) ...[
          FmwTextField(
            label: l.seekerNameLabel,
            controller: _name,
            focusNode: _nameFocus,
            plainText: true,
            textCapitalization: TextCapitalization.words,
            enabled: !_saving,
            error: nameError,
            helper: l.seekerNameHelper(maskedName(_name.text).isEmpty ? '-' : maskedName(_name.text)),
          ),
          const SizedBox(height: FmwSpacing.s5),
        ],
        Text(l.seekerAreaLabel, style: FmwType.secondaryStrong.copyWith(color: FmwColors.ink2)),
        const SizedBox(height: FmwSpacing.s1),
        SelectRow(text: _area?.name ?? l.seekerAreaNone, onTap: _saving ? null : _pickArea),
        const SizedBox(height: FmwSpacing.s1),
        Text(l.seekerAreaHelper, style: FmwType.secondary),
        const SizedBox(height: FmwSpacing.s5),
        Semantics(
          container: true,
          explicitChildNodes: true,
          label: l.seekerSkillsSemantics(_skills.length),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l.seekerSkillsLabel, style: FmwType.secondaryStrong.copyWith(color: FmwColors.ink2)),
              Text(widget.setup ? l.seekerSkillsHelperSetup : l.seekerSkillsHelper, style: FmwType.secondary),
              if (atMax) Text(l.seekerSkillsMax, style: FmwType.secondary),
              const SizedBox(height: FmwSpacing.s1),
              Wrap(
                spacing: FmwSpacing.s2,
                children: [
                  for (final slug in slugs)
                    if (skillLabel(l, slug) case final label?)
                      FmwFilterChip(
                        label: label,
                        selected: _skills.contains(slug),
                        onSelected: _saving || (atMax && !_skills.contains(slug))
                            ? null
                            : (on) => setState(() => on ? _skills.add(slug) : _skills.remove(slug)),
                      ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: FmwSpacing.s5),
        Semantics(
          container: true,
          explicitChildNodes: true,
          label: l.seekerRadiusSemantics(_radius),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l.seekerRadiusLabel, style: FmwType.secondaryStrong.copyWith(color: FmwColors.ink2)),
              Text(l.seekerRadiusHelper, style: FmwType.secondary),
              const SizedBox(height: FmwSpacing.s1),
              Wrap(
                spacing: FmwSpacing.s2,
                children: [
                  for (final km in radiusChoices)
                    FmwFilterChip(
                      label: l.seekerRadiusKm(km),
                      selected: _radius == km,
                      onSelected: _saving ? null : (_) => setState(() => _radius = km),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// A tappable field-like row with a chevron (the Area and Pin rows).
class SelectRow extends StatelessWidget {
  const SelectRow({super.key, required this.text, required this.onTap, this.error = false});
  final String text;
  final VoidCallback? onTap;
  final bool error;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: text,
      excludeSemantics: true,
      onTap: onTap,
      child: FmwInkWell(
        onTap: onTap,
        radius: FmwRadii.sm,
        overlay: FmwColors.pressOverlayOnLight,
        builder: (context, _) => ConstrainedBox(
          constraints: const BoxConstraints(minHeight: FmwSizes.input),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: FmwColors.card,
              borderRadius: BorderRadius.circular(FmwRadii.sm),
              border: Border.all(
                color: error ? FmwColors.danger : FmwColors.edge,
                width: error ? FmwBorders.selected : FmwBorders.control,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: FmwSpacing.s4, vertical: FmwSpacing.s3),
              child: Row(
                children: [
                  Expanded(child: Text(text, style: FmwType.body)),
                  const Icon(FmwIcons.chevronRight, size: FmwSizes.icon, color: FmwColors.ink2),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
