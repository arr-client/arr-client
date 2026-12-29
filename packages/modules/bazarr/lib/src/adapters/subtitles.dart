import 'package:core/core.dart';

import '../api/bazarr_api.dart';
import '../models/bazarr_records.dart';
import '../models/provider_status.dart';
import '../models/upload_rules.dart';
import '../models/waiting.dart';
import '../subtitles_route.dart';

const _pageLength = 50;
const _titleHistoryLength = 10;
const _waitingMovies = 24;
const _waitingEpisodes = 200;

typedef _Target = ({SubtitleMediaType kind, int id, Map<String, String> query});

_Target? _target(SubtitleMedia media) => switch (media) {
  SubtitleMedia(kind: SubtitleKind.movie, :final radarrId?) => (
    kind: SubtitleMediaType.movie,
    id: radarrId,
    query: {'radarrid': '$radarrId'},
  ),
  SubtitleMedia(
    kind: SubtitleKind.episode,
    :final seriesId?,
    :final episodeId?,
  ) =>
    (
      kind: SubtitleMediaType.episode,
      id: episodeId,
      query: {'seriesid': '$seriesId', 'episodeid': '$episodeId'},
    ),
  _ => null,
};

const _unsupported = Validation([]);

const _blacklistable = {
  SubtitleAction.downloaded,
  SubtitleAction.manuallyDownloaded,
  SubtitleAction.upgraded,
};

final class BazarrSubtitleProvider implements SubtitleOverview {
  BazarrSubtitleProvider(this._api, this.instanceId);

  final BazarrApi _api;

  final String instanceId;

  @override
  ServiceResult<ResultPage<SubtitleTitle>> browseSeries({int page = 1}) =>
      _titles('series', seriesTitle, page);

  @override
  ServiceResult<ResultPage<SubtitleTitle>> browseMovies({int page = 1}) =>
      _titles('movies', movieTitle, page);

  ServiceResult<ResultPage<SubtitleTitle>> _titles(
    String path,
    SubtitleTitle Function(JsonObject record) read,
    int page,
  ) => _api.titles(
    path,
    (json) => pageOf(json, read, page: page, length: _pageLength),
    start: (page - 1) * _pageLength,
    length: _pageLength,
  );

  @override
  ServiceResult<List<SubtitleTitle>> browseEpisodes(int seriesId) =>
      _api.episodes(
        seriesId,
        (json) => dataRecords(json).map(episodeTitle).toList(),
      );

  @override
  ServiceResult<ResultPage<SubtitleWant>> wanted(
    SubtitleMediaType type, {
    int page = 1,
  }) => _api.wanted(
    type,
    (json) => pageOf(
      json,
      (record) => wantRecord(record, type),
      page: page,
      length: _pageLength,
    ),
    start: (page - 1) * _pageLength,
    length: _pageLength,
  );

  @override
  ServiceResult<ResultPage<SubtitleHistoryEvent>> history(
    SubtitleMediaType type, {
    int page = 1,
  }) => _api.history(
    type,
    (json) => pageOf(
      json,
      (record) => historyRecord(record, type),
      page: page,
      length: _pageLength,
    ),
    start: (page - 1) * _pageLength,
    length: _pageLength,
  );

  @override
  ServiceResult<ResultPage<SubtitleBlacklistEntry>> blacklist(
    SubtitleMediaType type, {
    int page = 1,
  }) => switch (type) {
    SubtitleMediaType.movie => _api.blacklist(
      type,
      (json) => blacklistPage(json, type, page: 1),
    ),
    SubtitleMediaType.episode => _api.blacklist(
      type,
      (json) => blacklistPage(json, type, page: page, length: _pageLength),
      start: (page - 1) * _pageLength,
      length: _pageLength,
    ),
  };

  @override
  ServiceResult<List<SubtitleHistoryEvent>> titleHistory(
    SubtitleMedia media,
  ) async {
    final target = _target(media);
    if (target == null) return const Ok([]);
    return _api.titleHistory(target.kind, target.id, (json) {
      final records = dataRecords(json);
      final own = [
        for (final record in records)
          if (historyRecord(record, target.kind) case final event
              when event.mediaRef == media)
            event,
      ];
      if (own.isEmpty && records.isNotEmpty) {
        throw const FormatException('The filter was ignored');
      }
      return own;
    }, length: _titleHistoryLength);
  }

  @override
  ServiceResult<SubtitleTitle> forMedia(SubtitleMedia media) async {
    final found = await _recordsOf(media);
    return switch (found) {
      Err(:final error) => Err(error),
      Ok(:final value) => switch (value
          .where((title) => title.media == media)
          .firstOrNull) {
        final title? => Ok(title),
        null => const Err(NotFound()),
      },
    };
  }

  ServiceResult<List<SubtitleTitle>> _recordsOf(SubtitleMedia media) async {
    List<SubtitleTitle> movies(Object? json) =>
        dataRecords(json).map(movieTitle).toList();
    List<SubtitleTitle> series(Object? json) =>
        dataRecords(json).map(seriesTitle).toList();
    List<SubtitleTitle> episodes(Object? json) =>
        dataRecords(json).map(episodeTitle).toList();

    return switch (media) {
      SubtitleMedia(kind: SubtitleKind.movie, :final radarrId?) => _api.movie(
        radarrId,
        movies,
      ),
      SubtitleMedia(kind: SubtitleKind.series, :final seriesId?) => _api.series(
        seriesId,
        series,
      ),
      SubtitleMedia(kind: SubtitleKind.episode, :final episodeId?) =>
        _api.episode(episodeId, episodes),
      _ => const Err(_unsupported),
    };
  }

  @override
  ServiceResult<void> autoSearch(
    SubtitleMedia media,
    SubtitleLanguage language,
  ) async => switch (_target(media)) {
    final target? => _api.search(target.kind, target.query, language),
    null => const Err(_unsupported),
  };

  @override
  ServiceResult<List<SubtitleCandidate>> manualSearch(
    SubtitleMedia media,
  ) async => switch (_target(media)) {
    final target? => _api.providers(
      target.kind,
      target.id,
      (json) => dataRecords(json).map(candidateRecord).toList(),
    ),
    null => const Err(_unsupported),
  };

  @override
  ServiceResult<void> download(
    SubtitleMedia media,
    SubtitleCandidate candidate,
  ) async => switch (_target(media)) {
    final target? => _api.download(target.kind, target.query, candidate),
    null => const Err(_unsupported),
  };

  @override
  ServiceResult<void> delete(SubtitleFile file) async =>
      switch ((file.mediaType, file.seriesId)) {
        (SubtitleMediaType.movie, _) => _api.delete({
          'radarrid': '${file.mediaId}',
        }, file),
        (SubtitleMediaType.episode, final seriesId?) => _api.delete({
          'seriesid': '$seriesId',
          'episodeid': '${file.mediaId}',
        }, file),
        (SubtitleMediaType.episode, null) => const Err(_unsupported),
      };

  @override
  ServiceResult<void> sync(SubtitleFile file) => _api.sync(file);

  @override
  ServiceResult<void> upload(SubtitleMedia media, SubtitleUpload upload) async {
    final target = _target(media);
    if (target == null ||
        upload.language.code.isEmpty ||
        upload.bytes.isEmpty ||
        upload.bytes.length > uploadMaxBytes ||
        !isUploadName(upload.filename)) {
      return const Err(_unsupported);
    }
    return _api.upload(target.kind, target.query, upload);
  }

  @override
  ServiceResult<void> addToBlacklist(SubtitleHistoryEvent event) async {
    final source = event.blacklistSource;
    final provider = event.provider;
    final code = event.language.code;
    final target = _target(event.mediaRef);
    final subsId = source?.subsId;
    if (source == null ||
        subsId == null ||
        provider == null ||
        code.isEmpty ||
        target == null ||
        event.blacklisted ||
        !_blacklistable.contains(event.kind)) {
      return const Err(_unsupported);
    }
    return _api.blacklistAdd(
      target.kind,
      target.query,
      provider: provider,
      subsId: subsId,
      language: code,
      path: source.path,
    );
  }

  @override
  ServiceResult<void> removeFromBlacklist(SubtitleBlacklistEntry entry) async {
    final provider = entry.provider;
    final subsId = entry.subsId;
    if (provider == null || subsId == null) return const Err(_unsupported);
    return _api.blacklistRemove(
      switch (entry.mediaRef.kind) {
        SubtitleKind.movie => SubtitleMediaType.movie,
        SubtitleKind.series ||
        SubtitleKind.episode => SubtitleMediaType.episode,
      },
      provider: provider,
      subsId: subsId,
    );
  }

  @override
  ServiceResult<SubtitleSummary> summary() async {
    final answers = await Future.wait([
      _api.wanted(SubtitleMediaType.movie, wantedTotal, start: 0, length: 1),
      _api.wanted(SubtitleMediaType.episode, wantedTotal, start: 0, length: 1),
      _api.systemStatus(companions),
    ]);
    final [movies, episodes, status] = answers;
    final failure = [
      for (final answer in answers)
        if (answer case Err(:final error)) error,
    ];
    if (failure.length == answers.length) return Err(failure.first);
    return Ok(
      SubtitleSummary(
        wantedMovies: movies is Ok<int, ServiceFailure> ? movies.value : null,
        wantedEpisodes: episodes is Ok<int, ServiceFailure>
            ? episodes.value
            : null,
        companions: status is Ok<SubtitleCompanions, ServiceFailure>
            ? status.value
            : null,
      ),
    );
  }

  @override
  ServiceResult<SubtitleWaitingRead> waiting() async {
    final answers = await Future.wait([
      _api.wanted(
        SubtitleMediaType.movie,
        (json) => pageOf(
          json,
          (record) => wantRecord(record, SubtitleMediaType.movie),
          page: 1,
          length: _waitingMovies,
        ),
        start: 0,
        length: _waitingMovies,
      ),
      _api.wanted(
        SubtitleMediaType.episode,
        (json) => pageOf(
          json,
          (record) => wantRecord(record, SubtitleMediaType.episode),
          page: 1,
          length: _waitingEpisodes,
        ),
        start: 0,
        length: _waitingEpisodes,
      ),
    ]);
    final [movies, episodes] = answers;
    final shown = interleaved(
      switch (episodes) {
        Ok(:final value) => waitingSeries(value.items, partial: value.hasMore),
        Err() => const [],
      },
      switch (movies) {
        Ok(:final value) => waitingMovies(value.items),
        Err() => const [],
      },
    );
    if (shown.isEmpty) {
      for (final answer in [movies, episodes]) {
        if (answer case Err(:final error)) return Err(error);
      }
    }
    return Ok(
      SubtitleWaitingRead(
        entries: shown,
        partial: movies is Err || episodes is Err,
      ),
    );
  }

  @override
  ServiceResult<SubtitleProviderCounts> providerCounts() => _api
      .providerStatuses((json) => countProviders(readProviderStatuses(json)));

  @override
  ModuleRoute tabRoute(SubtitleEntryTab tab) => ModuleRoute(
    instanceId: instanceId,
    path: subtitlesPattern,
    query: {tabParameter: tab.name},
  );

  @override
  ModuleRoute providersRoute() =>
      ModuleRoute(instanceId: instanceId, path: providersPattern);

  @override
  ModuleRoute entryRoute() =>
      ModuleRoute(instanceId: instanceId, path: subtitlesPattern);

  @override
  ModuleRoute detailRoute(SubtitleMedia media) => mediaRoute(instanceId, media);
}
