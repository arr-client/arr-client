library;

import 'package:arr_client/app/localization.dart';
import 'package:arr_client/app/navigation/router.dart';
import 'package:arr_client/app/providers.dart';
import 'package:arr_client/src/l10n/generated/app_localizations.dart';
import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/fake_library.dart';
import '../../app/support.dart';

class FakeRadarrLookup implements LookupProvider, ImportLists {
  var lists = <ImportList>[];
  ServiceFailure? listFailure;
  var listReads = 0;

  @override
  ServiceResult<List<ImportList>> importLists() async {
    listReads++;
    final failure = listFailure;
    return failure == null ? Ok(lists) : Err(failure);
  }

  @override
  Set<MediaKind> get itemKinds => const {MediaKind.movie};

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeRadarrLookupWithoutLists implements LookupProvider {
  @override
  Set<MediaKind> get itemKinds => const {MediaKind.movie};

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Calendar implements CalendarProvider {
  @override
  ServiceResult<List<CalendarEvent>> events(
    DateTime from,
    DateTime to, {
    bool unmonitored = false,
  }) async => const Ok([]);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _MovieModule extends FakeModule {
  _MovieModule(this.lookup, this.fakeLibrary)
    : super(
        'radarr',
        offers: {
          CapabilityKind.library,
          CapabilityKind.lookup,
          CapabilityKind.calendar,
        },
        category: ModuleCategory.movies,
        itemKind: MediaKind.movie,
      );

  final LookupProvider lookup;
  final FakeLibrary fakeLibrary;

  @override
  T? capability<T extends Capability>(InstanceContext context) {
    final Capability? found = switch (T) {
      const (LookupProvider) => lookup,
      const (LibraryProvider) => fakeLibrary,
      const (CalendarProvider) => _Calendar(),
      _ => null,
    };
    return found as T?;
  }
}

class MovieListsHarness {
  MovieListsHarness._(this.app, this.instanceId, this.lookup, this.router);

  final TestApp app;
  final String instanceId;
  final LookupProvider lookup;
  final GoRouter router;

  FakeRadarrLookup get lists => lookup as FakeRadarrLookup;

  static Future<MovieListsHarness> start(
    WidgetTester tester, {
    LookupProvider? lookup,
    Size size = const Size(400, 1800),
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final provider = lookup ?? FakeRadarrLookup();
    final module = _MovieModule(provider, FakeLibrary());
    final app = await TestApp.start(tester, modules: [module]);
    final id = await app.add(module, 'Films');
    final router = createRouter(app.services.modules);
    addTearDown(router.dispose);
    return MovieListsHarness._(app, id, provider, router);
  }

  Future<void> pump(
    WidgetTester tester, {
    required String at,
    double textScale = 1,
    bool trueBlack = false,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appServicesProvider.overrideWithValue(app.services)],
        retry: (_, _) => null,
        child: MaterialApp.router(
          theme: ArrTheme.light(),
          darkTheme: ArrTheme.dark(trueBlack: trueBlack),
          themeMode: trueBlack ? ThemeMode.dark : ThemeMode.system,
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          routerConfig: router,
        ),
      ),
    );
    await settle(tester);
    router.go(at);
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 200));
  }

  Future<void> stop(WidgetTester tester) => app.stop(tester);
}
