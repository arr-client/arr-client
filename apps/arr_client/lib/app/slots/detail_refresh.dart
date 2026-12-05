library;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final detailRefreshProvider = NotifierProvider.autoDispose
    .family<DetailRefresh, int, ItemRef>((_) => DetailRefresh());

class DetailRefresh extends Notifier<int> {
  @override
  int build() => 0;

  void ask() => state++;
}
