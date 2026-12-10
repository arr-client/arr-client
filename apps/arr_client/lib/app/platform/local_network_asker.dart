library;

import 'package:core/core.dart';

typedef ExplainPermission = Future<bool> Function();

typedef StillDenied = Future<void> Function();

final class LocalNetworkAsker {
  LocalNetworkAsker({required this._permission, required this._log});

  final LocalNetworkPermission _permission;
  final DiagnosticLog _log;

  var _busy = false;
  var _settled = false;

  bool get settled => _settled;

  Future<void> ensure(
    Iterable<Instance> instances,
    ExplainPermission explain, [
    StillDenied? stillDenied,
  ]) async {
    if (_busy || _settled) return;
    _busy = true;
    try {
      for (final host in {
        for (final instance in instances) instance.url.host,
      }) {
        if (await _permission.status(host) !=
            LocalNetworkPermissionState.denied) {
          continue;
        }
        _settled = true;
        if (!await explain()) return;
        final after = await _permission.request(host);
        if (after == LocalNetworkPermissionState.denied) {
          await stillDenied?.call();
        }
        return;
      }
    } catch (error) {
      _log.log(
        LogLevel.warning,
        'Local network permission unknown (${error.runtimeType})',
      );
    } finally {
      _busy = false;
    }
  }
}
