library;

import 'package:arr_client/features/statistics/chart_cards.dart';
import 'package:arr_client/features/statistics/group_chart.dart';
import 'package:arr_client/features/statistics/statistics_logic.dart';
import 'package:flutter_test/flutter_test.dart';

StatGroup _group(Object key, int count, {int size = 0}) =>
    StatGroup(key: key, count: count, files: count, size: size);

void main() {
  group('collapsing groups into a top few and Other', () {
    test('leaves a short list as it is', () {
      final groups = [for (var i = 0; i < 8; i++) _group('g$i', 8 - i)];
      expect(collapseGroups(groups, 8), groups);
    });

    test('puts everything past the limit in one Other that keeps the sum', () {
      final groups = [for (var i = 0; i < 12; i++) _group('g$i', 12 - i)];
      final shown = collapseGroups(groups, 8);
      expect(shown, hasLength(9));
      expect(shown.last.key, otherGroup);
      expect(shown.last.count, 4 + 3 + 2 + 1);
      expect(
        shown.fold(0, (sum, group) => sum + group.count),
        groups.fold(0, (sum, group) => sum + group.count),
      );
      expect(shown.take(8).map((group) => group.key), [
        for (var i = 0; i < 8; i++) 'g$i',
      ]);
    });

    test('adds to an Other the list already has', () {
      final groups = [
        for (var i = 0; i < 8; i++) _group('g$i', 10 - i),
        _group('g8', 1, size: 5),
        _group(otherGroup, 4, size: 7),
      ];
      final shown = collapseGroups(groups, 8);
      expect(shown, hasLength(9));
      expect(shown.where((group) => group.key == otherGroup), hasLength(1));
      expect(shown.last.count, 5);
      expect(shown.last.size, 12);
    });
  });

  group('the slices of a ring', () {
    test('the fractions add up to one', () {
      final fractions = sliceFractions([5, 3, 1, 1]);
      expect(fractions.fold(0.0, (sum, f) => sum + f), closeTo(1, 1e-9));
      expect(fractions.first, 0.5);
    });

    test('an empty ring has no slices', () {
      expect(sliceFractions([0, 0]), [0, 0]);
    });

    test('a point finds the slice under it, clockwise from the top', () {
      const size = 100.0;
      final fractions = sliceFractions([1, 1, 2]);
      int? at(double dx, double dy) =>
          sliceAt(fractions: fractions, point: Offset(dx, dy), size: size);
      expect(at(70, 20), 0);
      expect(at(70, 80), 1);
      expect(at(20, 50), 2);
      expect(at(50, 50), isNull);
      expect(at(5, 5), isNull);
    });
  });
}
