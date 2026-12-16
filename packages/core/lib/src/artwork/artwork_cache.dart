library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/painting.dart';

import '../models/media_image.dart';
import '../module/result.dart';
import '../module/service_failure.dart';
import '../network/http_method.dart';
import '../network/remote_client.dart';
import '../network/response_limit.dart';
import '../network/service_http_client.dart';
import '../network/service_request.dart';
import 'artwork_exception.dart';
import 'artwork_file_service.dart';
import 'artwork_image.dart';
import 'artwork_loader.dart';
import 'artwork_store.dart';

final class ArtworkCache {
  ArtworkCache({
    required this._directory,
    required this._loadRemote,
    this._maximumBytes = 100 * 1024 * 1024,
    this._freshFor = const Duration(days: 7),
  });

  final Future<Directory> Function() _directory;
  final bool Function() _loadRemote;
  final int _maximumBytes;
  final Duration _freshFor;

  final _remote = RemoteClient();
  final _stores = <String, Future<ArtworkStore>>{};

  Future<void> _clearing = Future.value();

  var _closed = false;

  ArtworkLoader loaderFor(String instanceId, ServiceHttpClient client) =>
      _Loader(this, instanceId, client);

  Future<void> clear({String? instanceId}) {
    final open = _take(instanceId);
    final cleared = _clearing.then((_) async {
      await _retire(open);
      final root = await _root();
      final target = instanceId == null
          ? root
          : Directory('${root.path}/${_digest(instanceId)}');
      if (await target.exists()) await target.delete(recursive: true);
      PaintingBinding.instance.imageCache
        ..clear()
        ..clearLiveImages();
    });
    _clearing = cleared.then((_) {}, onError: (Object _) {});
    return cleared;
  }

  Future<void> close() async {
    _closed = true;
    _remote.close();
    await _retire(_take(null));
  }

  List<Future<ArtworkStore>> _take(String? instanceId) => [
    for (final id in instanceId == null ? [..._stores.keys] : [instanceId])
      ?_stores.remove(id),
  ];

  Future<void> _retire(List<Future<ArtworkStore>> stores) async {
    for (final opening in stores) {
      final ArtworkStore store;
      try {
        store = await opening;
      } catch (_) {
        continue;
      }
      await store.retire();
    }
  }

  Future<Directory> _root() async =>
      Directory('${(await _directory()).path}/artwork');

  Future<ArtworkStore> _store(String instanceId) {
    if (_closed) {
      return Future.error(const ArtworkException('the cache is closed'));
    }
    return _stores[instanceId] ??= _open(instanceId);
  }

  Future<ArtworkStore> _open(String instanceId) async {
    try {
      await _clearing;
      return ArtworkStore(
        Directory('${(await _root()).path}/${_digest(instanceId)}'),
        maximumBytes: _maximumBytes,
        freshFor: _freshFor,
      );
    } catch (_) {
      unawaited(_stores.remove(instanceId));
      rethrow;
    }
  }
}

final class _Loader implements ArtworkLoader {
  _Loader(this._cache, this._instanceId, this._client);

  final ArtworkCache _cache;
  final String _instanceId;
  final ServiceHttpClient _client;

  @override
  ImageProvider<Object>? image(MediaImage image) {
    final path = image.instancePath;
    if (path != null) {
      if (_instanceRequest(path, image.refusalIsLocal) case final request?) {
        return _provider('instance\n$path', () => _fromInstance(request));
      }
    }
    final url = image.remoteUrl;
    if (url == null || !_cache._loadRemote() || !isRemoteAddress(url)) {
      return null;
    }
    return _provider(
      'remote\n$url',
      () => _fromRemote(url),
      allowed: _cache._loadRemote,
    );
  }

  ArtworkImage _provider(
    String name,
    ArtworkSource source, {
    bool Function()? allowed,
  }) => ArtworkImage(
    owner: _cache,
    instanceId: _instanceId,
    key: _digest(name),
    store: () async {
      if (allowed?.call() == false) throw const ArtworkException(_switchedOff);
      return _cache._store(_instanceId);
    },
    source: source,
  );

  Future<Uint8List> _fromInstance(ServiceRequest request) async =>
      switch (await _client.send(request)) {
        Ok(:final value) => _picture(value.bytes),
        Err(:final error) => throw ArtworkException(
          '${error.failure.runtimeType}',
          gone: error.failure is NotFound,
          refused: error.failure is AuthFailed || error.failure is Forbidden,
        ),
      };

  Future<Uint8List> _fromRemote(Uri url) async {
    if (!_cache._loadRemote()) {
      throw const ArtworkException(_switchedOff);
    }
    final int status;
    final Uint8List bytes;
    try {
      final response = await _cache._remote.get(
        url,
        allowed: _cache._loadRemote,
      );
      status = response.statusCode;
      bytes = response.bytes;
    } catch (error) {
      throw ArtworkException('${error.runtimeType}');
    }
    if (status != HttpStatus.ok) {
      throw ArtworkException(
        'status $status',
        gone: status == HttpStatus.notFound || status == HttpStatus.gone,
      );
    }
    return _picture(bytes);
  }
}

const _switchedOff = 'remote artwork is switched off';

Uint8List _picture(Uint8List bytes) => _isPicture(bytes)
    ? bytes
    : throw const ArtworkException('the answer is not a picture');

bool _isPicture(Uint8List bytes) {
  bool has(String magic, [int at = 0]) =>
      bytes.length >= at + magic.length &&
      String.fromCharCodes(bytes, at, at + magic.length) == magic;
  return has('\xFF\xD8\xFF') ||
      has('\x89PNG\r\n\x1A\n') ||
      has('GIF87a') ||
      has('GIF89a') ||
      has('BM') ||
      (has('RIFF') && has('WEBP', 8));
}

String _digest(String text) => sha256.convert(utf8.encode(text)).toString();

ServiceRequest? _instanceRequest(String instancePath, bool refusalIsLocal) {
  final reference = instancePath.split('#').first;
  final mark = reference.indexOf('?');
  final path = (mark < 0 ? reference : reference.substring(0, mark))
      .replaceFirst(RegExp('^/+'), '');
  if (path.isEmpty) return null;
  try {
    final segments = [
      for (final segment in path.split('/')) Uri.decodeComponent(segment),
    ];
    if (segments.any((segment) => segment.contains('/'))) return null;
    final query = <String, List<String>>{};
    for (final pair
        in mark < 0
            ? const <String>[]
            : reference.substring(mark + 1).split('&')) {
      if (pair.isEmpty) continue;
      final equals = pair.indexOf('=');
      final name = equals < 0 ? pair : pair.substring(0, equals);
      final value = equals < 0 ? '' : pair.substring(equals + 1);
      (query[Uri.decodeComponent(name)] ??= []).add(Uri.decodeComponent(value));
    }
    return ServiceRequest(
      HttpMethod.get,
      segments.join('/'),
      query: query,
      maxBytes: ResponseLimit.artwork,
      refusalIsLocal: refusalIsLocal,
    );
  } on ArgumentError {
    return null;
  } on FormatException {
    return null;
  }
}
