library;

import 'package:arr_client/app/localization.dart';
import 'package:arr_client/app/providers.dart';
import 'package:arr_client/features/home/service_page.dart';
import 'package:arr_client/src/l10n/generated/app_localizations.dart';
import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/fake_library.dart';
import '../../app/navigation_test.dart' show usePhone;
import '../../app/support.dart';
import '../library/library_screen_test.dart' show openLibrary, pumpSome;
import '../library/manage_test.dart' show FakeCommands;
import 'support.dart';

class _ShowsModule extends FakeModule {
  _ShowsModule(this.shelf, this.commands, {bool movies = false})
    : super(
        movies ? 'films' : 'shows',
        offers: {CapabilityKind.library, CapabilityKind.command},
        itemKind: movies ? MediaKind.movie : MediaKind.series,
        category: movies ? ModuleCategory.movies : ModuleCategory.series,
        library: (context) => shelf,
      );

  final FakeLibrary shelf;

  final CommandProvider commands;

  @override
  T? capability<T extends Capability>(InstanceContext context) =>
      T == CommandProvider ? commands as T? : super.capability<T>(context);
}

Series _series(String instance) => Series(
  ref: ItemRef(instanceId: instance, kind: MediaKind.series, remoteId: 1),
  title: 'Alpha',
  sortTitle: 'alpha',
  monitored: true,
  state: ItemState.downloaded,
);

Future<(TestApp, CommandProvider, String)> _start(
  WidgetTester tester,
  CommandProvider commands, {
  Size size = const Size(400, 800),
}) async {
  usePhone(tester, size);
  final library = FakeLibrary(itemKind: MediaKind.series);
  final module = _ShowsModule(library, commands);
  final app = await TestApp.start(tester, modules: [module]);
  final id = await app.add(module, 'Shows');
  library.items = [_series(id)];
  return (app, commands, id);
}

void main() {
  group('the library', () {
    testWidgets('offers server commands where the service has them', (
      tester,
    ) async {
      final fake = FakeLibraryCommands();
      final (app, _, _) = await _start(tester, fake);
      await openLibrary(tester, app);
      await pumpSome(tester);

      await tester.tap(find.byTooltip('Server commands'));
      await tester.pumpAndSettle();

      expect(find.text('Update all'), findsOneWidget);
      expect(find.text('RSS sync'), findsOneWidget);
      expect(find.text('Search all missing'), findsOneWidget);
      expect(fake.started, isEmpty);
      await app.stop(tester);
    });

    testWidgets('offers server commands of a movie library', (tester) async {
      usePhone(tester, const Size(400, 800));
      final fake = FakeLibraryCommands();
      final library = FakeLibrary(itemKind: MediaKind.movie);
      final module = _ShowsModule(library, fake, movies: true);
      final app = await TestApp.start(tester, modules: [module]);
      final id = await app.add(module, 'Films');
      library.items = [
        Movie(
          ref: ItemRef(instanceId: id, kind: MediaKind.movie, remoteId: 1),
          title: 'Alpha',
          sortTitle: 'alpha',
          monitored: true,
          state: ItemState.downloaded,
        ),
      ];
      await openLibrary(tester, app);
      await pumpSome(tester);

      await tester.tap(find.byTooltip('Server commands'));
      await tester.pumpAndSettle();

      expect(find.text('Update all'), findsOneWidget);
      expect(
        find.text('Search for every missing monitored movie.'),
        findsOneWidget,
      );
      expect(fake.started, isEmpty);
      await app.stop(tester);
    });

    testWidgets('offers none where the service has only searches', (
      tester,
    ) async {
      final (app, _, _) = await _start(tester, FakeCommands());
      await openLibrary(tester, app);
      await pumpSome(tester);

      expect(find.text('Alpha'), findsWidgets);
      expect(find.byTooltip('Server commands'), findsNothing);
      await app.stop(tester);
    });

    testWidgets('stays a full size control on a narrow screen', (tester) async {
      final fake = FakeLibraryCommands();
      final (app, _, _) = await _start(
        tester,
        fake,
        size: const Size(320, 640),
      );
      await openLibrary(tester, app);
      await pumpSome(tester);

      final semantics = tester.ensureSemantics();
      expect(find.byTooltip('Server commands'), findsOneWidget);
      final button = tester.getSemantics(find.byTooltip('Server commands'));
      expect(button.rect.width, greaterThanOrEqualTo(48));
      expect(button.rect.height, greaterThanOrEqualTo(48));
      await tester.tap(find.byTooltip('Server commands'));
      await tester.pumpAndSettle();
      expect(find.text('Update all'), findsOneWidget);
      semantics.dispose();
      await app.stop(tester);
    });
  });

  group('the page of a service', () {
    Future<void> pumpPage(WidgetTester tester, TestApp app, String id) async {
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (context, state) => ServicePage(instanceId: id),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [appServicesProvider.overrideWithValue(app.services)],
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
      await tester.pumpAndSettle();
    }

    testWidgets('lists server commands and opens them', (tester) async {
      final fake = FakeLibraryCommands();
      final (app, _, id) = await _start(
        tester,
        fake,
        size: const Size(400, 1400),
      );
      await pumpPage(tester, app, id);

      final row = find.widgetWithText(ListTile, 'Server commands');
      await tester.ensureVisible(row);
      await tester.pumpAndSettle();
      await tester.tap(row);
      await tester.pumpAndSettle();

      expect(find.text('RSS sync'), findsOneWidget);
      expect(fake.started, isEmpty);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox());
      await app.stop(tester);
    });

    testWidgets('lists server commands of a movie service in movie words', (
      tester,
    ) async {
      final harness = await CommandsHarness.start(
        tester,
        size: const Size(400, 1400),
        movies: true,
      );
      await pumpPage(tester, harness.app, harness.id);

      final row = find.widgetWithText(ListTile, 'Server commands');
      expect(row, findsOneWidget);
      await tester.ensureVisible(row);
      await tester.pumpAndSettle();
      await tester.tap(row);
      await tester.pumpAndSettle();

      expect(find.text('Update all'), findsOneWidget);
      expect(find.text('Search all missing'), findsOneWidget);
      expect(
        find.text('Search for every missing monitored movie.'),
        findsOneWidget,
      );
      expect(harness.commands.started, isEmpty);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox());
      await harness.app.stop(tester);
    });

    testWidgets('has no such row where the service cannot run them', (
      tester,
    ) async {
      final (app, _, id) = await _start(
        tester,
        FakeCommands(),
        size: const Size(400, 1400),
      );
      await pumpPage(tester, app, id);

      expect(find.widgetWithText(ListTile, 'Server commands'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await app.stop(tester);
    });
  });
}
