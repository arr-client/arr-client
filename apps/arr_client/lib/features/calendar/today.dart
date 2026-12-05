library;

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

final todayProvider = NotifierProvider.autoDispose<TodayNotifier, DateTime>(
  TodayNotifier.new,
);

class TodayNotifier extends Notifier<DateTime> {
  static const _check = Duration(minutes: 1);

  Timer? _next;

  @override
  DateTime build() {
    final lifecycle = AppLifecycleListener(onResume: _update);
    ref.onDispose(() {
      lifecycle.dispose();
      _next?.cancel();
    });
    return _read();
  }

  void _update() => state = _read();

  DateTime _read() {
    final now = ref.read(clockProvider)().toLocal();
    _next?.cancel();
    final midnight = addDays(now, 1).difference(now);
    _next = Timer(midnight < _check ? midnight : _check, _update);
    return dayOf(now);
  }
}

DateTime dayOf(DateTime instant) {
  final local = instant.toLocal();
  return DateTime(local.year, local.month, local.day);
}

DateTime calendarDate(DateTime day) {
  final local = day.toLocal();
  return DateTime.utc(local.year, local.month, local.day);
}

DateTime localDay(DateTime date) => DateTime(date.year, date.month, date.day);

DateTime addDays(DateTime day, int days) {
  final local = day.toLocal();
  return DateTime(local.year, local.month, local.day + days);
}

final nowProvider = NotifierProvider.autoDispose<NowNotifier, DateTime>(
  NowNotifier.new,
);

class NowNotifier extends Notifier<DateTime> {
  static const _tick = Duration(seconds: 30);

  Timer? _next;

  @override
  DateTime build() {
    final lifecycle = AppLifecycleListener(onResume: _update);
    ref.onDispose(() {
      lifecycle.dispose();
      _next?.cancel();
    });
    return _read();
  }

  void _update() => state = _read();

  DateTime _read() {
    final now = ref.read(clockProvider)().toUtc();
    _next?.cancel();
    _next = Timer(_tick, _update);
    return DateTime.utc(now.year, now.month, now.day, now.hour, now.minute);
  }
}
