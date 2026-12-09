library;

import 'package:core/core.dart';

import '../api/readarr_api.dart';
import '../l10n/generated/readarr_localizations.dart';
import '../models/json_fields.dart';
import '../models/quality_choice.dart';
import 'first_scan.dart';

enum EditionEffect { keepsFiles, movesFiles, unknown }

const _bookshelfPackager = 'pennydreadful';

const _lastReadarrPatch = 18;

final class ReadarrBookEditor {
  ReadarrBookEditor(this._api);

  final ReadarrApi _api;

  ServiceResult<List<QualityChoice>> qualities() async {
    switch (await _api.qualityDefinitions()) {
      case Err(:final error):
        return Err(error);
      case Ok(:final value):
        final choices = readQualityChoices(value);
        return choices.isEmpty ? const Err(MalformedResponse()) : Ok(choices);
    }
  }

  Future<EditionEffect> editionEffect() async =>
      switch (await _api.systemStatus()) {
        Ok(:final value) => _effectOf(value),
        Err() => EditionEffect.unknown,
      };

  ServiceResult<void> setQuality(
    ItemRef book,
    MediaFile file,
    QualityChoice choice,
  ) async {
    final bookId = _bookId(book);
    final List<JsonObject> files;
    switch (await _api.bookFiles(bookId)) {
      case Err(:final error):
        return Err(error);
      case Ok(:final value):
        files = value;
    }
    final record = files.where((now) => now['id'] == file.id).firstOrNull;
    if (record == null) return const Err(Conflict());
    final quality = objectIn(record, 'quality');
    if (record['path'] != file.path ||
        objectIn(quality, 'quality')['id'] != file.quality?.id) {
      return const Err(Conflict());
    }
    return _api.setBookFileQuality(file.id, {
      'quality': choice.definition,
      'revision': ?quality['revision'],
    });
  }

  ServiceResult<void> setEdition(
    ItemRef book, {
    required int editionId,
    required int? currentId,
    required bool switched,
    required bool switchesEditions,
  }) async {
    final bookId = _bookId(book);
    final JsonObject record;
    switch (await _api.book(bookId)) {
      case Err(:final error):
        return Err(error);
      case Ok(:final value):
        record = value;
    }
    final List<JsonObject> editions;
    switch (await _api.editions(bookId)) {
      case Err(:final error):
        return Err(error);
      case Ok(:final value):
        editions = value;
    }
    final inUse = editions
        .where((edition) => edition['monitored'] == true)
        .firstOrNull?['id'];
    if (record['id'] != bookId ||
        inUse != currentId ||
        (record['anyEditionOk'] == true) != switched ||
        !editions.any(
          (edition) =>
              edition['id'] == editionId && edition['bookId'] == bookId,
        )) {
      return const Err(Conflict());
    }
    final authorId = optionalPositive(record, 'authorId');
    if (authorId == null) return const Err(MalformedResponse());
    switch (await _api.author(authorId)) {
      case Err(:final error):
        return Err(error);
      case Ok(value: final author):
        switch (await firstScanOf(_api, author)) {
          case Err(:final error):
            return Err(error);
          case Ok(value: final name?):
            return Err(
              NotReady(
                (context) =>
                    ReadarrLocalizations.of(context).editionWhileScanning(name),
              ),
            );
          case Ok():
        }
    }
    return _api.updateBook(bookId, {
      ...record,
      'anyEditionOk': switchesEditions,
      'editions': [
        for (final edition in editions)
          {...edition, 'monitored': edition['id'] == editionId},
      ],
    });
  }

  int _bookId(ItemRef book) =>
      book.instanceId == _api.instanceId && book.kind == MediaKind.book
      ? book.remoteId
      : throw ArgumentError.value(book.kind, 'kind', 'not a book');
}

EditionEffect _effectOf(JsonObject status) {
  if (status['packageAuthor'] == _bookshelfPackager) {
    return EditionEffect.movesFiles;
  }
  final parts = (optionalText(status, 'version') ?? '')
      .split('.')
      .map(int.tryParse)
      .toList();
  return switch (parts) {
    [0, 4, final patch?, ...] when patch <= _lastReadarrPatch =>
      EditionEffect.keepsFiles,
    _ => EditionEffect.unknown,
  };
}
