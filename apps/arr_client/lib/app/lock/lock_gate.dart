library;

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'app_lock_controller.dart';
import 'lock_screen.dart';

class LockGate extends StatefulWidget {
  const LockGate({required this.lock, required this.child, super.key});

  final AppLockController lock;
  final Widget child;

  @override
  State<LockGate> createState() => _LockGateState();
}

class _LockGateState extends State<LockGate> with WidgetsBindingObserver {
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
        if (widget.lock.obscured) WidgetsBinding.instance.scheduleForcedFrame();
      case AppLifecycleState.resumed:
        unawaited(_returned());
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

  void _afterFrame() {
    final binding = WidgetsBinding.instance;
    binding.addPostFrameCallback((_) {
      if (!mounted) return;
      final state = binding.lifecycleState;
      if (state != null && state != AppLifecycleState.resumed) return;
      if (widget.lock.takePrompt()) {
        unawaited(widget.lock.authenticate(lockPrompt(context)));
      }
      binding.addPostFrameCallback((_) {
        if (mounted) unawaited(widget.lock.uncover());
      });
      binding.scheduleFrame();
    });
    binding.ensureVisualUpdate();
  }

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
