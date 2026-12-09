library;

import 'package:arr_client/app/localization.dart';
import 'package:arr_client/app/navigation/locations.dart';
import 'package:arr_client/app/navigation/router.dart';
import 'package:arr_client/app/providers.dart';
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

String _listed(BuildContext context) => 'The listed book';

String _none(BuildContext context) => 'Nothing';

const _goodreads = ImportList(
  id: 1,
  name: 'To read shelf',
  implementation: 'Goodreads Bookshelves',
  kind: ImportListKind.goodreads,
  addsAutomatically: true,
  searchesForMissing: true,
  monitor: MonitorOption(id: 'specificBook', label: _listed),
  rootFolder: '/books',
  qualityProfile: 'eBook',
  metadataProfile: 'Standard',
);

const _hardcover = ImportList(
  id: 2,
  name: 'Wanted books with a rather long name that has to wrap',
  kind: ImportListKind.hardcover,
  addsAutomatically: false,
  searchesForMissing: false,
  monitor: MonitorOption(id: 'none', label: _none),
  rootFolder: '/books',
);

class _Lookup implements LookupProvider, ImportLists {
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
  Set<MediaKind> get itemKinds => const {MediaKind.author, MediaKind.book};

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Plain implements LookupProvider {
  @override
  Set<MediaKind> get itemKinds => const {MediaKind.author, MediaKind.book};

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _BooksModule extends FakeModule {
  _BooksModule(this.lookup, this.fakeLibrary)
    : super(
        'readarr',
        offers: {CapabilityKind.library, CapabilityKind.lookup},
        category: ModuleCategory.books,
        itemKind: MediaKind.author,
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
    final module = _BooksModule(provider, FakeLibrary());
    final app = await TestApp.start(tester, modules: [module]);
    final id = await app.add(module, 'Books');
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
  List<ImportList> lists = const [_goodreads, _hardcover],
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

void main() {
  testWidgets('says what each book list is and what it does', (tester) async {
    final semantics = tester.ensureSemantics();
    final home = await _start(tester);

    expect(find.byType(ImportListsScreen), findsOneWidget);
    expect(find.textContaining('takes books from'), findsOneWidget);
    expect(
      find.bySemanticsLabel(
        RegExp(
          r'^Adds automatically\. To read shelf\. '
          r'Source: Goodreads Bookshelves\. '
          r'Monitors when it adds: The listed book\. '
          r'Searches for the books it adds\. '
          r'Quality profile: eBook\. Metadata profile: Standard\. '
          r'Adds to /books$',
        ),
      ),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(
        RegExp(
          r'^Does not add automatically\. Wanted books with a rather long '
          r'name that has to wrap\. Source: Hardcover\. '
          r'Monitors when it adds: Nothing\. '
          r'Does not search when it adds\. Adds to /books$',
        ),
      ),
      findsOneWidget,
    );
    expect(find.byType(FilledButton), findsNothing);
    expect(find.byType(Switch), findsNothing);
    expect(home.lists.listReads, 1);
    semantics.dispose();
    await home.stop(tester);
  });

  testWidgets('says so when Readarr has no list', (tester) async {
    final home = await _start(tester, lists: const []);

    expect(find.text('Readarr has no import lists.'), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('the Readarr page leads to the lists', (tester) async {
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

  testWidgets('a Readarr without import lists shows no entry', (tester) async {
    final home = await _Harness.start(tester, lookup: _Plain());
    await home.pump(tester, at: serviceLocation(home.instanceId));

    expect(find.text('Import lists'), findsNothing);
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
      expectTextFits(find.textContaining('Wanted books with a rather'));
      semantics.dispose();
      await home.stop(tester);
    });
  }
}
