import 'package:core/core.dart';

final class ReadarrSources {
  ReadarrSources({
    required this.instanceId,
    required this.library,
    required this.history,
    required this.commands,
    required this.artwork,
    required this.navigator,
    this.removals = const Stream.empty(),
  });

  final String instanceId;

  final LibraryProvider library;

  final ServiceResult<ResultPage<HistoryEvent>> Function(ItemRef ref) history;

  final CommandProvider commands;

  final ArtworkLoader artwork;

  final AppNavigator navigator;

  final Stream<ItemRef> removals;

  ItemRef author(int id) =>
      ItemRef(instanceId: instanceId, kind: MediaKind.author, remoteId: id);

  ItemRef book(int id) =>
      ItemRef(instanceId: instanceId, kind: MediaKind.book, remoteId: id);
}
