library;

import 'package:core/core.dart';

import '../api/readarr_api.dart';
import '../models/unmapped_record.dart';

final class ReadarrUnmapped {
  ReadarrUnmapped(this._api);

  final ReadarrApi _api;

  ServiceResult<List<UnmappedFile>> files() async {
    final List<JsonObject> records;
    switch (await _api.unmappedFiles()) {
      case Ok(:final value):
        records = value;
      case Err(:final error):
        return Err(error);
    }
    final List<JsonObject> roots;
    switch (await _api.rootFolders()) {
      case Ok(:final value):
        roots = value;
      case Err(:final error):
        return Err(error);
    }
    return _reading(
      () =>
          [for (final record in records) readUnmappedFile(record, roots)]
            ..sort(compareUnmapped),
    );
  }

  ServiceResult<ScanCheck> checkScan() async {
    final List<JsonObject> roots;
    switch (await _api.rootFolders()) {
      case Ok(:final value):
        roots = value;
      case Err(:final error):
        return Err(error);
    }
    final settings = await _tagSettings();
    return Ok(
      ScanCheck(
        refused: roots.any(mayBeCalibre) && !keepsExistingFiles(settings),
        scrub: readTagScrub(settings),
      ),
    );
  }

  Future<TagScrub> tagScrub() async => readTagScrub(await _tagSettings());

  Future<JsonObject?> _tagSettings() async =>
      switch (await _api.tagSettings()) {
        Ok(:final value) => value,
        Err() => null,
      };

  ServiceResult<Command> addMissing() async => switch (await checkScan()) {
    Ok(value: ScanCheck(refused: false)) => _api.shared.startCommand(
      'RescanFolders',
      {'addNewAuthors': true, 'filter': 'matched'},
    ),
    Ok() => const Err(Conflict()),
    Err(:final error) => Err(error),
  };

  ServiceResult<List<MatchAuthor>> authors() async =>
      switch (await _api.authors()) {
        Ok(:final value) => _reading(
          () =>
              [for (final record in value) readMatchAuthor(record)]
                ..sort((a, b) => _byName(a.name, b.name)),
        ),
        Err(:final error) => Err(error),
      };

  ServiceResult<List<MatchBook>> books(int authorId) async =>
      switch (await _api.books(authorId)) {
        Ok(:final value) => _reading(
          () =>
              [for (final record in value) readMatchBook(record)]
                ..sort((a, b) => _byName(a.title, b.title)),
        ),
        Err(:final error) => Err(error),
      };

  ServiceResult<List<MatchEdition>> editions(int bookId) async =>
      switch (await _api.editions(bookId)) {
        Ok(:final value) => _reading(
          () => [for (final record in value) ?readMatchEdition(record)]
            ..sort(
              (a, b) => a.monitored == b.monitored
                  ? _byName(a.title, b.title)
                  : (a.monitored ? -1 : 1),
            ),
        ),
        Err(:final error) => Err(error),
      };

  ServiceResult<Command> match(
    UnmappedFile file,
    FileMatch match, {
    void Function()? onSend,
  }) async {
    final UnmappedFile now;
    switch (await _current(file)) {
      case Ok(:final value):
        now = value;
      case Err(:final error):
        return Err(error);
    }
    onSend?.call();
    return _api.shared.startCommand('ManualImport', {
      'importMode': 'auto',
      'replaceExistingFiles': false,
      'files': [
        {
          'path': now.path,
          'authorId': match.author.id,
          'bookId': match.book.id,
          'foreignEditionId': match.edition.foreignEditionId,
          'quality': ?now.rawQuality,
          'disableReleaseSwitching': false,
        },
      ],
    });
  }

  ServiceResult<bool> isMatched(UnmappedFile file, FileMatch match) async =>
      switch (await _api.bookFiles(match.book.id)) {
        Ok(:final value) => Ok(
          value.any((record) => record['path'] == file.path),
        ),
        Err(:final error) => Err(error),
      };

  ServiceResult<void> delete(UnmappedFile file) async =>
      switch (await _current(file)) {
        Ok(:final value) => _api.deleteBookFile(value.id),
        Err(:final error) => Err(error),
      };

  ServiceResult<UnmappedFile> _current(UnmappedFile file) async {
    switch (await files()) {
      case Err(:final error):
        return Err(error);
      case Ok(:final value):
        final now = value
            .where((now) => now.id == file.id && now.path == file.path)
            .firstOrNull;
        if (now == null) return const Err(NotFound());
        if (now.block != null) return const Err(Conflict());
        return Ok(now);
    }
  }

  Result<T, ServiceFailure> _reading<T>(T Function() read) {
    try {
      return Ok(read());
    } on FormatException {
      return const Err(MalformedResponse());
    }
  }

  static int _byName(String a, String b) =>
      a.toLowerCase().compareTo(b.toLowerCase());
}
