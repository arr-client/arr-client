/// How a refresh of a detail screen reaches what the app put on it.
library;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Changes each time the screen of an item is refreshed
/// (`DetailSlotScope.refresh`). A slot that does not poll listens to it and
/// reads again.
final detailRefreshProvider = NotifierProvider.autoDispose
    .family<DetailRefresh, int, ItemRef>((_) => DetailRefresh());

/// Counts the refreshes of one item's screen.
class DetailRefresh extends Notifier<int> {
  @override
  int build() => 0;

  /// Asks the slots to read again.
  void ask() => state++;
}
