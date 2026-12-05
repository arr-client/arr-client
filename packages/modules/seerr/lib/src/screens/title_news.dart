library;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'seerr_source.dart';

final readTitleProvider = NotifierProvider.autoDispose
    .family<ReadTitle, DiscoveryTitle?, SeerrSource>((_) => ReadTitle());

final class ReadTitle extends Notifier<DiscoveryTitle?> {
  @override
  DiscoveryTitle? build() => null;

  void publish(DiscoveryTitle title) => state = title;
}

final titleChangesProvider = NotifierProvider.autoDispose
    .family<TitleChanges, int, (SeerrSource, DiscoveryRef)>(
      (_) => TitleChanges(),
    );

final class TitleChanges extends Notifier<int> {
  @override
  int build() => 0;

  void changed() => state++;
}
