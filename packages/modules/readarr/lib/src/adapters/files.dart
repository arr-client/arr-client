library;

import 'package:core/core.dart';

import '../api/readarr_api.dart';
import '../l10n/generated/readarr_localizations.dart';
import '../models/file_previews.dart';

enum FileJob { rename, retag }

final class ReadarrFiles {
  ReadarrFiles(this._api);

  final ReadarrApi _api;

  ServiceResult<void> renamingAllowed() async => switch (await _api
      .renamesBooks()) {
    Ok(value: true) => const Ok(null),
    Ok() => Err(
      NotReady((context) => ReadarrLocalizations.of(context).renameTurnedOff),
    ),
    Err(error: NotFound()) => const Err(ServerError(statusCode: 404)),
    Err(:final error) => Err(error),
  };

  ServiceResult<List<FilePreview>> preview(
    FileJob job,
    ItemRef author, {
    ItemRef? book,
  }) async {
    final (authorId, bookId) = _scope(author, book);
    if (job == FileJob.rename) {
      if (await renamingAllowed() case Err(:final error)) return Err(error);
    }
    final read = switch (job) {
      FileJob.rename => await _api.renamePreview(authorId, bookId: bookId),
      FileJob.retag => await _api.retagPreview(authorId, bookId: bookId),
    };
    switch (read) {
      case Err(:final error):
        return Err(error);
      case Ok(:final value):
        if (value.isEmpty) return const Ok([]);
        final titles = await _titles(authorId, bookId);
        try {
          return Ok(switch (job) {
            FileJob.rename => readRenamePreview(value, titles),
            FileJob.retag => readRetagPreview(value, titles),
          });
        } on FormatException {
          return const Err(MalformedResponse());
        }
    }
  }

  ServiceResult<Command> run(
    FileJob job,
    ItemRef author,
    List<int> fileIds,
  ) async {
    final authorId = _scope(author, null).$1;
    if (fileIds.isEmpty || fileIds.any((file) => file <= 0)) {
      throw ArgumentError.value(fileIds, 'fileIds', 'nothing to run on');
    }
    if (job == FileJob.rename) {
      if (await renamingAllowed() case Err(:final error)) return Err(error);
    }
    return _api.shared.startCommand(
      switch (job) {
        FileJob.rename => 'RenameFiles',
        FileJob.retag => 'RetagFiles',
      },
      {'authorId': authorId, 'files': fileIds},
    );
  }

  Future<Map<int, String>> _titles(int authorId, int? bookId) async {
    final files = bookId == null
        ? await _api.authorFiles(authorId)
        : await _api.bookFiles(bookId);
    final books = await _api.books(authorId);
    if ((files, books) case (Ok(value: final files), Ok(value: final books))) {
      final titles = {
        for (final book in books)
          if (book['title'] case final String title) book['id']: title,
      };
      return {
        for (final file in files)
          if (file['id'] case final int id) id: ?titles[file['bookId']],
      };
    }
    return const {};
  }

  (int, int?) _scope(ItemRef author, ItemRef? book) {
    if (author.instanceId != _api.instanceId ||
        author.kind != MediaKind.author) {
      throw ArgumentError.value(author.kind, 'kind', 'not an author');
    }
    if (book != null &&
        (book.instanceId != _api.instanceId || book.kind != MediaKind.book)) {
      throw ArgumentError.value(book.kind, 'kind', 'not a book');
    }
    return (author.remoteId, book?.remoteId);
  }
}
