/// The HTTP client of public hosts, which gets nothing of any instance
/// (constitution III).
library;

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'service_response.dart';
import 'trust.dart';

const _maximumRedirects = 5;

const _redirectStatuses = {301, 302, 303, 307, 308};

/// Whether [url] may be asked for without credentials: http or https, with a
/// host and without user information, which would be sent as a login.
bool isRemoteAddress(Uri url) =>
    (url.isScheme('http') || url.isScheme('https')) &&
    url.host.isNotEmpty &&
    url.userInfo.isEmpty;

/// Whether a redirect from [from] to [to] may be followed, as far as the
/// addresses alone say: to any host and port, but not from https down to http,
/// which would show what is loaded to the network. [RemoteClient] also refuses
/// to be led from a public host to a local one.
bool followsRemoteRedirect(Uri from, Uri to) =>
    isRemoteAddress(to) && !(from.isScheme('https') && to.isScheme('http'));

/// Whether [address] is this device or may be on a network near it: loopback,
/// private, link-local, carrier-grade NAT, multicast or reserved.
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
  // An IPv4 address written as IPv6.
  if (bytes.take(10).every((byte) => byte == 0) &&
      bytes[10] == 0xff &&
      bytes[11] == 0xff) {
    return _isLocal(bytes.sublist(12));
  }
  // The unspecified and the loopback address.
  if (bytes.take(15).every((byte) => byte == 0) && bytes[15] <= 1) return true;
  return bytes[0] & 0xfe == 0xfc || // unique local
      (bytes[0] == 0xfe && bytes[1] >= 0x80) || // link- and site-local
      bytes[0] == 0xff; // multicast
}

/// Reads from public hosts, such as those of artwork.
///
/// It is given an address and nothing else, so it can send no credential,
/// cookie or custom header, to the first host or to one it is redirected to. It
/// keeps no cookies. Certificates are checked against the system's roots, and no
/// proxy is used.
///
/// A service may name any address, and up to five redirects of it are followed,
/// to other hosts too. Not followed are those that [followsRemoteRedirect]
/// refuses, and one from a public host to a local one: only the address a
/// service gave may lead into the user's own network. A host is judged by the
/// address connected to, not by what its name resolves to, so a name with
/// several addresses, or one that changes, cannot pass for another. A refused
/// local host has been connected to, but is sent no request.
final class RemoteClient {
  /// [timeout] limits each wait for the server; a whole read may take four
  /// times that. An answer over [maximumBytes] is given up on. [isLocal] says
  /// which addresses are local, in place of [isLocalAddress].
  RemoteClient({
    this._timeout = const Duration(seconds: 30),
    this._maximumBytes = 20 * 1024 * 1024,
    this._isLocal = isLocalAddress,
  });

  final Duration _timeout;
  final int _maximumBytes;
  final bool Function(InternetAddress address) _isLocal;
  late final HttpClient _client = newHttpClient()..connectionTimeout = _timeout;

  /// The answer to a `GET` of [url], whatever its status.
  ///
  /// [allowed] is asked before every connection and again before the request
  /// is sent on it, those of each redirect included, as the user may switch
  /// public hosts off while one is under way.
  ///
  /// Throws if there is none, [url] is not [isRemoteAddress], a redirect is not
  /// followed, or [allowed] says no. The text of what is thrown may quote an
  /// address: never log or show it.
  Future<ServiceResponse> get(
    Uri url, {
    required bool Function() allowed,
  }) async {
    final elapsed = Stopwatch()..start();
    var address = url;
    // Whether a public host has been asked, after which no local one is.
    var wasPublic = false;
    for (var redirects = 0; ; redirects++) {
      if (!isRemoteAddress(address)) {
        throw const HttpException('Not a public address');
      }
      _check(allowed);
      final request = await _client.getUrl(address.removeFragment());
      // Of the connection itself. Unknown counts as public where it redirects
      // from, and as local where it leads to.
      final peer = request.connectionInfo?.remoteAddress;
      final local = peer != null && _isLocal(peer);
      final inward = wasPublic && (peer == null || local);
      // Nothing has been sent yet. Connecting takes a while, so [allowed] is
      // asked again.
      if (inward || !allowed()) {
        request.abort();
        _check(allowed);
        throw const HttpException('Redirect not followed');
      }
      wasPublic = wasPublic || !local;
      // Followed here, so that every target is checked.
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
      // The connection is not reused, so the body need not be read.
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
    // Leaving the loop early drops the connection.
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

  /// Drops every connection. Later reads fail.
  void close() => _client.close(force: true);
}
