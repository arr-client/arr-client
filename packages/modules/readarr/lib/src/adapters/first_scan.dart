library;

import 'package:core/core.dart';

import '../api/readarr_api.dart';
import '../l10n/generated/readarr_localizations.dart';
import '../models/json_fields.dart';

typedef _Refreshing = ({String name, int count, bool queued});

ServiceResult<String?> firstScanOf(ReadarrApi api, JsonObject author) async {
  if (author['addOptions'] is! JsonObject) return const Ok(null);
  final int id;
  try {
    id = requireInt(author, 'id');
  } on FormatException {
    return const Err(MalformedResponse());
  }
  return switch (await api.commands()) {
    Ok(:final value) => Ok(
      value.any((command) => _scans(command, id))
          ? optionalText(author, 'authorName') ?? ''
          : null,
    ),
    Err(:final error) => Err(_ofAList(error)),
  };
}

ServiceResult<void> changeAuthorsUnlessRefreshing(
  ReadarrApi api,
  List<int> authorIds,
  ServiceResult<void> Function() write,
) async {
  if (authorIds.isEmpty) return write();
  final List<JsonObject> scans;
  switch (await api.commands()) {
    case Err(:final error):
      return Err(_ofAList(error));
    case Ok(:final value):
      scans = value.where(_isScan).toList();
  }
  final scanned = {
    for (final id in authorIds)
      if (scans.any((command) => _covers(command, id))) id,
  };
  if (scanned.isEmpty) return write();
  final List<JsonObject> held;
  switch (await api.authors()) {
    case Err(:final error):
      return Err(_ofAList(error));
    case Ok(:final value):
      held = value.where((author) => scanned.contains(author['id'])).toList();
  }
  final waiting = held
      .where((author) => author['addOptions'] is JsonObject)
      .firstOrNull;
  if (waiting != null) {
    final name = optionalText(waiting, 'authorName') ?? '';
    return Err(
      NotReady(
        (context) => ReadarrLocalizations.of(context).changeWhileScanning(name),
      ),
    );
  }
  final refreshing = _refreshing(held, scans);
  return refreshing == null ? write() : Err(_stillRefreshing(refreshing));
}

_Refreshing? _refreshing(List<JsonObject> held, List<JsonObject> scans) {
  final refreshes = scans.where(_isRefresh).toList();
  final refreshed = [
    for (final author in held)
      if (refreshes.any((command) => _covers(command, author['id']! as int)))
        author,
  ];
  final first = refreshed.firstOrNull;
  if (first == null) return null;
  return (
    name: optionalText(first, 'authorName') ?? '',
    count: refreshed.length,
    queued: !refreshes.any(
      (command) =>
          command['status'] == 'started' &&
          _covers(command, first['id']! as int),
    ),
  );
}

NotReady _stillRefreshing(_Refreshing refreshing) {
  final state = refreshing.queued ? 'queued' : 'running';
  return NotReady(
    (context) => refreshing.count > 1
        ? ReadarrLocalizations.of(context)
              .changeWhileRefreshingSome(refreshing.count, state)
        : ReadarrLocalizations.of(context)
              .changeWhileRefreshing(refreshing.name, state),
  );
}

ServiceFailure _ofAList(ServiceFailure failure) =>
    failure is NotFound ? const ServerError(statusCode: 404) : failure;

bool _scans(JsonObject command, int authorId) =>
    _isScan(command) && _covers(command, authorId);

bool _covers(JsonObject command, int authorId) {
  final body = objectIn(command, 'body');
  if (body['authorId'] case final int one) return one == authorId;
  return switch (body['authorIds']) {
    final List<Object?> ids when ids.isNotEmpty => ids.contains(authorId),
    _ => true,
  };
}

bool _isScan(JsonObject command) =>
    (_isRefresh(command) || command['name'] == 'RescanFolders') &&
    const {'queued', 'started'}.contains(command['status']);

bool _isRefresh(JsonObject command) =>
    const {'RefreshAuthor', 'BulkRefreshAuthor'}.contains(command['name']) &&
    const {'queued', 'started'}.contains(command['status']);
