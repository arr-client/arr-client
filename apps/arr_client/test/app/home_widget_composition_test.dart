library;

import 'dart:io';

import 'package:arr_client/app/composition.dart';
import 'package:arr_client/app/platform/home_widget.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

Future<AppServices> _start(
  WidgetTester tester, {
  required bool background,
}) async {
  final directory = Directory.systemTemp.createTempSync('home-widget-');
  addTearDown(() => directory.deleteSync(recursive: true));
  final services = await tester.runAsync(
    () => startOnDevice(
      dataDirectory: () async => directory,
      cacheDirectory: () async => directory,
      secrets: MemorySecrets(),
      localNetwork: FakePermission(),
      openLocalNetworkSettings: () async => false,
      inBackground: background,
    ),
  );
  return services!;
}

void main() {
  testWidgets('the background check has no widget to talk to', (tester) async {
    final services = await _start(tester, background: true);

    expect(services.homeWidget, isA<NoHomeWidget>());
    await tester.runAsync(services.close);
  });

  testWidgets('the running app talks to the real widget', (tester) async {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final name in [
      'dev.fluttercommunity.plus/connectivity',
      'dev.fluttercommunity.plus/connectivity_status',
    ]) {
      messenger.setMockMethodCallHandler(
        MethodChannel(name),
        (call) async => call.method == 'check' ? ['wifi'] : null,
      );
      addTearDown(
        () => messenger.setMockMethodCallHandler(MethodChannel(name), null),
      );
    }
    final services = await _start(tester, background: false);

    expect(services.homeWidget, isA<SystemHomeWidget>());
    await tester.runAsync(services.close);
  });
}
