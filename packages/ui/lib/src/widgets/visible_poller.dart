library;

import 'dart:async';

import 'package:flutter/widgets.dart';

import '../layout/shell_current.dart';

const pollInterval = Duration(seconds: 4);

const pollMaxInterval = Duration(seconds: 30);

Duration pollDelay(
  int failures, {
  Duration interval = pollInterval,
  Duration max = pollMaxInterval,
}) {
  final wait = interval * (1 << (failures < 3 ? failures : 3));
  return wait > max ? max : wait;
}

class _PollScope extends InheritedWidget {
  const _PollScope({required this.state, required super.child});

  final _VisiblePollerState state;

  @override
  bool updateShouldNotify(_PollScope oldWidget) => state != oldWidget.state;
}

class VisiblePoller extends StatefulWidget {
  const VisiblePoller({
    required this.poll,
    required this.child,
    this.interval = pollInterval,
    this.maxInterval = pollMaxInterval,
    super.key,
  });

  final Future<bool> Function() poll;

  final Duration interval;

  final Duration maxInterval;

  final Widget child;

  static void restart(BuildContext context, {bool ok = true}) => context
      .getInheritedWidgetOfExactType<_PollScope>()
      ?.state
      ._restart(ok: ok);

  @override
  State<VisiblePoller> createState() => _VisiblePollerState();
}

class _VisiblePollerState extends State<VisiblePoller>
    with WidgetsBindingObserver {
  Timer? _timer;
  var _failures = 0;
  var _reading = false;
  var _foreground = true;
  var _shown = true;
  var _running = false;
  var _ran = false;

  bool get _active => _foreground && _shown;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _foreground = _isForeground(WidgetsBinding.instance.lifecycleState);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _shown =
        TickerMode.valuesOf(context).enabled &&
        (ModalRoute.isCurrentOf(context) ?? true) &&
        ShellCurrent.of(context);
    _sync();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = _isForeground(state);
    _sync();
  }

  static bool _isForeground(AppLifecycleState? state) => switch (state) {
    null || AppLifecycleState.resumed || AppLifecycleState.inactive => true,
    AppLifecycleState.hidden ||
    AppLifecycleState.paused ||
    AppLifecycleState.detached => false,
  };

  void _sync() {
    if (_active) {
      if (_running) return;
      _running = true;
      if (_timer == null && !_reading) {
        _schedule(_ran ? Duration.zero : widget.interval);
      }
      _ran = true;
    } else {
      _running = false;
      _timer?.cancel();
      _timer = null;
    }
  }

  void _schedule(Duration delay) {
    _timer?.cancel();
    _timer = Timer(delay, _tick);
  }

  void _restart({required bool ok}) {
    if (!mounted || _reading) return;
    _failures = ok ? 0 : _failures + 1;
    if (!_active) return;
    _schedule(
      pollDelay(_failures, interval: widget.interval, max: widget.maxInterval),
    );
  }

  Future<void> _tick() async {
    _timer = null;
    if (!mounted || !_active || _reading) return;
    _reading = true;
    var ok = false;
    try {
      ok = await widget.poll();
    } on Object {
      ok = false;
    }
    _reading = false;
    if (!mounted) return;
    _failures = ok ? 0 : _failures + 1;
    if (_active && _timer == null) {
      _schedule(
        pollDelay(
          _failures,
          interval: widget.interval,
          max: widget.maxInterval,
        ),
      );
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _timer = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _PollScope(state: this, child: widget.child);
}
