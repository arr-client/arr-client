import 'package:flutter_test/flutter_test.dart';
import 'package:sonarr/src/screens/season_expansion.dart';

void main() {
  const numbers = [3, 2, 1, 0];
  const initial = SeasonExpansion.initial();

  test('at first only the newest season is open, never the specials', () {
    expect(initial.opened(numbers), {3});
    expect(initial.opened(const [0]), isEmpty);
    expect(initial.opened(const []), isEmpty);
  });

  test('a season is opened and closed on its own', () {
    final opened = initial.toggled(1, numbers);
    expect(opened.opened(numbers), {3, 1});
    expect(opened.toggled(3, numbers).opened(numbers), {1});
    expect(opened.toggled(1, numbers).opened(numbers), {3});
  });

  test('every season is opened and closed at once', () {
    final all = initial.expandedAll(numbers);
    expect(all.allOpen(numbers), isTrue);
    expect(all.opened(numbers), {3, 2, 1, 0});
    expect(initial.allOpen(numbers), isFalse);

    final none = all.collapsedAll();
    expect(none.opened(numbers), isEmpty);
    expect(none.allOpen(numbers), isFalse);
  });

  test('an empty list is never all open', () {
    expect(initial.expandedAll(const []).allOpen(const []), isFalse);
  });

  test('a season that was opened stays open when a new one appears', () {
    final all = initial.expandedAll(numbers);
    expect(all.isOpen(2, const [4, 3, 2, 1, 0]), isTrue);
    expect(all.isOpen(4, const [4, 3, 2, 1, 0]), isFalse);
    expect(all.allOpen(const [4, 3, 2, 1, 0]), isFalse);
  });
}
