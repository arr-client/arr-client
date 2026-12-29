library;

import 'dart:async';

import 'package:arr_client/app/localization.dart';
import 'package:arr_client/app/navigation/locations.dart';
import 'package:arr_client/app/navigation/router.dart';
import 'package:arr_client/app/navigation/shortcut_navigation.dart';
import 'package:arr_client/app/platform/launcher_shortcuts.dart';
import 'package:arr_client/app/providers.dart';
import 'package:arr_client/features/calendar/today.dart';
import 'package:arr_client/features/home/tonight_sheet.dart';
import 'package:arr_client/src/l10n/generated/app_localizations.dart';
import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/support.dart' show settle;
import 'services_strip_test.dart' show noon;
import 'support.dart';

const _offers = {
  CapabilityKind.calendar,
  CapabilityKind.health,
  CapabilityKind.queue,
  CapabilityKind.library,
};

Movie _movie(String instance, int id) => Movie(
  ref: ItemRef(instanceId: instance, kind: MediaKind.movie, remoteId: id),
  title: 'Film $id',
  sortTitle: 'Film $id',
  monitored: true,
  state: ItemState.downloaded,
);

class _Open {
  _Open(this.home, this.router);

  final HomeHarness home;
  final GoRouter router;

  void shortcut() => openShortcut(router, LauncherShortcut.tonight);
}

Future<_Open> _open(
  WidgetTester tester, {
  void Function(HomeHarness home)? seed,
  Completer<void>? hold,
  String? location,
  Set<CapabilityKind> offers = _offers,
}) async {
  final home = await HomeHarness.start(
    tester,
    now: noon,
    size: const Size(400, 3600),
    offers: offers,
  );
  seed?.call(home);
  home.server('Films').held = hold;
  home.server('Shows').held = hold;
  final router = createRouter(home.app.services.modules);
  addTearDown(router.dispose);
  if (location != null) router.go(location);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appServicesProvider.overrideWithValue(home.app.services),
        clockProvider.overrideWithValue(() => noon),
      ],
      retry: (_, _) => null,
      child: MaterialApp.router(
        theme: ArrTheme.light(),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: router,
      ),
    ),
  );
  await settle(tester);
  if (hold == null) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
  }
  await tester.pump(const Duration(milliseconds: 100));
  return _Open(home, router);
}

Future<void> _finish(WidgetTester tester, HomeHarness home) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 300)),
  );
  await tester.pump();
  await tester.pump(const Duration(seconds: 11));
  await home.app.stop(tester);
}

void _arrivals(HomeHarness home) => home
  ..airing('Films', 'Night Show', DateTime(2026, 11, 26, 20, 30))
  ..imported('Films', 'Fresh Film', DateTime(2026, 11, 26, 9), id: 3);

void _saved(HomeHarness home) {
  home.server('Films').library.cached = Cached([
    for (var i = 1; i <= 5; i++) _movie(home.ids['Films']!, i),
  ], fetchedAt: noon);
}

Finder _sheet() => find.byType(TonightSheet);

Future<void> _dismiss(WidgetTester tester) async {
  Navigator.of(tester.element(_sheet())).pop();
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Home without the flag shows no sheet', (tester) async {
    final open = await _open(tester, seed: _arrivals);

    expect(_sheet(), findsNothing);
    await _finish(tester, open.home);
  });

  testWidgets('the tonight location shows the sheet once, not after it is '
      'closed, rebuilt or the screen turns', (tester) async {
    final open = await _open(tester, seed: _arrivals);

    open.shortcut();
    await tester.pumpAndSettle();
    expect(_sheet(), findsOneWidget);

    await _dismiss(tester);
    expect(_sheet(), findsNothing);

    await tester.pump(const Duration(seconds: 1));
    expect(_sheet(), findsNothing);

    tester.view.physicalSize = const Size(900, 400);
    await tester.pumpAndSettle();
    expect(_sheet(), findsNothing);

    tester.view.physicalSize = const Size(400, 900);
    await tester.pumpAndSettle();
    expect(_sheet(), findsNothing);
    await _finish(tester, open.home);
  });

  testWidgets('the shortcut again shows the sheet again', (tester) async {
    final open = await _open(tester, seed: _arrivals);

    open.shortcut();
    await tester.pumpAndSettle();
    await _dismiss(tester);
    expect(_sheet(), findsNothing);

    open.shortcut();
    await tester.pumpAndSettle();

    expect(_sheet(), findsOneWidget);
    await _finish(tester, open.home);
  });

  testWidgets('a cold start waits for what the services answer', (
    tester,
  ) async {
    final hold = Completer<void>();
    final open = await _open(
      tester,
      seed: _arrivals,
      hold: hold,
      location: tonightLocation(),
    );
    expect(_sheet(), findsNothing);

    hold.complete();
    await tester.pumpAndSettle();

    expect(_sheet(), findsOneWidget);
    expect(find.text('Fresh Film'), findsWidgets);
    await _finish(tester, open.home);
  });

  testWidgets('back closes the sheet and leaves Home, with no loop', (
    tester,
  ) async {
    final open = await _open(tester, seed: _arrivals);
    open.shortcut();
    await tester.pumpAndSettle();
    expect(_sheet(), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(_sheet(), findsNothing);
    expect(find.text('Home'), findsWidgets);
    await tester.pump(const Duration(seconds: 1));
    expect(_sheet(), findsNothing);
    await _finish(tester, open.home);
  });

  testWidgets('with nothing new it offers the library titles', (tester) async {
    final open = await _open(tester, seed: _saved);

    open.shortcut();
    await tester.pumpAndSettle();

    expect(_sheet(), findsOneWidget);
    expect(
      find.descendant(of: _sheet(), matching: find.textContaining('Film ')),
      findsWidgets,
    );
    await _finish(tester, open.home);
  });

  testWidgets('with nothing to pick from it leaves Home as it is', (
    tester,
  ) async {
    final open = await _open(
      tester,
      seed: (_) {},
      offers: {CapabilityKind.calendar, CapabilityKind.queue},
    );

    open.shortcut();
    await tester.pumpAndSettle();

    expect(_sheet(), findsNothing);
    expect(find.text('Home'), findsWidgets);
    await _finish(tester, open.home);
  });
}
