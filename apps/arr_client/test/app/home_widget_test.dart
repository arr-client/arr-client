library;

import 'package:arr_client/app/platform/home_widget.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('route', () {
    test('an item location inside the app is kept', () {
      expect(
        widgetRouteOf('/instances/abc/item?title=Film'),
        '/instances/abc/item?title=Film',
      );
    });

    test('anything else is dropped', () {
      for (final route in <Object?>[
        null,
        3,
        '',
        '/home',
        'instances/abc',
        'https://evil.example/instances/a',
        '//evil.example/instances/a',
        '/instances/../settings',
        '/instances/a/./b',
        '/instances/%2e%2e/settings',
        '/instances/a/%zz',
        '/instances/${'a' * 600}',
      ]) {
        expect(widgetRouteOf(route), isNull, reason: '$route');
      }
    });
  });

  group('channel', () {
    final calls = <MethodCall>[];
    late SystemHomeWidget widget;

    setUp(() {
      calls.clear();
      widget = SystemHomeWidget();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemHomeWidget.channel, (call) async {
            calls.add(call);
            return call.method == 'initial' ? '/instances/a/item' : null;
          });
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemHomeWidget.channel, null);
      widget.close();
    });

    test('show sends the payload and clear sends nothing with it', () async {
      await widget.show(
        WidgetPick(
          title: 'Film',
          state: 'Downloaded',
          ready: true,
          route: '/instances/a/item',
          poster: Uint8List.fromList([1]),
        ),
      );
      await widget.clear();

      expect(calls.map((call) => call.method), ['update', 'clear']);
      expect((calls.first.arguments as Map).keys.toSet(), homeWidgetKeys);
      expect(calls.last.arguments, isNull);
    });

    test('the first route comes from the platform, once checked', () async {
      expect(await widget.initialRoute(), '/instances/a/item');
    });

    test('a route that is not safe never reaches the app', () async {
      final opened = <String>[];
      final listening = widget.opened.listen(opened.add);
      for (final route in ['/instances/a/item', 'https://x.example/', null]) {
        await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .handlePlatformMessage(
              SystemHomeWidget.channel.name,
              SystemHomeWidget.channel.codec.encodeMethodCall(
                MethodCall('opened', route),
              ),
              (_) {},
            );
      }
      await Future<void>.delayed(Duration.zero);

      expect(opened, ['/instances/a/item']);
      await listening.cancel();
    });

    test('a platform that is missing is not an error', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemHomeWidget.channel, null);

      await widget.clear();
      expect(await widget.initialRoute(), isNull);
    });
  });
}
