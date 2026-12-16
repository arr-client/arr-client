import 'package:core/core.dart';

import '../adapters/book_editor.dart';
import '../adapters/files.dart';
import '../models/series_record.dart';

final class ReadarrSources {
  ReadarrSources({
    required this.instanceId,
    required this.library,
    required this.history,
    required this.commands,
    required this.artwork,
    required this.navigator,
    required this.editor,
    required this.files,
    required this.series,
    this.removals = const Stream.empty(),
    this.booksLayout,
  });

  final String instanceId;

  final LibraryProvider library;

  final ServiceResult<ResultPage<HistoryEvent>> Function(ItemRef ref) history;

  final CommandProvider commands;

  final ArtworkLoader artwork;

  final AppNavigator navigator;

  final ReadarrBookEditor editor;

  final ReadarrFiles files;

  final ServiceResult<List<AuthorSeries>> Function(ItemRef author) series;

  final Stream<ItemRef> removals;

  final CoversLayoutScope? booksLayout;

  ItemRef author(int id) =>
      ItemRef(instanceId: instanceId, kind: MediaKind.author, remoteId: id);

  ItemRef book(int id) =>
      ItemRef(instanceId: instanceId, kind: MediaKind.book, remoteId: id);
}
