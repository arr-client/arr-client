import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';

import '../navigation_test.dart' show usePhone;
import '../support.dart';

class _Denied implements LocalNetworkPermission {
  var requests = 0;
  var state = LocalNetworkPermissionState.denied;
  var afterRequest = LocalNetworkPermissionState.denied;

  @override
  Future<LocalNetworkPermissionState> status(String host) async => state;

  @override
  Future<LocalNetworkPermissionState> request(String host) async {
    requests++;
    return afterRequest;
  }
}

Finder _button(String label) => find.ancestor(
  of: find.text(label),
  matching: find.byWidgetPredicate((widget) => widget is ButtonStyleButton),
);

void main() {
  testWidgets('explains and asks on opening with a saved local service', (
    tester,
  ) async {
    usePhone(tester);
    final permission = _Denied();
    final app = await TestApp.start(tester, localNetwork: permission);
    await app.add(movies, 'Films');

    await app.pump(tester);

    expect(find.text('Allow local network access'), findsOneWidget);
    expect(permission.requests, 0);
    await tester.tap(_button('Continue'));
    await tester.pumpAndSettle();

    expect(permission.requests, 1);
    expect(find.text('Allow local network access'), findsNothing);
    expect(find.text('Local network access is off'), findsOneWidget);
    await app.stop(tester);
  });

  testWidgets('a denial offers the settings and opens them', (tester) async {
    usePhone(tester);
    var opened = 0;
    final app = await TestApp.start(
      tester,
      localNetwork: _Denied(),
      openLocalNetworkSettings: () async => ++opened > 0,
    );
    await app.add(movies, 'Films');

    await app.pump(tester);
    await tester.tap(_button('Continue'));
    await tester.pumpAndSettle();
    expect(opened, 0);
    await tester.tap(_button('Open settings'));
    await tester.pumpAndSettle();

    expect(opened, 1);
    expect(find.text('Local network access is off'), findsNothing);
    await app.stop(tester);
  });

  testWidgets('not now leaves the settings closed', (tester) async {
    usePhone(tester);
    var opened = 0;
    final app = await TestApp.start(
      tester,
      localNetwork: _Denied(),
      openLocalNetworkSettings: () async => ++opened > 0,
    );
    await app.add(movies, 'Films');

    await app.pump(tester);
    await tester.tap(_button('Continue'));
    await tester.pumpAndSettle();
    await tester.tap(_button('Not now'));
    await tester.pumpAndSettle();

    expect(opened, 0);
    expect(find.text('Local network access is off'), findsNothing);
    await app.stop(tester);
  });

  testWidgets('allowing shows no denial dialog', (tester) async {
    usePhone(tester);
    final permission = _Denied()
      ..afterRequest = LocalNetworkPermissionState.granted;
    final app = await TestApp.start(tester, localNetwork: permission);
    await app.add(movies, 'Films');

    await app.pump(tester);
    await tester.tap(_button('Continue'));
    await tester.pumpAndSettle();

    expect(find.text('Local network access is off'), findsNothing);
    await app.stop(tester);
  });

  testWidgets('cancelling does not ask the system', (tester) async {
    usePhone(tester);
    final permission = _Denied();
    final app = await TestApp.start(tester, localNetwork: permission);
    await app.add(movies, 'Films');

    await app.pump(tester);
    await tester.tap(_button('Cancel'));
    await tester.pumpAndSettle();

    expect(permission.requests, 0);
    expect(find.text('Allow local network access'), findsNothing);
    await app.stop(tester);
  });

  testWidgets('says nothing when the permission is not needed', (tester) async {
    usePhone(tester);
    final permission = _Denied()..state = LocalNetworkPermissionState.granted;
    final app = await TestApp.start(tester, localNetwork: permission);
    await app.add(movies, 'Films');

    await app.pump(tester);

    expect(find.text('Allow local network access'), findsNothing);
    expect(permission.requests, 0);
    await app.stop(tester);
  });

  testWidgets('says nothing with no saved service', (tester) async {
    usePhone(tester);
    final permission = _Denied();
    final app = await TestApp.start(tester, localNetwork: permission);

    await app.pump(tester);

    expect(find.text('Allow local network access'), findsNothing);
    await app.stop(tester);
  });

  testWidgets('asks when a service is added after opening', (tester) async {
    usePhone(tester);
    final permission = _Denied();
    final app = await TestApp.start(tester, localNetwork: permission);
    await app.pump(tester);
    expect(find.text('Allow local network access'), findsNothing);

    await app.add(movies, 'Films');
    await tester.pumpAndSettle();

    expect(find.text('Allow local network access'), findsOneWidget);
    await app.stop(tester);
  });

  for (final width in [320.0, 400.0]) {
    for (final trueBlack in [false, true]) {
      testWidgets('is accessible at ${width.round()} dp and 200% text'
          '${trueBlack ? ', in true black' : ''}', (tester) async {
        final semantics = tester.ensureSemantics();
        usePhone(tester, Size(width, 640));
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final app = await TestApp.start(tester, localNetwork: _Denied());
        await app.services.preferences.setTrueBlack(trueBlack);
        await app.add(movies, 'Films');

        await app.pump(tester);
        expect(find.byType(AlertDialog), findsOneWidget);

        await expectAccessibleThroughout(tester, bothThemes: !trueBlack);
        semantics.dispose();
        await app.stop(tester);
      });
    }
  }
}
