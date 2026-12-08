import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:core/core.dart';
import 'package:flutter/foundation.dart';

final class DeviceNetworkConnectivity implements NetworkConnectivity {
  DeviceNetworkConnectivity([Connectivity? plugin])
    : _plugin = plugin ?? Connectivity();

  final Connectivity _plugin;

  @override
  Future<NetworkStatus> current() async =>
      _status(await _plugin.checkConnectivity());

  @override
  Stream<NetworkStatus> get changes => Stream.multi((listener) {
    Set<NetworkTransport>? last;
    unawaited(
      current().then<void>(
        (status) => last ??= status.transports,
        onError: (Object _) {},
      ),
    );
    final events = _plugin.onConnectivityChanged.map(_status).listen((status) {
      if (setEquals(last, status.transports)) return;
      last = status.transports;
      listener.addSync(status);
    }, onError: listener.addErrorSync);
    listener.onCancel = events.cancel;
  }, isBroadcast: true);

  static NetworkStatus _status(List<ConnectivityResult> results) =>
      NetworkStatus(Set.unmodifiable(results.map(_transport).nonNulls));

  static NetworkTransport? _transport(ConnectivityResult result) =>
      switch (result) {
        ConnectivityResult.wifi => NetworkTransport.wifi,
        ConnectivityResult.ethernet => NetworkTransport.ethernet,
        ConnectivityResult.mobile => NetworkTransport.cellular,
        ConnectivityResult.vpn => NetworkTransport.vpn,
        ConnectivityResult.bluetooth ||
        ConnectivityResult.satellite ||
        ConnectivityResult.other => NetworkTransport.other,
        ConnectivityResult.none => null,
      };
}
