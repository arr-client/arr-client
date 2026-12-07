import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every choice is read back from the word the server uses', () {
    for (final (wire, choice) in [
      ('all', MonitorNewItems.all),
      ('none', MonitorNewItems.none),
      ('new', MonitorNewItems.newOnes),
    ]) {
      expect(MonitorNewItems.fromWire(wire), choice);
      expect(choice.wire, wire);
    }
  });

  test('a word it does not know, or none, is unknown', () {
    for (final value in ['newOnes', 'latest', '', null, 3]) {
      expect(MonitorNewItems.fromWire(value), MonitorNewItems.unknown);
    }
  });
}
