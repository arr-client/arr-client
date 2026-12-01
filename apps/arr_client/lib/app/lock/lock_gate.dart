/// Keeps the app out of sight and reach while it is locked.
library;

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'app_lock_controller.dart';
import 'lock_screen.dart';

/// Shows [child], which holds the app's navigator and with it every screen,
/// dialog and sheet, only while [lock] allows it.
///
/// [child] is not built before the first unlock. When locked again it is kept,
/// so that nothing under way is lost, but it is not painted, cannot be touched
/// or focused, is left out of the semantics, and back does not reach it.
///
/// It must be above the navigator: its back handling has to be registered
/// before the router's.
class LockGate extends StatefulWidget {
  const LockGate({required this.lock, required this.child, super.key});

  final AppLockController lock;
  final Widget child;

  @override
  State<LockGate> createState() => _LockGateState();
}

class _LockGateState extends State<LockGate> with WidgetsBindingObserver {
  /// Whether [LockGate.child] was ever shown.
  var _shown = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.lock.addListener(_onLock);
    final state = WidgetsBinding.instance.lifecycleState;
    if (state != null) didChangeAppLifecycleState(state);
    _afterFrame();
  }

  @override
  void dispose() {
    widget.lock.removeListener(_onLock);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.hidden || AppLifecycleState.paused:
        widget.lock.leftScreen();
        // An app off screen is owed no frames, but this one takes the app out
        // of what is drawn, touched and read out.
        if (widget.lock.obscured) WidgetsBinding.instance.scheduleForcedFrame();
      case AppLifecycleState.resumed:
        unawaited(_returned());
      // On screen without the focus, as under the notification shade or the
      // system's authentication dialog: not away.
      case AppLifecycleState.inactive || AppLifecycleState.detached:
        break;
    }
  }

  Future<void> _returned() async {
    await widget.lock.returned();
    if (mounted) _afterFrame();
  }

  void _onLock() {
    setState(() {});
    _afterFrame();
  }

  /// Once what is allowed now is drawn: uncovers, and asks if it is time.
  void _afterFrame() {
    final binding = WidgetsBinding.instance;
    binding.addPostFrameCallback((_) {
      if (!mounted) return;
      final state = binding.lifecycleState;
      if (state != null && state != AppLifecycleState.resumed) return;
      if (widget.lock.takePrompt()) {
        unawaited(widget.lock.authenticate(lockPrompt(context)));
      }
      // One frame more, so that the first has reached the screen.
      binding.addPostFrameCallback((_) {
        if (mounted) unawaited(widget.lock.uncover());
      });
      binding.scheduleFrame();
    });
    binding.ensureVisualUpdate();
  }

  // Back must not reach what is hidden. Leaving keeps the app as it is.

  @override
  Future<bool> didPopRoute() async {
    if (!widget.lock.obscured) return false;
    unawaited(widget.lock.leave());
    return true;
  }

  @override
  bool handleStartBackGesture(PredictiveBackEvent backEvent) =>
      widget.lock.obscured;

  @override
  void handleCommitBackGesture() => unawaited(widget.lock.leave());

  @override
  Future<bool> didPushRouteInformation(
    RouteInformation routeInformation,
  ) async => widget.lock.obscured;

  /// A route that follows predictive back gestures takes one even if
  /// [handleStartBackGesture] has, and would be popped behind the lock. While
  /// [obscured], no route follows them.
  ThemeData _theme(BuildContext context, {required bool obscured}) {
    final theme = Theme.of(context);
    return obscured
        ? theme.copyWith(
            pageTransitionsTheme: const PageTransitionsTheme(
              builders: {
                TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
              },
            ),
          )
        : theme;
  }

  @override
  Widget build(BuildContext context) {
    final obscured = widget.lock.obscured;
    _shown |= !obscured;
    return Stack(
      fit: StackFit.expand,
      children: [
        if (_shown)
          Offstage(
            key: const ValueKey('app'),
            offstage: obscured,
            child: TickerMode(
              enabled: !obscured,
              child: ExcludeFocus(
                excluding: obscured,
                child: Theme(
                  data: _theme(context, obscured: obscured),
                  child: widget.child,
                ),
              ),
            ),
          ),
        if (obscured)
          LockScreen(key: const ValueKey('lock'), lock: widget.lock),
      ],
    );
  }
}
