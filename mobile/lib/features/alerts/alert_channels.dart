import '../../l10n/app_localizations.dart';

/// The four Android channels (UX section 3). The ids are what the server puts
/// in the push; the names are what the phone's own notification settings show,
/// so a person can mute a class without losing the rest. The 5b-2 gateway
/// creates the channels from this list.
enum AlertChannel {
  bookings('bookings'),
  reminders('reminders'),
  hiring('hiring'),
  account('account');

  const AlertChannel(this.id);
  final String id;

  String label(AppLocalizations l) => switch (this) {
    bookings => l.chBookings,
    reminders => l.chReminders,
    hiring => l.chHiring,
    account => l.chAccount,
  };
}

/// What a lock screen shows when "Show job details in alerts" is off (UX 6).
/// Never the space name, so it does not say that someone hires.
enum HiddenAlertKind { general, question, account }

({String title, String body}) hiddenAlertText(AppLocalizations l, HiddenAlertKind kind) => (
  title: l.notifHiddenTitle,
  body: switch (kind) {
    HiddenAlertKind.general => l.notifHiddenBody,
    HiddenAlertKind.question => l.notifHiddenAction,
    HiddenAlertKind.account => l.notifHiddenAccount,
  },
);
