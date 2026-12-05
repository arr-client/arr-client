import 'dart:async';
import 'dart:convert';

import 'package:core/core.dart';

import '../contract/manage_support.dart';
import '../contract/support.dart';

List<Map<String, Object?>> renamePairs() => [
  {
    'seriesId': 1,
    'seasonNumber': 1,
    'episodeNumbers': [1],
    'episodeFileId': 11,
    'existingPath': 'Season 1/Pioneer.One.S01E01.mkv',
    'newPath': 'Season 1/Pioneer One - S01E01 - Earthfall.mkv',
  },
  {
    'seriesId': 1,
    'seasonNumber': 1,
    'episodeNumbers': [2, 3],
    'episodeFileId': 12,
    'existingPath': 'Season 1/pioneer one s01e02e03 hdtv.mkv',
    'newPath': 'Season 1/Pioneer One - S01E02-E03 - The Man From Mars.mkv',
  },
  {
    'seriesId': 1,
    'seasonNumber': 1,
    'episodeNumbers': [4],
    'episodeFileId': 14,
    'existingPath': 'Season 01/Pioneer.One.S01E04.mkv',
    'newPath': 'Season 1/Pioneer One - S01E04 - Triangular Diplomacy.mkv',
  },
];

class RenameServer extends ManageServer {
  List<Map<String, Object?>> preview = renamePairs();

  final commandBodies = <Map<String, Object?>>[];

  Completer<void>? holdCommand;

  String commandStatus = 'queued';

  String commandResult = 'unknown';

  int commandId = 5;

  int get previews => requests
      .where(
        (request) =>
            request.method == HttpMethod.get && request.path == 'api/v3/rename',
      )
      .length;

  Map<String, Object?> get renameCommand => {
    ...record('rename_command_files'),
    'id': commandId,
    'status': commandStatus,
    'result': commandResult,
  };

  @override
  Future<Result<ServiceResponse, HttpError>> send(
    ServiceRequest request,
  ) async {
    final path = request.path.replaceFirst('api/v3/', '');
    if (request.method == HttpMethod.get && path == 'rename') {
      requests.add(request);
      return always ?? overrides[path] ?? FakeSonarr.body(jsonEncode(preview));
    }
    if (request.method == HttpMethod.get && path == 'command/$commandId') {
      requests.add(request);
      return always ?? FakeSonarr.body(jsonEncode(renameCommand));
    }
    if (request.method == HttpMethod.post && path == 'command') {
      final body = sentBody(request)! as Map<String, Object?>;
      if ((body['name']! as String).startsWith('Rename')) {
        requests.add(request);
        commandBodies.add(body);
        await holdCommand?.future;
        return always ??
            writeAnswer ??
            FakeSonarr.body(
              jsonEncode(renameCommand),
              status: 201,
              write: true,
            );
      }
    }
    return super.send(request);
  }
}
