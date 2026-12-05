import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final class SeasonExpansion {
  const SeasonExpansion._(this._open);

  const SeasonExpansion.initial() : _open = null;

  final Set<int>? _open;

  Set<int> opened(Iterable<int> numbers) {
    final open = _open;
    if (open != null) return open;
    final newest = numbers
        .where((number) => number > 0)
        .fold<int?>(
          null,
          (best, number) => best == null || number > best ? number : best,
        );
    return {?newest};
  }

  bool isOpen(int number, Iterable<int> numbers) =>
      opened(numbers).contains(number);

  SeasonExpansion toggled(int number, Iterable<int> numbers) {
    final open = {...opened(numbers)};
    if (!open.remove(number)) open.add(number);
    return SeasonExpansion._(open);
  }

  SeasonExpansion expandedAll(Iterable<int> numbers) =>
      SeasonExpansion._({...numbers});

  SeasonExpansion collapsedAll() => const SeasonExpansion._({});

  bool allOpen(Iterable<int> numbers) =>
      numbers.isNotEmpty && opened(numbers).containsAll(numbers);
}

final seasonExpansionProvider =
    NotifierProvider.family<
      SeasonExpansionController,
      SeasonExpansion,
      ItemRef
    >(SeasonExpansionController.new);

class SeasonExpansionController extends Notifier<SeasonExpansion> {
  SeasonExpansionController(this.series);

  final ItemRef series;

  @override
  SeasonExpansion build() => const SeasonExpansion.initial();

  void toggle(int number, Iterable<int> numbers) =>
      state = state.toggled(number, numbers);

  void expandAll(Iterable<int> numbers) => state = state.expandedAll(numbers);

  void collapseAll() => state = state.collapsedAll();
}
