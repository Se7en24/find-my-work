import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'env.dart';

/// Turns Android FLAG_SECURE on while a sensitive screen is shown, so the
/// phone number, date of birth, address and pin never appear in screenshots,
/// screen recordings or the recents thumbnail (PII_SECURITY_NOTES F-05).
///
/// Screens hold the flag through [SecureScreen]. It is reference counted:
/// moving from one sensitive screen to another never drops the flag, and the
/// flag is cleared only when no sensitive screen is left.
class SecureWindow {
  SecureWindow._();

  static const String channelName = 'fmw/secure_window';

  static MethodChannel _channel = const MethodChannel(channelName);
  static int _holders = 0;
  static bool? _applied;
  static bool _allowScreenshots = Env.allowScreenshots;

  /// Tests choose whether the debug-only screenshot switch is on.
  @visibleForTesting
  static void useScreenshotPolicy(bool allowed) {
    _allowScreenshots = allowed;
    _applied = null;
  }

  /// Replaces the platform channel (tests inject their own).
  @visibleForTesting
  static void useChannel(MethodChannel channel) {
    _channel = channel;
    _holders = 0;
    _applied = null;
    _allowScreenshots = Env.allowScreenshots;
  }

  @visibleForTesting
  static int get holders => _holders;

  static void acquire() {
    _holders++;
    _apply();
  }

  static void release() {
    if (_holders > 0) _holders--;
    // Wait one microtask so a route swap (old screen disposed, new one built
    // in the same frame) does not flicker the flag off and on.
    scheduleMicrotask(_apply);
  }

  static void _apply() {
    final want = _holders > 0 && !_allowScreenshots;
    if (_applied == want) return;
    _applied = want;
    unawaited(
      _channel.invokeMethod<void>('setSecure', want).catchError((Object _) {
        // No native side (tests, iOS, desktop): nothing to protect, no crash.
      }),
    );
  }
}

/// Marks its subtree as a sensitive screen: the window is secure while it is
/// mounted. Wrap the whole screen.
class SecureScreen extends StatefulWidget {
  const SecureScreen({super.key, required this.child, this.active = true});

  final Widget child;

  /// False releases the hold (used by the tab shell, which stays mounted).
  final bool active;

  @override
  State<SecureScreen> createState() => _SecureScreenState();
}

class _SecureScreenState extends State<SecureScreen> {
  @override
  void initState() {
    super.initState();
    if (widget.active) SecureWindow.acquire();
  }

  @override
  void didUpdateWidget(SecureScreen old) {
    super.didUpdateWidget(old);
    if (old.active == widget.active) return;
    widget.active ? SecureWindow.acquire() : SecureWindow.release();
  }

  @override
  void dispose() {
    if (widget.active) SecureWindow.release();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
