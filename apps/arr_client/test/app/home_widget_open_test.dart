library;

import 'dart:async';
import 'dart:io';

import 'package:arr_client/app/platform/home_widget.dart';
import 'package:core/core.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'navigation_test.dart' show usePhone;
import 'support.dart';

class _Widget implements HomeWidget {
  _Widget();

  String? first;

  @override
  bool get offered => true;

  final _opened = StreamController<String>.broadcast();

  var closed = false;

  var cleared = 0;

  bool get hasListener => _opened.hasListener;

  void open(String route) => _opened.add(route);

  @override
  Future<void> show(WidgetPick pick) async {}

  @override
  Future<void> clear() async => cleared++;

  @override
  Future<String?> initialRoute() async => first;

  @override
  Stream<String> get opened => _opened.stream;

  @override
  void close() => closed = true;
}

Future<TestApp> _start(WidgetTester tester, _Widget widget) async {
  usePhone(tester);
  final app = await TestApp.start(
    tester,
    modules: [movies],
    homeWidget: widget,
  );
  await app.add(movies, 'Films');
  return app;
}

String _where(TestApp app) {
  final configuration =
      app.services.navigator.router!.routerDelegate.currentConfiguration;
  return configuration.lastOrNull?.matchedLocation ?? configuration.uri.path;
}

Future<String> _route(TestApp app) async =>
    '/instances/${(await app.services.profiles.instances(await app.activeProfile)).single.id}/item?title=Film';

void main() {
  testWidgets('a tap on the widget at a cold start opens that title', (
    tester,
  ) async {
    final widget = _Widget();
    final app = await _start(tester, widget);
    widget.first = await _route(app);

    await app.pump(tester);

    expect(_where(app), Uri.parse(widget.first!).path);
    await app.stop(tester);
  });

  testWidgets('a tap on the widget while the app runs opens that title', (
    tester,
  ) async {
    final widget = _Widget();
    final app = await _start(tester, widget);
    await app.pump(tester);
    final route = await _route(app);

    widget.open(route);
    await tester.pumpAndSettle();

    expect(_where(app), Uri.parse(route).path);
    await app.stop(tester);
  });

  testWidgets('a route from outside the app is not followed', (tester) async {
    final widget = _Widget();
    final app = await _start(tester, widget);
    await app.pump(tester);
    final before = _where(app);

    widget
      ..open('https://evil.example/instances/a')
      ..open('/settings')
      ..open('/instances/../settings');
    await tester.pumpAndSettle();

    expect(_where(app), before);
    await app.stop(tester);
  });

  testWidgets('the app stops listening when it goes', (tester) async {
    final widget = _Widget();
    final app = await _start(tester, widget);
    await app.pump(tester);

    await app.stop(tester);

    expect(widget.closed, isTrue);
    expect(widget.hasListener, isFalse);
  });

  testWidgets('turning app lock on blanks the widget', (tester) async {
    final widget = _Widget();
    final app = await _start(tester, widget);
    final before = widget.cleared;

    await app.services.preferences.setAppLock(const AppLock(enabled: true));
    await settle(tester);

    expect(widget.cleared, greaterThan(before));
    await app.stop(tester);
  });

  testWidgets('starting with app lock on blanks the widget', (tester) async {
    usePhone(tester);
    final directory = Directory('build/test-home-widget')
      ..createSync(recursive: true);
    final file = File('${directory.path}/${identityHashCode(tester)}.sqlite');
    if (file.existsSync()) file.deleteSync();
    addTearDown(() {
      if (file.existsSync()) file.deleteSync();
    });
    final before = await TestApp.start(
      tester,
      modules: [movies],
      database: NativeDatabase(file),
    );
    await before.add(movies, 'Films');
    await before.services.preferences.setAppLock(const AppLock(enabled: true));
    await before.stop(tester);
    final widget = _Widget();

    final app = await TestApp.start(
      tester,
      modules: [movies],
      database: NativeDatabase(file),
      homeWidget: widget,
    );

    expect(widget.cleared, greaterThan(0));
    await app.stop(tester);
  });

  testWidgets('a change that is not app lock leaves the widget alone', (
    tester,
  ) async {
    final widget = _Widget();
    final app = await _start(tester, widget);
    final before = widget.cleared;

    await app.services.preferences.setThemeMode(AppThemeMode.dark);
    await settle(tester);

    expect(widget.cleared, before);
    await app.stop(tester);
  });
}
