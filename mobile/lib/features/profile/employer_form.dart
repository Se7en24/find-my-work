import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/session.dart';
import '../../core/app_config.dart';
import '../../core/labels.dart';
import '../../core/safe_report.dart';
import '../../core/tokens.dart';
import '../../core/typography.dart';
import '../../data/identity/api_error.dart';
import '../../data/identity/models.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/fmw_chip.dart';
import '../../widgets/fmw_text_field.dart';
import '../../widgets/onboarding_scaffold.dart';
import '../../widgets/status_banner.dart';
import '../auth/error_text.dart';
import 'profile_rules.dart';
import 'seeker_form.dart';

@immutable
class EmployerFormValue {
  const EmployerFormValue({required this.name, required this.type, required this.address, required this.pin});
  final String name;
  final EmployerType type;
  final String address;
  final GeoPoint pin;
}

/// E01 employer details (also the S21 setup variant). The pin is required: the
/// server refuses an employer profile without one.
class EmployerProfileForm extends ConsumerStatefulWidget {
  const EmployerProfileForm({
    super.key,
    required this.title,
    required this.submitLabel,
    required this.onSubmit,
    this.onBack,
    this.onSystemBack,
    this.intro,
    this.initial,
    this.reviewNote,
    this.confirm,
  });

  final String title;
  final String submitLabel;
  final String? intro;

  /// Prefills the form when editing existing details.
  final HiringValues? initial;

  /// The note above the button. Null keeps the sign-up note; empty hides it.
  final String? reviewNote;

  /// Asked before anything is sent; false keeps the person on the form.
  final Future<bool> Function(EmployerFormValue value)? confirm;
  final VoidCallback? onBack;
  final VoidCallback? onSystemBack;
  final Future<WriteResult> Function(EmployerFormValue value) onSubmit;

  @override
  ConsumerState<EmployerProfileForm> createState() => _EmployerProfileFormState();
}

class _EmployerProfileFormState extends ConsumerState<EmployerProfileForm> {
  final _name = TextEditingController();
  final _address = TextEditingController();
  final _nameFocus = FocusNode();
  final _addressFocus = FocusNode();
  EmployerType? _type;
  GeoPoint? _pin;
  bool _nameTouched = false;
  bool _addressTouched = false;
  bool _saving = false;
  bool _rejected = false;
  bool _pinRefused = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    if (initial != null) {
      _name.text = initial.businessName;
      _address.text = initial.addressText;
      _type = initial.type;
      _pin = initial.point;
    }
    _nameFocus.addListener(() {
      if (!_nameFocus.hasFocus && _name.text.isNotEmpty) setState(() => _nameTouched = true);
    });
    _addressFocus.addListener(() {
      if (!_addressFocus.hasFocus && _address.text.isNotEmpty) setState(() => _addressTouched = true);
    });
    _name.addListener(() => setState(() => _rejected = false));
    _address.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _name.dispose();
    _address.dispose();
    _nameFocus.dispose();
    _addressFocus.dispose();
    super.dispose();
  }

  bool get _valid =>
      checkBusinessName(_name.text) == NameCheck.ok &&
      _type != null &&
      checkAddress(_address.text) == AddressCheck.ok &&
      _pin != null;

  Future<void> _pickPin() async {
    final p = await context.push<GeoPoint>(Routes.pin, extra: _pin);
    if (p != null && mounted) {
      setState(() {
        _pin = p;
        _pinRefused = false;
      });
    }
  }

  Future<void> _save() async {
    final type = _type;
    final pin = _pin;
    if (!_valid || type == null || pin == null) return;
    final l = AppLocalizations.of(context);
    final value = EmployerFormValue(name: _name.text.trim(), type: type, address: _address.text.trim(), pin: pin);
    if (widget.confirm != null && !await widget.confirm!(value)) return;
    if (!mounted) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final r = await widget.onSubmit(value);
      if (!mounted) return;
      if (r == WriteResult.textRejected) setState(() => _rejected = true);
    } on ApiError catch (e, s) {
      if (!mounted) return;
      if (e.code == ApiErrorCode.server || e.code == ApiErrorCode.unknown) {
        reportCaught(ref.read(crashReporterProvider), e, s, source: 'employer_form');
      }
      setState(() {
        if (e.code == ApiErrorCode.outsidePilotArea || e.code == ApiErrorCode.invalidLocation) {
          _pinRefused = true;
        } else if (e.code == ApiErrorCode.invalidName) {
          _error = l.employerNameErrEmpty;
        } else {
          _error = errorMessage(l, e);
        }
      });
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final areas = ref.watch(areasProvider).value ?? const <Area>[];
    final pin = _pin;
    final near = pin == null ? null : (nearestArea(areas, pin)?.name ?? AppConfig.area);
    final household = _type == EmployerType.household;
    final gated = ref.watch(publicConfigProvider).value?.approval.required ?? false;
    final note = widget.reviewNote ?? (gated ? l.approvalNoteReview : l.employerNoteReview);

    final nameError = _rejected
        ? l.seekerNameErrReserved
        : (_nameTouched
              ? switch (checkBusinessName(_name.text)) {
                  NameCheck.empty || NameCheck.chars => l.employerNameErrEmpty,
                  NameCheck.tooLong => l.employerNameErrLong,
                  NameCheck.ok => null,
                }
              : null);
    final addressError = _addressTouched
        ? switch (checkAddress(_address.text)) {
            AddressCheck.empty => l.employerAddressErr,
            AddressCheck.tooLong => l.employerAddressErrLong,
            AddressCheck.ok => null,
          }
        : null;

    return OnboardingScaffold(
      title: widget.title,
      onBack: widget.onBack,
      onSystemBack: widget.onSystemBack,
      primaryLabel: widget.submitLabel,
      onPrimary: _valid && !_saving ? _save : null,
      loading: _saving,
      disabledReason: l.employerNeed,
      errorMessage: _error,
      children: [
        if (widget.intro != null) ...[Text(widget.intro!, style: FmwType.body), const SizedBox(height: FmwSpacing.s4)],
        FmwTextField(
          label: l.employerNameLabel,
          controller: _name,
          focusNode: _nameFocus,
          plainText: true,
          textCapitalization: TextCapitalization.words,
          enabled: !_saving,
          error: nameError,
          helper: household ? l.employerNameHelperHome : l.employerNameHelper,
        ),
        const SizedBox(height: FmwSpacing.s5),
        Semantics(
          container: true,
          explicitChildNodes: true,
          label: l.employerTypeSemantics,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l.employerTypeLabel, style: FmwType.secondaryStrong.copyWith(color: FmwColors.ink2)),
              const SizedBox(height: FmwSpacing.s1),
              Wrap(
                spacing: FmwSpacing.s2,
                children: [
                  for (final t in EmployerType.values)
                    FmwFilterChip(
                      label: t.label(l),
                      selected: _type == t,
                      onSelected: _saving ? null : (_) => setState(() => _type = t),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: FmwSpacing.s5),
        FmwTextField(
          label: l.employerAddressLabel,
          controller: _address,
          focusNode: _addressFocus,
          maxLines: 2,
          plainText: true,
          textInputAction: TextInputAction.done,
          enabled: !_saving,
          error: addressError,
          helper: l.employerAddressHelper,
        ),
        const SizedBox(height: FmwSpacing.s5),
        Text(l.employerPinLabel, style: FmwType.secondaryStrong.copyWith(color: FmwColors.ink2)),
        const SizedBox(height: FmwSpacing.s1),
        SelectRow(
          text: near == null ? l.employerPinNone : l.employerPinSet(near),
          onTap: _saving ? null : _pickPin,
          error: _pinRefused,
        ),
        if (_pinRefused) ...[
          const SizedBox(height: FmwSpacing.s1),
          Text(l.pinFar(AppConfig.area, AppConfig.appName), style: FmwType.secondary.copyWith(color: FmwColors.danger)),
        ],
        const SizedBox(height: FmwSpacing.s5),
        if (_type != null) ...[
          InfoNote(title: null, body: household ? l.employerNoteHome : l.employerNotePremises),
          if (_type == EmployerType.caterer || _type == EmployerType.eventOrg || _type == EmployerType.other) ...[
            const SizedBox(height: FmwSpacing.s2),
            InfoNote(title: null, body: l.employerNoteEachJob),
          ],
          const SizedBox(height: FmwSpacing.s2),
        ],
        if (note.isNotEmpty) InfoNote(title: null, body: note),
      ],
    );
  }
}
