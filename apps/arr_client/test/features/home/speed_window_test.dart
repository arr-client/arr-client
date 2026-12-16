library;

import 'package:arr_client/features/home/dashboard/speed_window.dart';
import 'package:flutter_test/flutter_test.dart';

final _start = DateTime(2026, 12, 16, 12);

DateTime _at(int seconds) => _start.add(Duration(seconds: seconds));

void main() {
  test('starts empty and is not ready before two readings', () {
    const empty = SpeedWindow();
    expect(empty.samples, isEmpty);
    expect(empty.ready, isFalse);
    final one = empty.add(_at(0), 10, 5);
    expect(one.ready, isFalse);
    expect(one.add(_at(5), 20, 6).ready, isTrue);
  });

  test('keeps the readings in the order they came', () {
    var window = const SpeedWindow();
    for (final (index, speed) in [30, 10, 20].indexed) {
      window = window.add(_at(index * 5), speed, speed + 1);
    }
    expect([for (final s in window.readings) s.down], [30, 10, 20]);
    expect([for (final s in window.readings) s.up], [31, 11, 21]);
    expect(window.nowDown, 20);
    expect(window.nowUp, 21);
  });

  test('knows the highest of each line and of both', () {
    final window = const SpeedWindow()
        .add(_at(0), 10, 70)
        .add(_at(5), 50, 20)
        .add(_at(10), 30, 40);
    expect(window.peakDown, 50);
    expect(window.peakUp, 70);
    expect(window.peak, 70);
  });

  test('drops the readings older than ten minutes', () {
    var window = const SpeedWindow();
    for (var second = 0; second <= 900; second += 30) {
      window = window.add(_at(second), second, 0);
    }
    final oldest = window.readings.first.at;
    expect(window.readings.last.at.difference(oldest), SpeedWindow.span);
    expect(window.readings.first.down, 300);
    expect(window.minutes, 10);
  });

  test('never holds more than the capacity', () {
    var window = const SpeedWindow();
    for (var index = 0; index < SpeedWindow.capacity + 50; index++) {
      window = window.add(
        _start.add(Duration(milliseconds: index * 100)),
        index,
        0,
      );
    }
    expect(window.samples.length, SpeedWindow.capacity);
    expect(window.nowDown, SpeedWindow.capacity + 49);
    expect(window.readings.first.down, 50);
  });

  test('a gap is kept as a gap and never as a zero', () {
    final window = const SpeedWindow()
        .add(_at(0), 10, 1)
        .add(_at(5), 20, 2)
        .gap(_at(10))
        .add(_at(15), 30, 3);
    expect(window.samples.map((s) => s.isGap), [false, false, true, false]);
    expect(window.readings.map((s) => s.down), [10, 20, 30]);
    expect(window.unreadable, isFalse);
    expect(window.gap(_at(20)).unreadable, isTrue);
  });

  test('says unreadable while the last try failed', () {
    final window = const SpeedWindow()
        .add(_at(0), 10, 1)
        .add(_at(5), 20, 2)
        .gap(_at(10));
    expect(window.unreadable, isTrue);
    expect(window.ready, isTrue);
  });

  test('a second failure adds no second gap, and an empty window no gap', () {
    expect(const SpeedWindow().gap(_at(0)).samples, isEmpty);
    final window = const SpeedWindow()
        .add(_at(0), 10, 1)
        .gap(_at(5))
        .gap(_at(10));
    expect(window.samples.length, 2);
  });

  test('a gap that ages out leaves no lone gap at the start', () {
    final window = const SpeedWindow()
        .add(_at(0), 10, 1)
        .gap(_at(5))
        .add(_at(700), 20, 2);
    expect(window.samples.first.isGap, isFalse);
    expect(window.samples.length, 1);
    expect(window.ready, isFalse);
  });

  test('counts the minutes the window covers, from one to ten', () {
    final window = const SpeedWindow().add(_at(0), 1, 1).add(_at(10), 1, 1);
    expect(window.minutes, 1);
    expect(window.add(_at(130), 1, 1).minutes, 3);
  });
}
