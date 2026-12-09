part of '../servarr_client.dart';

const _searchTimeout = Duration(minutes: 2);

const _grabTargetFields = [
  'movieId',
  'episodeId',
  'seriesId',
  'seasonNumber',
  'albumId',
  'artistId',
  'bookId',
  'authorId',
];

mixin _ServarrManage on _ServarrActivity {
  ServiceResult<List<Release>> releases(
    Map<String, int> target, {
    bool flags = false,
  }) async {
    if (target.isEmpty) return const Err(Validation([]));
    final searched = Map<String, int>.unmodifiable(target);
    return _client._send(
      HttpMethod.get,
      'release',
      (json) => [
        for (final record in asObjects(json))
          releaseRecord(record, searched, flags: flags),
      ],
      query: {
        for (final MapEntry(:key, :value) in searched.entries) key: ['$value'],
      },
      timeout: _searchTimeout,
    );
  }

  ServiceResult<List<Release>> textSearch(Map<String, List<String>> query) =>
      _client._send(
        HttpMethod.get,
        'search',
        (json) => [
          for (final record in asObjects(json)) releaseRecord(record, const {}),
        ],
        query: query,
        timeout: _searchTimeout,
      );

  ServiceResult<void> grabAs(
    Release release,
    Map<String, Object?> match, {
    String path = 'release',
  }) => _accepted(
    path,
    asObject,
    JsonBody({'guid': release.guid, 'indexerId': release.indexerId, ...match}),
  );

  ServiceResult<void> grab(
    Release release, {
    String path = 'release',
    int? downloadClientId,
  }) => _accepted(
    path,
    asObject,
    JsonBody({
      'guid': release.guid,
      'indexerId': release.indexerId,
      'downloadClientId': ?downloadClientId,
      if (!release.downloadAllowed)
        for (final field in _grabTargetFields)
          field: ?release.searchTarget[field],
    }),
  );

  ServiceResult<Set<ReleaseKey>> grabBulk(
    List<Release> releases, {
    String path = 'search/bulk',
  }) async {
    final keys = {for (final release in releases) release.key};
    if (releases.isEmpty || keys.length != releases.length) {
      return const Err(Validation([]));
    }
    return _accepted(
      path,
      (json) => {
        for (final record in asObjects(json))
          if (record
              case {'indexerId': final int indexerId, 'guid': final String guid}
              when keys.contains((indexerId: indexerId, guid: guid)))
            (indexerId: indexerId, guid: guid),
      },
      JsonBody([
        for (final release in releases)
          {'guid': release.guid, 'indexerId': release.indexerId},
      ]),
    );
  }

  ServiceResult<Command> startCommand(String name, JsonObject target) async {
    if (target.isEmpty ||
        target.values.any((value) => value is List && value.isEmpty)) {
      return const Err(Validation([]));
    }
    return _accepted(
      'command',
      (json) => readCommand(asObject(json)),
      JsonBody({'name': name, ...target}),
    );
  }

  ServiceResult<void> renamingAllowed(String setting) async {
    final read = await _client.read('config/naming', (json) {
      final allowed = asObject(json)[setting];
      return allowed is bool
          ? allowed
          : throw const FormatException('No renaming setting');
    });
    return switch (read) {
      Ok(value: true) => const Ok(null),
      Ok() => const Err(RenamingRefused()),
      Err(:final error) => Err(RenamingRefused(unread: error)),
    };
  }

  ServiceResult<Command> startRename(
    String setting,
    String name,
    JsonObject target,
  ) async => switch (await renamingAllowed(setting)) {
    Err(:final error) => Err(error),
    Ok() => await startCommand(name, target),
  };

  ServiceResult<Command> startWholeLibraryCommand(
    String name, [
    JsonObject fields = const {},
  ]) => _accepted(
    'command',
    (json) => readCommand(asObject(json)),
    JsonBody({'name': name, ...fields}),
  );

  ServiceResult<void> update(
    String path,
    void Function(JsonObject record) change,
  ) async {
    final read = await _client.read(path, (json) {
      final record = asObject(json);
      change(record);
      return record;
    });
    return switch (read) {
      Err(:final error) => Err(error),
      Ok(:final value) => await _write(
        HttpMethod.put,
        path,
        body: JsonBody(value),
      ),
    };
  }

  ServiceResult<void> edit(String path, ItemEdit changes) async {
    final fields = <String, Object?>{
      'monitored': ?changes.monitored,
      'qualityProfileId': ?changes.qualityProfileId,
      'metadataProfileId': ?changes.metadataProfileId,
      'tags': ?changes.tagIds?.toList(),
      if (changes.seriesType case final type? when type != SeriesType.unknown)
        'seriesType': type.name,
      'seasonFolder': ?changes.seasonFolder,
      if (changes.monitorNewItems case final newItems?
          when newItems != MonitorNewItems.unknown)
        'monitorNewItems': newItems.wire,
      if (changes.minimumAvailability case final availability?
          when availability != MinimumAvailability.unknown)
        'minimumAvailability': availability.name,
    };
    if (fields.isEmpty) return const Ok(null);
    return update(path, (record) => record.addAll(fields));
  }

  ServiceResult<void> bulkEdit(
    String path, {
    required String idsField,
    required List<int> ids,
    required BulkEdit changes,
  }) async {
    final tags = changes.tagIds;
    final fields = <String, Object?>{
      'monitored': ?changes.monitored,
      'qualityProfileId': ?changes.qualityProfileId,
      'metadataProfileId': ?changes.metadataProfileId,
      if (changes.seriesType case final type? when type != SeriesType.unknown)
        'seriesType': type.name,
      'seasonFolder': ?changes.seasonFolder,
      if (changes.monitorNewItems case final newItems?
          when newItems != MonitorNewItems.unknown)
        'monitorNewItems': newItems.wire,
      if (tags != null &&
          (tags.isNotEmpty || changes.tagChange == TagChange.replace)) ...{
        'tags': tags.toList(),
        'applyTags': changes.tagChange.name,
      },
    };
    if (ids.isEmpty || fields.isEmpty) return const Ok(null);
    return _write(
      HttpMethod.put,
      path,
      body: JsonBody({idsField: ids, ...fields}),
    );
  }

  ServiceResult<T> _accepted<T>(
    String path,
    T Function(Object? json) decode,
    RequestBody body,
  ) async {
    final result = await _client._send(
      HttpMethod.post,
      path,
      decode,
      body: body,
    );
    return switch (result) {
      Err(error: MalformedResponse()) => const Err(OutcomeUnknown()),
      _ => result,
    };
  }
}
