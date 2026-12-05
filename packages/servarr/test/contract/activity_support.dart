import 'package:core/core.dart';
import 'package:servarr/servarr.dart';

import 'support.dart';

ItemRef itemRef(MediaKind kind, int id) =>
    ItemRef(instanceId: instanceId, kind: kind, remoteId: id);

ServarrImportMapping mapping(Service service) => service == radarr
    ? (
        match: (record) => (
          item: switch (record['movie']) {
            {'id': final int id} => itemRef(MediaKind.movie, id),
            _ => null,
          },
          episodeIds: const <int>[],
          images: const <MediaImage>[],
        ),
        ids: (candidate) => {'movieId': ?candidate.matchedRef?.remoteId},
      )
    : (
        match: (record) => (
          item: switch (record) {
            {'seriesId': final int id} ||
            {'series': {'id': final int id}} => itemRef(MediaKind.series, id),
            _ => null,
          },
          episodeIds: [
            if (record['episodes'] case final List<Object?> episodes)
              for (final episode in episodes)
                if (episode case {'id': final int id}) id,
          ],
          images: const <MediaImage>[],
        ),
        ids: (candidate) => {
          'seriesId': ?candidate.matchedRef?.remoteId,
          'seasonNumber': ?candidate.rawJson['seasonNumber'],
          'episodeIds': candidate.episodeIds,
        },
      );

FakeServer only(String path, Reply reply) => FakeServer(
  (request) => request.path == 'api/v3/$path' ? reply : const Reply(404, ''),
);

QueueItem waiting({String? downloadId = 'ABCDEF01'}) => QueueItem(
  id: 1,
  title: 'Some.Release-GRP',
  status: QueueStatus.completed,
  trackedState: TrackedState.importBlocked,
  severity: QueueSeverity.warning,
  progress: 1,
  sizeLeft: 0,
  protocol: DownloadProtocol.torrent,
  downloadId: downloadId,
  needsManualImport: true,
);
