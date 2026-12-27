import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/session.dart';
import '../../app/work_providers.dart';
import '../../core/icons.dart';
import '../../core/safe_report.dart';
import '../../core/secure_window.dart';
import '../../core/tokens.dart';
import '../../core/typography.dart';
import '../../data/identity/api_error.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/fmw_button.dart';
import '../../widgets/fmw_sheet.dart';
import '../../widgets/fmw_snackbar.dart';
import 'work_common.dart';

enum _Kind { call, whatsApp }

/// Call and WhatsApp (DS 5.15, UX 2.19.5), for both sides.
///
/// The privacy rule of this slice lives here: the number is asked for only when
/// a button is tapped (one audit row per tap), handed to the dialler or
/// WhatsApp and forgotten. It is never kept in a state field, shown, logged or
/// put in a label. The one exception is the fallback sheet, when the phone
/// cannot open the app.
class ContactButtons extends ConsumerStatefulWidget {
  const ContactButtons({super.key, required this.applicationId, required this.name, this.until, this.onDenied, this.dated = false});

  final String applicationId;

  /// The other person's name as shown on the buttons.
  final String name;

  /// "You can call until ..." (job end plus 48 hours).
  final DateTime? until;

  /// Write the date with the weekday (a deadline a week away).
  final bool dated;

  /// The server refused: refresh so the card catches up.
  final VoidCallback? onDenied;

  @override
  ConsumerState<ContactButtons> createState() => _ContactButtonsState();
}

class _ContactButtonsState extends ConsumerState<ContactButtons> {
  final Set<_Kind> _loading = {};
  String? _message;
  bool _slow = false;
  _Kind? _last;
  Timer? _slowTimer;

  @override
  void dispose() {
    _slowTimer?.cancel();
    super.dispose();
  }

  Future<void> _open(_Kind kind) async {
    if (_loading.contains(kind)) return;
    final l = AppLocalizations.of(context);
    setState(() {
      _loading.add(kind);
      _message = null;
      _slow = false;
      _last = kind;
    });
    _slowTimer?.cancel();
    _slowTimer = Timer(workSlowAfter, () {
      if (mounted && _loading.contains(kind)) setState(() => _slow = true);
    });
    try {
      // Held in a local only, for the length of this method.
      final contact = await ref.read(workApiProvider).contact(widget.applicationId);
      if (!mounted) return;
      final launcher = ref.read(contactLauncherProvider);
      final opened = kind == _Kind.call
          ? await launcher.dial(contact.phoneE164)
          : await launcher.whatsApp(contact.whatsappUrl);
      // Not awaited: the ring on the button stops while the sheet is open.
      if (!opened && mounted) unawaited(_fallback(contact.phoneE164));
    } on ApiError catch (e, s) {
      if (!mounted) return;
      if (e.code == ApiErrorCode.unauthorized) {
        unawaited(ref.read(sessionProvider.notifier).refresh().catchError((Object _) {}));
      } else if (e.code == ApiErrorCode.server || e.code == ApiErrorCode.unknown) {
        reportCaught(ref.read(crashReporterProvider), e, s, source: 'contact');
      }
      final denied = switch (e.code) {
        ApiErrorCode.notAccepted || ApiErrorCode.contactExpired || ApiErrorCode.notFound || ApiErrorCode.workerNotConfirmed => true,
        _ => false,
      };
      setState(() {
        _message = switch (e.code) {
          ApiErrorCode.network => l.contactOffline,
          ApiErrorCode.rateLimited => l.errRateLimited,
          // The other side is paused for now (not a ban): no refresh, nothing is wrong with this booking.
          ApiErrorCode.partyUnavailable => l.contactPartyUnavailable(widget.name),
          _ => denied ? l.contactDenied : l.contactLoadError,
        };
      });
      if (denied) widget.onDenied?.call();
    } finally {
      _slowTimer?.cancel();
      if (mounted) {
        setState(() {
          _loading.remove(kind);
          _slow = false;
        });
      }
    }
  }

  Future<void> _fallback(String number) => showWorkSheet<void>(context, builder: (_) => ContactFallbackSheet(number: number));

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final call = FmwButton(
      label: l.contactCall(widget.name),
      icon: FmwIcons.phone,
      kind: FmwButtonKind.secondary,
      loading: _loading.contains(_Kind.call),
      onPressed: () => _open(_Kind.call),
    );
    final whatsApp = FmwButton(
      label: l.contactWhatsApp(widget.name),
      icon: FmwIcons.message,
      kind: FmwButtonKind.secondary,
      loading: _loading.contains(_Kind.whatsApp),
      onPressed: () => _open(_Kind.whatsApp),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        call,
        const SizedBox(height: FmwSpacing.s2),
        whatsApp,
        if (_message != null) ...[
          const SizedBox(height: FmwSpacing.s2),
          Semantics(liveRegion: true, child: Text(_message!, style: FmwType.body)),
        ],
        if (_slow) ...[
          Semantics(liveRegion: true, child: Text(l.commonSlow, style: FmwType.secondary)),
          FmwButton(
            label: l.commonRetry,
            kind: FmwButtonKind.text,
            expand: false,
            onPressed: () {
              final k = _last;
              if (k == null) return;
              setState(() => _loading.remove(k));
              _open(k);
            },
          ),
        ],
        if (widget.until != null) ...[
          const SizedBox(height: FmwSpacing.s2),
          Text(l.contactUntil(widget.dated ? whenDated(widget.until!) : whenShort(widget.until!)), style: FmwType.secondary),
        ],
        NoteRow(text: l.contactUseNote, color: FmwColors.info),
      ],
    );
  }
}

/// The only place a number is ever written out: the phone could not open the
/// dialler or WhatsApp. Secure window; the number is left out of the screen
/// reader tree (Copy gives it to the person without speaking it aloud).
class ContactFallbackSheet extends StatelessWidget {
  const ContactFallbackSheet({super.key, required this.number});
  final String number;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return SecureScreen(
      child: FmwSheetBody(
        title: l.contactFallbackTitle,
        actions: [
          FmwButton(
            label: l.contactFallbackCopy,
            onPressed: () async {
              final messenger = ScaffoldMessenger.of(context);
              final navigator = Navigator.of(context);
              await Clipboard.setData(ClipboardData(text: number));
              navigator.pop();
              showFmwSnackOn(messenger, l.contactFallbackCopied);
            },
          ),
          FmwButton(label: l.contactFallbackClose, kind: FmwButtonKind.text, onPressed: () => Navigator.of(context).pop()),
        ],
        child: Semantics(
          label: l.contactFallbackSpoken,
          excludeSemantics: true,
          child: Text(l.contactFallbackBody(number), style: FmwType.body),
        ),
      ),
    );
  }
}
