library;

import 'dart:io';

import 'package:arr_client/app/app.dart';
import 'package:arr_client/app/composition.dart';
import 'package:arr_client/app/platform/local_network.dart';
import 'package:arr_client/app/platform/secret_store.dart';
import 'package:arr_client/src/l10n/generated/app_localizations.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'certificates.dart';
import 'fake_server.dart';

const deniedHost = '192.0.2.1';

final strings = lookupAppLocalizations(const Locale('en'));

void appTest(
  String description,
  Future<void> Function(AppHarness app) body, {
  Duration timeout = const Duration(minutes: 3),
  bool inAppData = false,
}) {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  WidgetController.hitTestWarningShouldBeFatal = true;
  testWidgets(description, (tester) async {
    tester.testTextInput.register();
    final Directory directory;
    if (inAppData) {
      directory = await getApplicationSupportDirectory();
      if (await File('${directory.path}/$_database').exists()) {
        fail('The app on this device has data: uninstall it first');
      }
    } else {
      directory = await Directory.systemTemp.createTemp('integration');
    }
    final app = AppHarness._(tester, directory, inAppData: inAppData);
    try {
      await app.start();
      await body(app);
    } finally {
      await app._dispose();
    }
  }, timeout: Timeout(timeout));
}

const _database = 'arr_client.sqlite';

class AppHarness {
  AppHarness._(this.tester, this._directory, {required this._inAppData});

  final WidgetTester tester;

  final Directory _directory;

  final bool _inAppData;

  final secrets = _RecordingSecrets();

  final _servers = <FakeServer>[];

  AppServices? _services;

  AppServices get services => _services!;

  Future<void> start({bool settled = true}) async {
    final services = _services = await startOnDevice(
      dataDirectory: () async => _directory,
      cacheDirectory: () async => Directory('${_directory.path}/cache'),
      secrets: secrets,
      localNetwork: _RefusingOneHost(DeviceLocalNetworkPermission()),
    );
    await tester.pumpWidget(ArrClientApp(key: UniqueKey(), services: services));
    if (settled) await settle();
  }

  Future<void> stop() async {
    await tester.pumpWidget(const SizedBox.shrink());
    final services = _services;
    _services = null;
    await services?.close();
  }

  Future<void> restart() async {
    await stop();
    await start();
  }

  Future<FakeServer> serve(
    Handler handler, {
    TestCertificate? certificate,
  }) async {
    final server = await FakeServer.start(handler, certificate: certificate);
    _servers.add(server);
    return server;
  }

  Future<void> _dispose() async {
    try {
      await stop();
    } finally {
      for (final server in _servers) {
        await server.close();
      }
      await secrets.erase();
      if (_inAppData) {
        await for (final file in _directory.list()) {
          if (file.uri.pathSegments.last.startsWith(_database)) {
            await file.delete();
          }
        }
        final cache = Directory('${_directory.path}/cache');
        if (await cache.exists()) await cache.delete(recursive: true);
      } else {
        await _directory.delete(recursive: true);
      }
    }
  }

  Future<void> settle() async {
    final end = DateTime.now().add(const Duration(seconds: 2));
    do {
      await tester.pump(const Duration(milliseconds: 100));
    } while (tester.binding.hasScheduledFrame && DateTime.now().isBefore(end));
  }

  Future<void> waitUntil(
    bool Function() condition, {
    required String reason,
    Duration timeout = const Duration(seconds: 30),
    bool thenSettle = true,
  }) async {
    final end = DateTime.now().add(timeout);
    while (!condition()) {
      if (DateTime.now().isAfter(end)) {
        fail('Waited ${timeout.inSeconds} s for $reason. On screen: $_texts');
      }
      await tester.pump(const Duration(milliseconds: 100));
    }
    if (thenSettle) await settle();
  }

  Future<void> waitFor(Finder finder) => waitUntil(
    () => finder.evaluate().isNotEmpty,
    reason: finder.describeMatch(Plurality.one),
  );

  Future<void> waitUntilGone(Finder finder) => waitUntil(
    () => finder.evaluate().isEmpty,
    reason: 'no ${finder.describeMatch(Plurality.one)}',
  );

  String get _texts => [
    for (final element in find.byType(Text).evaluate())
      ?(element.widget as Text).data,
  ].join(' | ');

  Future<void> tap(Finder finder) async {
    await waitFor(finder);
    if (!await _tapWhenSteady(finder)) {
      fail(
        '${finder.describeMatch(Plurality.one)} was gone before it was '
        'tapped. On screen: $_texts',
      );
    }
  }

  Future<bool> tapIfPresent(Finder finder) async {
    if (finder.evaluate().isEmpty) return false;
    return _tapWhenSteady(finder);
  }

  Future<bool> _tapWhenSteady(Finder finder) async {
    await _bringIntoView(finder);
    Offset? last;
    await waitUntil(
      () {
        if (finder.evaluate().isEmpty) return true;
        final at = finder.hitTestable().evaluate().isEmpty
            ? null
            : tester.getCenter(finder);
        final stays = at != null && at == last;
        last = at;
        return stays;
      },
      reason: 'to tap ${finder.describeMatch(Plurality.one)}',
      thenSettle: false,
    );
    if (finder.evaluate().isEmpty) return false;
    await tester.tap(finder);
    await settle();
    return true;
  }

  Future<void> _bringIntoView(Finder finder) async {
    if (finder.evaluate().isNotEmpty &&
        finder.hitTestable().evaluate().isEmpty) {
      await tester.ensureVisible(finder);
    }
    await settle();
  }

  Future<void> enter(String name, String text) =>
      enterInto(find.byKey(ValueKey(name)), text);

  Future<void> enterInto(Finder field, String text) async {
    await waitFor(field);
    await _bringIntoView(field);
    await tester.enterText(field, text);
    await settle();
  }

  Future<void> back() => tap(find.byType(BackButton).last);

  Finder button(String label) => find.ancestor(
    of: find.text(label),
    matching: find.byWidgetPredicate((widget) => widget is ButtonStyleButton),
  );

  Finder destination(String label) => find.descendant(
    of: find.byWidgetPredicate(
      (widget) => widget is NavigationBar || widget is NavigationRail,
    ),
    matching: find.text(label),
  );
}

class _RecordingSecrets implements SecretStore {
  static const _store = KeystoreSecretStore();

  final keys = <String>{};

  @override
  Future<String?> read(String key) => _store.read(key);

  @override
  Future<void> write(String key, String value) {
    keys.add(key);
    return _store.write(key, value);
  }

  @override
  Future<void> delete(String key) async {
    await _store.delete(key);
    keys.remove(key);
  }

  Future<List<String>> values() async => [
    for (final key in keys) ?await _store.read(key),
  ];

  Future<void> erase() async {
    for (final key in [...keys]) {
      await delete(key);
    }
  }
}

class _RefusingOneHost implements LocalNetworkPermission {
  _RefusingOneHost(this._device);

  final LocalNetworkPermission _device;

  @override
  Future<LocalNetworkPermissionState> status(String host) async =>
      host == deniedHost
      ? LocalNetworkPermissionState.denied
      : await _device.status(host);

  @override
  Future<LocalNetworkPermissionState> request(String host) async =>
      host == deniedHost
      ? LocalNetworkPermissionState.denied
      : await _device.request(host);
}
