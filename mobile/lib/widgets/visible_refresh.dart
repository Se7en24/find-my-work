import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/session.dart';

/// The S4 refresh rule without push (UX 2.19.0): refresh on open, on return to
/// the app, and every minute (config) while this screen is in view and the app is in
/// front. Nothing runs on another tab, under another screen, in the background
/// or while the last call said the phone is offline. Pull to refresh is the
/// screen's own.
class VisibleRefresh extends ConsumerStatefulWidget {
  const VisibleRefresh({
    super.key,
    required this.onRefresh,
    required this.child,
    this.isOffline,
    this.onBackground,
  });

  final Future<void> Function() onRefresh;
  final bool Function()? isOffline;

  /// Called when the app leaves the foreground (E08 sends waiting decisions).
  final VoidCallback? onBackground;
  final Widget child;

  @override
  ConsumerState<VisibleRefresh> createState() => _VisibleRefreshState();
}

class _VisibleRefreshState extends ConsumerState<VisibleRefresh> with WidgetsBindingObserver {
  Timer? _timer;
  bool _visible = false;
  bool _front = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final s = WidgetsBinding.instance.lifecycleState;
    _front = s == null || s == AppLifecycleState.resumed;
    // `limits.apply.poll_seconds`, 60 until the config is known.
    final seconds = ref.read(publicConfigProvider).value?.pollSeconds ?? 60;
    _timer = Timer.periodic(Duration(seconds: seconds < 15 ? 15 : seconds), (_) {
      if (_visible && _front && !(widget.isOffline?.call() ?? false)) widget.onRefresh();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Hidden tabs and covered routes have their tickers off.
    final visible = TickerMode.valuesOf(context).enabled;
    if (visible && !_visible) {
      Future.microtask(() {
        if (mounted) widget.onRefresh();
      });
    }
    _visible = visible;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final front = state == AppLifecycleState.resumed;
    if (front && !_front && _visible) widget.onRefresh();
    if (!front) widget.onBackground?.call();
    _front = front;
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
