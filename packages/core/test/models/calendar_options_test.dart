import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('the option to show what is not in the library', () {
    test('is off by default', () {
      expect(const CalendarOptions().showNotInLibrary, isFalse);
      expect(CalendarOptions.fromJson(const {}).showNotInLibrary, isFalse);
    });

    test('is part of what makes two sets of options the same', () {
      const on = CalendarOptions(showNotInLibrary: true);

      expect(on, isNot(const CalendarOptions()));
      expect(on, const CalendarOptions(showNotInLibrary: true));
      expect(
        on.hashCode,
        const CalendarOptions(showNotInLibrary: true).hashCode,
      );
      expect(on.hashCode, isNot(const CalendarOptions().hashCode));
    });

    test('is changed by copyWith and kept when another option changes', () {
      const on = CalendarOptions(showNotInLibrary: true);

      expect(const CalendarOptions().copyWith(showNotInLibrary: true), on);
      expect(on.copyWith(collapse: true).showNotInLibrary, isTrue);
      expect(on.copyWith(showNotInLibrary: false).showNotInLibrary, isFalse);
    });

    test('goes through the stored form and comes back', () {
      const on = CalendarOptions(showNotInLibrary: true);

      expect(on.toJson()['showNotInLibrary'], isTrue);
      expect(CalendarOptions.fromJson(on.toJson()), on);
      expect(
        CalendarOptions.fromJson(const {'showNotInLibrary': 'yes'}),
        const CalendarOptions(),
      );
    });
  });
}
