library;

import 'package:arr_client/app/localization.dart';
import 'package:arr_client/app/navigation/locations.dart';
import 'package:arr_client/app/navigation/router.dart';
import 'package:arr_client/app/providers.dart';
import 'package:arr_client/features/import_existing/import_screen.dart';
import 'package:arr_client/features/import_lists/import_lists_screen.dart';
import 'package:arr_client/src/l10n/generated/app_localizations.dart';
import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../../app/fake_library.dart';
import '../../app/support.dart';
import '../../text_fits.dart';

String _specificAlbum(BuildContext context) => 'Only the listed album';

String _none(BuildContext context) => 'Nothing';

const _lastFm = ImportList(
  id: 1,
  name: 'Weekly top artists',
  implementation: 'Last.fm User',
  kind: ImportListKind.lastFm,
  addsAutomatically: true,
  searchesForMissing: true,
  monitor: MonitorOption(id: 'specificAlbum', label: _specificAlbum),
  rootFolder: '/music',
  qualityProfile: 'Lossless',
  metadataProfile: 'Standard',
);

const _spotify = ImportList(
  id: 2,
  name: 'Saved albums with a rather long name that has to wrap',
  kind: ImportListKind.spotify,
  addsAutomatically: false,
  searchesForMissing: false,
  monitor: MonitorOption(id: 'none', label: _none),
  rootFolder: '/music',
);

class _Lookup implements LookupProvider, ImportLists, ExistingImport {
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
  ServiceResult<List<ImportRoot>> importRoots() async => const Ok([]);

  @override
  Set<MediaKind> get itemKinds => const {MediaKind.artist, MediaKind.album};

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Plain implements LookupProvider {
  @override
  Set<MediaKind> get itemKinds => const {MediaKind.artist, MediaKind.album};

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _MusicModule extends FakeModule {
  _MusicModule(this.lookup, this.fakeLibrary)
    : super(
        'lidarr',
        offers: {CapabilityKind.library, CapabilityKind.lookup},
        category: ModuleCategory.music,
        itemKind: MediaKind.artist,
      );

  final LookupProvider lookup;
  final FakeLibrary fakeLibrary;

  @override
  T? capability<T extends Capability>(InstanceContext context) {
    final Capability? found = switch (T) {
      const (LookupProvider) => lookup,
      const (LibraryProvider) => fakeLibrary,
      _ => null,
    };
    return found as T?;
  }
}

class _Harness {
  _Harness._(this.app, this.instanceId, this.lookup, this.router);

  final TestApp app;
  final String instanceId;
  final LookupProvider lookup;
  final GoRouter router;

  _Lookup get lists => lookup as _Lookup;

  static Future<_Harness> start(
    WidgetTester tester, {
    LookupProvider? lookup,
    Size size = const Size(400, 1800),
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final provider = lookup ?? _Lookup();
    final module = _MusicModule(provider, FakeLibrary());
    final app = await TestApp.start(tester, modules: [module]);
    final id = await app.add(module, 'Music');
    final router = createRouter(app.services.modules);
    addTearDown(router.dispose);
    return _Harness._(app, id, provider, router);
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

Future<_Harness> _start(
  WidgetTester tester, {
  List<ImportList> lists = const [_lastFm, _spotify],
  Size size = const Size(400, 1800),
  double textScale = 1,
  bool trueBlack = false,
  ServiceFailure? failure,
}) async {
  final home = await _Harness.start(tester, size: size);
  home.lists
    ..lists = lists
    ..listFailure = failure;
  await home.pump(
    tester,
    textScale: textScale,
    trueBlack: trueBlack,
    at: instanceImportListsLocation(home.instanceId),
  );
  return home;
}

Color? _colorOf(WidgetTester tester, String text) => tester
    .widget<Material>(
      find.ancestor(of: find.text(text), matching: find.byType(Material)).first,
    )
    .color;

void main() {
  testWidgets('says what each music list is and what it does', (tester) async {
    final semantics = tester.ensureSemantics();
    final home = await _start(tester);

    expect(find.byType(ImportListsScreen), findsOneWidget);
    expect(find.textContaining('takes artists from'), findsOneWidget);
    expect(
      find.bySemanticsLabel(
        RegExp(
          r'^Adds automatically\. Weekly top artists\. '
          r'Source: Last\.fm User\. '
          r'Monitors when it adds: Only the listed album\. '
          r'Searches for missing albums when it adds an artist\. '
          r'Quality profile: Lossless\. Metadata profile: Standard\. '
          r'Adds to /music$',
        ),
      ),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(
        RegExp(
          r'^Does not add automatically\. Saved albums with a rather long '
          r'name that has to wrap\. Source: Spotify\. '
          r'Monitors when it adds: Nothing\. '
          r'Does not search when it adds an artist\. Adds to /music$',
        ),
      ),
      findsOneWidget,
    );
    expect(find.textContaining('Series type'), findsNothing);
    expect(find.textContaining('season'), findsNothing);
    expect(find.textContaining('movie'), findsNothing);
    semantics.dispose();
    await home.stop(tester);
  });

  testWidgets('says it is read only and offers nothing that changes a list', (
    tester,
  ) async {
    final home = await _start(tester);

    expect(find.textContaining('This screen only shows them'), findsOneWidget);
    expect(find.byType(FilledButton), findsNothing);
    expect(find.byType(Switch), findsNothing);
    expect(home.lists.listReads, 1);
    await home.stop(tester);
  });

  testWidgets('colours the states from the shared status colours', (
    tester,
  ) async {
    final home = await _start(tester);
    final context = tester.element(find.byType(ImportListsScreen));
    final tones = ServiceStatusColors.of(context);

    expect(_colorOf(tester, 'Adds automatically'), tones.connected.container);
    expect(
      _colorOf(tester, 'Does not add automatically'),
      tones.neutral.container,
    );
    await home.stop(tester);
  });

  testWidgets('says so when Lidarr has no list', (tester) async {
    final home = await _start(tester, lists: const []);

    expect(find.text('Lidarr has no import lists.'), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('a failed read is said and can be tried again', (tester) async {
    final home = await _start(tester, failure: const Unreachable());

    expect(find.text('Weekly top artists'), findsNothing);
    expect(find.text('Retry'), findsOneWidget);
    home.lists.listFailure = null;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.text('Weekly top artists'), findsOneWidget);
    expect(home.lists.listReads, 2);
    await home.stop(tester);
  });

  testWidgets('the Lidarr page leads to the lists', (tester) async {
    final home = await _Harness.start(tester);
    await home.pump(tester, at: serviceLocation(home.instanceId));

    final row = find.widgetWithText(ListTile, 'Import lists');
    expect(row, findsOneWidget);
    expect(tester.getSize(row).height, greaterThanOrEqualTo(48));
    await tester.ensureVisible(row);
    await tester.tap(row);
    await tester.pumpAndSettle();

    expect(find.byType(ImportListsScreen), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('the Lidarr page leads to importing existing artists', (
    tester,
  ) async {
    final home = await _Harness.start(tester);
    await home.pump(tester, at: serviceLocation(home.instanceId));

    final row = find.widgetWithText(ListTile, 'Import existing artists');
    expect(row, findsOneWidget);
    expect(tester.getSize(row).height, greaterThanOrEqualTo(48));
    expect(find.text('Import existing series'), findsNothing);
    await tester.ensureVisible(row);
    await tester.tap(row);
    await tester.pumpAndSettle();

    expect(find.byType(ImportExistingScreen), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('a Lidarr that can do neither shows no entry', (tester) async {
    final home = await _Harness.start(tester, lookup: _Plain());
    await home.pump(tester, at: serviceLocation(home.instanceId));

    expect(find.text('Import lists'), findsNothing);
    expect(find.text('Import existing artists'), findsNothing);
    await home.stop(tester);
  });

  for (final (width, scale, trueBlack) in [
    (320.0, 1.0, false),
    (320.0, 2.0, false),
    (320.0, 2.0, true),
    (412.0, 1.0, false),
  ]) {
    testWidgets('is accessible at $width dp and ${scale * 100}% text'
        '${trueBlack ? ' in true black' : ''}', (tester) async {
      final semantics = tester.ensureSemantics();
      final home = await _start(
        tester,
        size: Size(width, 900),
        textScale: scale,
        trueBlack: trueBlack,
      );

      expect(tester.takeException(), isNull);
      await expectAccessibleThroughout(tester, bothThemes: !trueBlack);
      expectTextFits(find.textContaining('Saved albums with a rather'));
      semantics.dispose();
      await home.stop(tester);
    });
  }
}
