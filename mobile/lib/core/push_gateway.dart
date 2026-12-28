import 'dart:async';

/// What the phone says about alerts (Android 13 and up asks at run time; below
/// that it is already on).
enum PushPermission {
  /// Never asked: the system dialog can still be shown.
  notAsked,
  granted,

  /// Refused. [PushGateway.canAskAgain] says whether the system dialog may show again.
  denied,
}

/// Everything the app needs from the phone for alerts, and nothing else.
///
/// Slice 5b-1 ships only the fake and the "unavailable" gateway below, so no
/// package and no Firebase is in the app. Slice 5b-2 adds one class that
/// implements this interface with `firebase_messaging` and a settings opener;
/// nothing else in the app changes.
abstract interface class PushGateway {
  Future<PushPermission> permission();

  /// Shows the system dialog (only when the person said yes to our own sheet).
  Future<PushPermission> request();

  /// Whether the system dialog may still be shown.
  Future<bool> canAskAgain();

  /// The device token, or null while there is none (no Firebase in this build). It exists
  /// whatever the permission says; the app registers it only while alerts are on and removes
  /// it at log out.
  Future<String?> token();

  /// A new token after the system renewed it.
  Stream<String> get tokenRefreshed;

  /// Opens the phone's own notification page for the app. False when it cannot.
  Future<bool> openAlertSettings();

  /// Opens the phone's own battery page for the app. False when it cannot.
  Future<bool> openBatterySettings();

  /// True on a phone where the battery guide helps (Android).
  bool get supportsBatteryGuide;

  /// False in a build that cannot send or show a push at all (no Firebase yet, 5b-1).
  /// The app then says nothing about alerts being off and offers no way to turn them on.
  bool get available;

  /// `android` or `ios`, for `register_device`.
  String get platform;
}

/// The gateway of a build with no push yet: alerts read as off, no token, and
/// every settings opener says it cannot. The in-app list still works fully.
class UnavailablePushGateway implements PushGateway {
  const UnavailablePushGateway();

  @override
  Future<PushPermission> permission() async => PushPermission.denied;
  @override
  Future<PushPermission> request() async => PushPermission.denied;
  @override
  Future<bool> canAskAgain() async => false;
  @override
  Future<String?> token() async => null;
  @override
  Stream<String> get tokenRefreshed => const Stream.empty();
  @override
  Future<bool> openAlertSettings() async => false;
  @override
  Future<bool> openBatterySettings() async => false;
  @override
  bool get supportsBatteryGuide => false;
  @override
  bool get available => false;
  @override
  String get platform => 'android';
}

/// A scripted gateway for tests and for the emulator walk (`--dart-define=FMW_FAKE_PUSH=...`).
/// It never talks to the phone.
class FakePushGateway implements PushGateway {
  FakePushGateway({
    this.state = PushPermission.granted,
    this.answerOnRequest = PushPermission.granted,
    this.tokenValue = 'fake-token-0001-for-tests',
    this.askAgain = true,
    this.battery = false,
    this.canOpenSettings = true,
    this.available = true,
  });

  PushPermission state;

  /// What the system dialog answers when [request] is called.
  PushPermission answerOnRequest;
  String? tokenValue;
  bool askAgain;
  bool battery;
  bool canOpenSettings;
  @override
  bool available;

  int requests = 0;
  int settingsOpened = 0;
  int batteryOpened = 0;
  final StreamController<String> _refresh = StreamController<String>.broadcast();

  void renewToken(String t) {
    tokenValue = t;
    _refresh.add(t);
  }

  @override
  Future<PushPermission> permission() async => state;

  @override
  Future<PushPermission> request() async {
    requests++;
    state = answerOnRequest;
    if (state == PushPermission.denied) askAgain = false;
    return state;
  }

  @override
  Future<bool> canAskAgain() async => askAgain;

  /// Like the real phone token, it exists whatever the permission says; the app sends it only while alerts are on.
  @override
  Future<String?> token() async => tokenValue;

  @override
  Stream<String> get tokenRefreshed => _refresh.stream;

  @override
  Future<bool> openAlertSettings() async {
    settingsOpened++;
    return canOpenSettings;
  }

  @override
  Future<bool> openBatterySettings() async {
    batteryOpened++;
    return canOpenSettings;
  }

  @override
  bool get supportsBatteryGuide => battery;

  @override
  String get platform => 'android';
}
