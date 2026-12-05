import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_cache_manager/flutter_cache_manager.dart';

import 'artwork_exception.dart';

typedef ArtworkSource = Future<Uint8List> Function();

final class ArtworkFileService extends FileService {
  ArtworkFileService({required this._freshFor}) {
    concurrentFetches = 6;
  }

  final Duration _freshFor;
  final _sources = <String, ArtworkSource>{};
  final _waiting = <Completer<Uint8List>>{};
  var _stopped = false;

  void register(String key, ArtworkSource source) => _sources[key] = source;

  void stop() {
    _stopped = true;
    for (final fetch in _waiting) {
      if (!fetch.isCompleted) fetch.completeError(_cleared);
    }
  }

  static const _cleared = ArtworkException('the cache was cleared');

  @override
  Future<FileServiceResponse> get(
    String url, {
    Map<String, String>? headers,
  }) async {
    final source = _sources[url];
    if (_stopped) throw _cleared;
    if (source == null) throw const ArtworkException('unknown artwork');
    final fetch = Completer<Uint8List>();
    _waiting.add(fetch);
    unawaited(
      source().then(
        (bytes) {
          if (!fetch.isCompleted) fetch.complete(bytes);
        },
        onError: (Object error, StackTrace stack) {
          if (!fetch.isCompleted) fetch.completeError(error, stack);
        },
      ),
    );
    try {
      return _Response(await fetch.future, DateTime.now().add(_freshFor));
    } finally {
      _waiting.remove(fetch);
    }
  }
}

final class _Response implements FileServiceResponse {
  _Response(this._bytes, this.validTill);

  final Uint8List _bytes;

  @override
  final DateTime validTill;

  @override
  Stream<List<int>> get content => Stream.value(_bytes);

  @override
  int get contentLength => _bytes.length;

  @override
  int get statusCode => 200;

  @override
  String? get eTag => null;

  @override
  String get fileExtension => '.img';
}
