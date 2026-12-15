library;

import 'dart:convert';
import 'dart:isolate';

import 'package:core/core.dart';

const logLimit = 16 * 1024 * 1024;

const _offIsolateAbove = 1024 * 1024;

const _searchTimeout = Duration(minutes: 2);

const _inlineWriteTimeout = Duration(minutes: 5);

String _plural(SubtitleMediaType kind) => switch (kind) {
  SubtitleMediaType.movie => 'movies',
  SubtitleMediaType.episode => 'episodes',
};

String _flag(bool value) => value ? 'True' : 'False';

String _lowerFlag(bool value) => value ? 'true' : 'false';

Map<String, List<String>> _single(Map<String, String> query) => {
  for (final MapEntry(:key, :value) in query.entries) key: [value],
};

Object? _parsed(String text) {
  try {
    return jsonDecode(text);
  } on FormatException {
    return const _Unreadable();
  }
}

final class _Unreadable {
  const _Unreadable();
}

bool isWebPage(String text) => text.trimLeft().startsWith('<');

final class BazarrApi {
  const BazarrApi(this._http);

  final ServiceHttpClient _http;

  ServiceResult<T> titles<T>(
    String path,
    T Function(Object? json) decode, {
    required int start,
    required int length,
  }) => _read(path, decode, query: {'start': '$start', 'length': '$length'});

  ServiceResult<T> series<T>(int seriesId, T Function(Object? json) decode) =>
      _read('series', decode, query: {'seriesid[]': '$seriesId'});

  ServiceResult<T> movie<T>(int radarrId, T Function(Object? json) decode) =>
      _read('movies', decode, query: {'radarrid[]': '$radarrId'});

  ServiceResult<T> episodes<T>(int seriesId, T Function(Object? json) decode) =>
      _read('episodes', decode, query: {'seriesid[]': '$seriesId'});

  ServiceResult<T> episode<T>(int episodeId, T Function(Object? json) decode) =>
      _read('episodes', decode, query: {'episodeid[]': '$episodeId'});

  ServiceResult<T> wanted<T>(
    SubtitleMediaType kind,
    T Function(Object? json) decode, {
    required int start,
    required int length,
  }) => titles('${_plural(kind)}/wanted', decode, start: start, length: length);

  ServiceResult<T> history<T>(
    SubtitleMediaType kind,
    T Function(Object? json) decode, {
    required int start,
    required int length,
  }) =>
      titles('${_plural(kind)}/history', decode, start: start, length: length);

  ServiceResult<T> blacklist<T>(
    SubtitleMediaType kind,
    T Function(Object? json) decode, {
    int? start,
    int? length,
  }) => _read(
    '${_plural(kind)}/blacklist',
    decode,
    query: {
      if (start != null && length != null) ...{
        'start': '$start',
        'length': '$length',
      },
    },
  );

  ServiceResult<T> systemTasks<T>(T Function(Object? json) decode) =>
      _read('system/tasks', decode, query: const {});

  ServiceResult<T> systemJobs<T>(T Function(Object? json) decode) =>
      _read('system/jobs', decode, query: const {});

  ServiceResult<T> systemReleases<T>(T Function(Object? json) decode) =>
      _read('system/releases', decode, query: const {});

  ServiceResult<T> systemLogs<T>(T Function(Object? json) decode) => _read(
    'system/logs',
    decode,
    query: const {},
    maxBytes: logLimit,
    apart: true,
  );

  ServiceResult<T> titleHistory<T>(
    SubtitleMediaType kind,
    int id,
    T Function(Object? json) decode, {
    required int length,
  }) => _read(
    '${_plural(kind)}/history',
    decode,
    query: {
      'start': '0',
      'length': '$length',
      switch (kind) {
        SubtitleMediaType.movie => 'radarrid',
        SubtitleMediaType.episode => 'episodeid',
      }: '$id',
    },
  );

  ServiceResult<T> providers<T>(
    SubtitleMediaType kind,
    int id,
    T Function(Object? json) decode,
  ) => _read(
    'providers/${_plural(kind)}',
    decode,
    query: {
      switch (kind) {
        SubtitleMediaType.movie => 'radarrid',
        SubtitleMediaType.episode => 'episodeid',
      }: '$id',
    },
    timeout: _searchTimeout,
  );

  ServiceResult<T> systemHealth<T>(T Function(Object? json) decode) =>
      _read('system/health', decode, query: const {});

  ServiceResult<T> systemStatus<T>(T Function(Object? json) decode) =>
      _read('system/status', decode, query: const {});

  ServiceResult<T> historyStats<T>(
    String timeFrame,
    T Function(Object? json) decode,
  ) => _read('history/stats', decode, query: {'timeFrame': timeFrame});

  ServiceResult<T> providerStatuses<T>(T Function(Object? json) decode) =>
      _read('providers', decode, query: const {});

  ServiceResult<T> languageProfiles<T>(T Function(Object? json) decode) =>
      _read('system/languages/profiles', decode, query: const {});

  ServiceResult<void> search(
    SubtitleMediaType kind,
    Map<String, String> ids,
    SubtitleLanguage language,
  ) => _write(
    HttpMethod.patch,
    '${_plural(kind)}/subtitles',
    query: ids,
    form: _language(language),
    timeout: _inlineWriteTimeout,
  );

  ServiceResult<void> download(
    SubtitleMediaType kind,
    Map<String, String> ids,
    SubtitleCandidate candidate,
  ) => _write(
    HttpMethod.post,
    'providers/${_plural(kind)}',
    query: ids,
    form: {
      'hi': _flag(candidate.language.hi),
      'forced': _flag(candidate.language.forced),
      'original_format': candidate.originalFormat,
      'provider': candidate.provider,
      'subtitle': candidate.token,
    },
    timeout: _inlineWriteTimeout,
  );

  ServiceResult<void> delete(Map<String, String> ids, SubtitleFile file) =>
      _write(
        HttpMethod.delete,
        '${_plural(file.mediaType)}/subtitles',
        query: ids,
        form: {..._language(file.language), 'path': file.path},
      );

  ServiceResult<void> sync(SubtitleFile file) => _write(
    HttpMethod.patch,
    'subtitles',
    query: {'action': 'sync'},
    form: {
      'type': switch (file.mediaType) {
        SubtitleMediaType.movie => 'movie',
        SubtitleMediaType.episode => 'episode',
      },
      'id': '${file.mediaId}',
      ..._language(file.language),
      'path': file.path,
    },
    timeout: _inlineWriteTimeout,
  );

  ServiceResult<void> upload(
    SubtitleMediaType kind,
    Map<String, String> ids,
    SubtitleUpload upload,
  ) => _writeBody(
    HttpMethod.post,
    '${_plural(kind)}/subtitles',
    query: ids,
    body: MultipartBody(
      fields: {
        'language': upload.language.code,
        'forced': _lowerFlag(upload.language.forced),
        'hi': _lowerFlag(upload.language.hi),
      },
      file: MultipartFile(
        field: 'file',
        filename: upload.filename,
        bytes: upload.bytes,
      ),
    ),
    timeout: _inlineWriteTimeout,
  );

  ServiceResult<T> languages<T>(T Function(Object? json) decode) =>
      _read('system/languages', decode, query: const {});

  ServiceResult<void> blacklistAdd(
    SubtitleMediaType kind,
    Map<String, String> ids, {
    required String provider,
    required String subsId,
    required String language,
    required String path,
  }) => _write(
    HttpMethod.post,
    '${_plural(kind)}/blacklist',
    query: ids,
    form: {
      'provider': provider,
      'subs_id': subsId,
      'language': language,
      'subtitles_path': path,
    },
  );

  ServiceResult<void> blacklistRemove(
    SubtitleMediaType kind, {
    required String provider,
    required String subsId,
  }) => _write(
    HttpMethod.delete,
    '${_plural(kind)}/blacklist',
    query: const {},
    form: {'provider': provider, 'subs_id': subsId},
  );

  Map<String, String> _language(SubtitleLanguage language) => {
    'language': language.code,
    'forced': _flag(language.forced),
    'hi': _flag(language.hi),
  };

  ServiceResult<T> _read<T>(
    String path,
    T Function(Object? json) decode, {
    required Map<String, String> query,
    Duration? timeout,
    int? maxBytes,
    bool apart = false,
  }) async {
    final answer = await _http.send(
      ServiceRequest(
        HttpMethod.get,
        'api/$path',
        query: _single(query),
        timeout: timeout,
        maxBytes: maxBytes ?? ResponseLimit.api,
      ),
    );
    switch (answer) {
      case Err(:final error):
        return Err(error.failure);
      case Ok(:final value):
        final text = value.text;
        if (isWebPage(text)) return const Err(ProxyInterception());
        try {
          final json = apart && text.length > _offIsolateAbove
              ? await Isolate.run(() => _parsed(text))
              : jsonDecode(text);
          if (json is _Unreadable) return const Err(MalformedResponse());
          return Ok(decode(json));
        } on FormatException {
          return const Err(MalformedResponse());
        }
    }
  }

  ServiceResult<void> _write(
    HttpMethod method,
    String path, {
    required Map<String, String> query,
    required Map<String, String> form,
    Duration? timeout,
  }) => _writeBody(
    method,
    path,
    query: query,
    body: FormBody(form),
    timeout: timeout,
  );

  ServiceResult<void> _writeBody(
    HttpMethod method,
    String path, {
    required Map<String, String> query,
    required RequestBody body,
    Duration? timeout,
  }) async {
    final answer = await _http.send(
      ServiceRequest(
        method,
        'api/$path',
        query: _single(query),
        body: body,
        timeout: timeout,
      ),
    );
    switch (answer) {
      case Err(:final error):
        return Err(error.failure);
      case Ok(:final value):
        return switch (value.text.trim()) {
          '' || 'null' || '""' => const Ok(null),
          final text when isWebPage(text) => const Err(ProxyInterception()),
          _ => const Err(MalformedResponse()),
        };
    }
  }
}
