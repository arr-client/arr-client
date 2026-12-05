library;

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'service_response.dart';
import 'trust.dart';

const _maximumRedirects = 5;

const _redirectStatuses = {301, 302, 303, 307, 308};

bool isRemoteAddress(Uri url) =>
    (url.isScheme('http') || url.isScheme('https')) &&
    url.host.isNotEmpty &&
    url.userInfo.isEmpty;

bool followsRemoteRedirect(Uri from, Uri to) =>
    isRemoteAddress(to) && !(from.isScheme('https') && to.isScheme('http'));

bool isLocalAddress(InternetAddress address) => _isLocal(address.rawAddress);

bool _isLocal(List<int> bytes) {
  if (bytes.length == 4) {
    final second = bytes[1];
    return switch (bytes[0]) {
      0 || 10 || 127 => true,
      100 => second >= 64 && second < 128,
      169 => second == 254,
      172 => second >= 16 && second < 32,
      192 => second == 168,
      final first => first >= 224,
    };
  }
  if (bytes.take(10).every((byte) => byte == 0) &&
      bytes[10] == 0xff &&
      bytes[11] == 0xff) {
    return _isLocal(bytes.sublist(12));
  }
  if (bytes.take(15).every((byte) => byte == 0) && bytes[15] <= 1) return true;
  return bytes[0] & 0xfe == 0xfc ||
      (bytes[0] == 0xfe && bytes[1] >= 0x80) ||
      bytes[0] == 0xff;
}

final class RemoteClient {
  RemoteClient({
    this._timeout = const Duration(seconds: 30),
    this._maximumBytes = 20 * 1024 * 1024,
    this._isLocal = isLocalAddress,
  });

  final Duration _timeout;
  final int _maximumBytes;
  final bool Function(InternetAddress address) _isLocal;
  late final HttpClient _client = newHttpClient()..connectionTimeout = _timeout;

  Future<ServiceResponse> get(
    Uri url, {
    required bool Function() allowed,
  }) async {
    final elapsed = Stopwatch()..start();
    var address = url;
    var wasPublic = false;
    for (var redirects = 0; ; redirects++) {
      if (!isRemoteAddress(address)) {
        throw const HttpException('Not a public address');
      }
      _check(allowed);
      final request = await _client.getUrl(address.removeFragment());
      final peer = request.connectionInfo?.remoteAddress;
      final local = peer != null && _isLocal(peer);
      final inward = wasPublic && (peer == null || local);
      if (inward || !allowed()) {
        request.abort();
        _check(allowed);
        throw const HttpException('Redirect not followed');
      }
      wasPublic = wasPublic || !local;
      request.followRedirects = false;
      final response = await request.close().timeout(
        _timeout,
        onTimeout: () {
          request.abort();
          throw TimeoutException('No answer');
        },
      );
      final location = response.headers.value(HttpHeaders.locationHeader);
      if (!_redirectStatuses.contains(response.statusCode) ||
          location == null) {
        return _read(response, elapsed);
      }
      await response.listen(null).cancel();
      final target = address.resolve(location);
      if (redirects == _maximumRedirects ||
          !followsRemoteRedirect(address, target)) {
        throw const HttpException('Redirect not followed');
      }
      address = target;
    }
  }

  static void _check(bool Function() allowed) {
    if (!allowed()) throw const HttpException('Switched off');
  }

  Future<ServiceResponse> _read(
    HttpClientResponse response,
    Stopwatch elapsed,
  ) async {
    final bytes = BytesBuilder(copy: false);
    await for (final chunk in response.timeout(_timeout)) {
      bytes.add(chunk);
      if (bytes.length > _maximumBytes) {
        throw const HttpException('Answer too large');
      }
      if (elapsed.elapsed > _timeout * 4) {
        throw TimeoutException('Answer too slow');
      }
    }
    final headers = <String, List<String>>{};
    response.headers.forEach((name, values) => headers[name] = values);
    return ServiceResponse(
      statusCode: response.statusCode,
      bytes: bytes.takeBytes(),
      headers: headers,
    );
  }

  void close() => _client.close(force: true);
}
