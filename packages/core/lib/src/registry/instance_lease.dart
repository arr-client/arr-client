library;

import 'dart:async';

import '../cache/cache_entry.dart';
import '../cache/cache_scope.dart';
import '../cache/cache_snapshot.dart';
import '../cache/cached.dart';
import '../models/item_ref.dart';
import '../models/media_kind.dart';
import '../models/server_option.dart';
import '../module/result.dart';
import '../module/service_failure.dart';
import '../module/service_result.dart';
import '../module/session_authenticator.dart';
import '../network/http_error.dart';
import '../network/http_method.dart';
import '../network/service_http_client.dart';
import '../network/service_request.dart';
import '../network/service_response.dart';
import '../session/instance_session.dart';

final class SessionLink {
  SessionLink(
    this.session, {
    required this.version,
    required this.signsIn,
    required this.onClosed,
  });

  final InstanceSession session;

  final String version;

  final bool signsIn;

  final void Function(SessionLink link) onClosed;

  var _holds = 0;
  var _released = false;

  void take() => _released = false;

  void release() {
    _released = true;
    _closeIfIdle();
  }

  Future<T> hold<T>(Future<T> Function() use) async {
    _holds++;
    try {
      return await use();
    } finally {
      _holds--;
      _closeIfIdle();
    }
  }

  void _closeIfIdle() {
    if (!_released || _holds > 0) return;
    session.close();
    onClosed(this);
  }
}

final class InstanceLease implements ServiceHttpClient, SessionAuthenticator {
  InstanceLease(this.link);

  final SessionLink link;

  final _reads = <Completer<Result<ServiceResponse, HttpError>>>{};
  var _retired = false;
  var _outdated = false;

  static const _cancelled = Err<ServiceResponse, HttpError>(
    HttpError(Unreachable()),
  );

  bool get isCurrent => !_retired;

  bool get isOutdated => _outdated;

  void retire({required bool outdated}) {
    if (_retired) return;
    _retired = true;
    _outdated = outdated;
    for (final read in _reads) {
      read.complete(_cancelled);
    }
    _reads.clear();
    link.release();
  }

  @override
  Future<Result<ServiceResponse, HttpError>> send(ServiceRequest request) {
    if (_retired) return Future.value(_cancelled);
    if (request.method != HttpMethod.get) {
      return link.hold(() => link.session.send(request));
    }
    final read = Completer<Result<ServiceResponse, HttpError>>();
    _reads.add(read);
    Future<Result<ServiceResponse, HttpError>> ask() =>
        link.session.send(request, abandoned: () => _retired);
    final sent = link.signsIn ? link.hold(ask) : ask();
    unawaited(
      sent.then(
        (result) {
          if (_reads.remove(read)) read.complete(result);
        },
        onError: (Object error, StackTrace stackTrace) {
          if (_reads.remove(read)) read.completeError(error, stackTrace);
        },
      ),
    );
    return read.future;
  }

  @override
  ServiceResult<void> login() => _retired
      ? Future.value(const Err(Unreachable()))
      : link.hold(link.session.login);
}

final class LeasedCache implements CacheScope {
  LeasedCache(this._cache, this._lease);

  final CacheScope _cache;
  final InstanceLease _lease;

  @override
  Future<CacheSnapshot?> read(MediaKind kind, {int? parentRemoteId}) =>
      _cache.read(kind, parentRemoteId: parentRemoteId);

  @override
  Future<CacheEntry?> entry(MediaKind kind, int remoteId) =>
      _cache.entry(kind, remoteId);

  @override
  Future<void> replace(
    MediaKind kind,
    List<CacheEntry> entries, {
    int? parentRemoteId,
  }) => _write(
    () => _cache.replace(kind, entries, parentRemoteId: parentRemoteId),
  );

  @override
  Future<void> put(CacheEntry entry) => _write(() => _cache.put(entry));

  @override
  Future<void> remove(MediaKind kind, int remoteId) =>
      _write(() => _cache.remove(kind, remoteId));

  @override
  Stream<ItemRef> get removals => _cache.removals;

  @override
  Stream<ItemRef> get changes => _cache.changes;

  @override
  Future<Cached<List<ServerOption>>?> readOptions() => _cache.readOptions();

  @override
  Future<void> replaceOptions(List<ServerOption> options) =>
      _write(() => _cache.replaceOptions(options));

  @override
  Future<Cached<String>?> readDocument(String name) =>
      _cache.readDocument(name);

  @override
  Future<void> writeDocument(String name, String body) =>
      _write(() => _cache.writeDocument(name, body));

  Future<void> _write(Future<void> Function() write) async {
    if (_lease.isOutdated) return;
    try {
      await write();
    } on Object {
      if (_lease.isCurrent) rethrow;
    }
  }
}
