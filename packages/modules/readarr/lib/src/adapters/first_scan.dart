library;

import 'package:core/core.dart';

import '../api/readarr_api.dart';
import '../models/json_fields.dart';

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
    Err(:final error) => Err(
      error is NotFound ? const ServerError(statusCode: 404) : error,
    ),
  };
}

bool _scans(JsonObject command, int authorId) {
  if (!const {
        'RefreshAuthor',
        'BulkRefreshAuthor',
        'RescanFolders',
      }.contains(command['name']) ||
      !const {'queued', 'started'}.contains(command['status'])) {
    return false;
  }
  final body = objectIn(command, 'body');
  if (body['authorId'] case final int one) return one == authorId;
  return switch (body['authorIds']) {
    final List<Object?> ids when ids.isNotEmpty => ids.contains(authorId),
    _ => true,
  };
}
