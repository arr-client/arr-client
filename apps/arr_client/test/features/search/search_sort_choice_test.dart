library;

import 'dart:async';

import 'package:arr_client/app/providers.dart';
import 'package:arr_client/features/search/search_filter_row.dart';
import 'package:arr_client/features/search/search_kind_row.dart';
import 'package:arr_client/features/search/search_sort.dart';
import 'package:arr_client/features/search/search_standing.dart';
import 'package:arr_client/src/l10n/generated/app_localizations.dart';
import 'package:core/core.dart' show ProfileScope;
import 'package:drift/drift.dart'
    show ApplyInterceptor, QueryExecutor, QueryInterceptor;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'search_screen_test.dart' show Search;

class _Reads extends QueryInterceptor {
  Completer<void>? gate;

  @override
  Future<List<Map<String, Object?>>> runSelect(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) async {
    final rows = await executor.runSelect(statement, args);
    if (args.contains('search-sort')) await gate?.future;
    return rows;
  }
}

class _Scopes extends ScopeNotifier {
  static ProfileScope? first;

  @override
  ProfileScope? build() => first;

  void move(ProfileScope? next) => state = next;
}

Future<void> _wait(
  WidgetTester tester,
  bool Function() done, [
  String reason = 'it did not happen',
]) async {
  for (var i = 0; i < 100 && !done(); i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();
  }
  expect(done(), isTrue, reason: reason);
}

Future<(Search, _Reads, ProviderContainer)> _open(WidgetTester tester) async {
  final reads = _Reads();
  final search = await Search.start(
    tester,
    instances: const {'Films': 'movies'},
    database: NativeDatabase.memory().interceptWith(reads),
  );
  final container = ProviderContainer(
    overrides: [appServicesProvider.overrideWithValue(search.app.services)],
  );
  addTearDown(container.dispose);
  container.listen(scopeProvider, (_, _) {});
  await _wait(tester, () => container.read(scopeProvider) != null);
  return (search, reads, container);
}

Future<void> _pumpRows(
  WidgetTester tester, {
  required List<Widget> rows,
  double width = 320,
  double scale = 1,
  bool shrink = false,
}) async {
  tester.view.physicalSize = Size(width, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(
        materialTapTargetSize: shrink
            ? MaterialTapTargetSize.shrinkWrap
            : MaterialTapTargetSize.padded,
      ),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: MediaQuery(
        data: MediaQueryData(
          size: Size(width, 800),
          textScaler: TextScaler.linear(scale),
        ),
        child: Scaffold(
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: rows,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('The remembered sort', () {
    testWidgets('is read for the profile and applied', (tester) async {
      final (search, _, container) = await _open(tester);
      final profile = await search.app.activeProfile;
      await tester.runAsync(
        () => search.app.services.preferences.saveSearchSort(profile, 'newest'),
      );
      container.listen(searchSortProvider, (_, _) {});
      await _wait(
        tester,
        () => container.read(searchSortProvider) == SearchSort.newest,
      );
      await search.stop(tester);
    });

    testWidgets('is not undone by a read that ends after a choice', (
      tester,
    ) async {
      final (search, reads, container) = await _open(tester);
      final profile = await search.app.activeProfile;
      await tester.runAsync(
        () => search.app.services.preferences.saveSearchSort(
          profile,
          'highestRated',
        ),
      );
      reads.gate = Completer<void>();
      container.listen(searchSortProvider, (_, _) {});
      container.read(searchSortProvider.notifier).choose(SearchSort.newest);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      reads.gate!.complete();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );

      expect(container.read(searchSortProvider), SearchSort.newest);
      await search.stop(tester);
    });

    testWidgets('of another profile is not shown after a switch', (
      tester,
    ) async {
      final reads = _Reads();
      final search = await Search.start(
        tester,
        instances: const {'Films': 'movies'},
        database: NativeDatabase.memory().interceptWith(reads),
      );
      final services = search.app.services;
      final home = await search.app.activeProfile;
      final away = await search.app.addProfile('Away');
      ProfileScope scope(String id) => ProfileScope(
        profileId: id,
        instances: const [],
        isCurrent: () => true,
        log: services.log,
      );
      _Scopes.first = scope(home);
      final container = ProviderContainer(
        overrides: [
          appServicesProvider.overrideWithValue(services),
          scopeProvider.overrideWith(_Scopes.new),
        ],
      );
      addTearDown(container.dispose);
      await tester.runAsync(
        () => services.preferences.saveSearchSort(home, 'newest'),
      );
      reads.gate = Completer<void>();
      final seen = <SearchSort>[];
      container.listen(searchSortProvider, (_, next) => seen.add(next));
      container.read(searchSortProvider);
      (container.read(scopeProvider.notifier) as _Scopes).move(scope(away));
      container.read(searchSortProvider);
      reads.gate!.complete();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );

      expect(seen, isNot(contains(SearchSort.newest)));
      expect(container.read(searchSortProvider), SearchSort.bestMatch);
      await search.stop(tester);
    });

    testWidgets('is not applied after the notifier is gone', (tester) async {
      final reads = _Reads();
      final search = await Search.start(
        tester,
        instances: const {'Films': 'movies'},
        database: NativeDatabase.memory().interceptWith(reads),
      );
      final services = search.app.services;
      final profile = await search.app.activeProfile;
      await tester.runAsync(
        () => services.preferences.saveSearchSort(profile, 'newest'),
      );
      final container = ProviderContainer(
        overrides: [appServicesProvider.overrideWithValue(services)],
      );
      container.listen(scopeProvider, (_, _) {});
      await _wait(tester, () => container.read(scopeProvider) != null);
      reads.gate = Completer<void>();
      container.listen(searchSortProvider, (_, _) {});
      container.read(searchSortProvider);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );

      container.dispose();
      reads.gate!.complete();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );

      expect(tester.takeException(), isNull);
      expect([
        for (final entry in services.log.entries)
          if (entry.message.contains('search sort')) entry.message,
      ], isEmpty);
      await search.stop(tester);
    });

    testWidgets('is kept apart for two profiles', (tester) async {
      final (search, _, container) = await _open(tester);
      final home = await search.app.activeProfile;
      final away = await search.app.addProfile('Away');
      await search.app.add(
        search.modules['movies']!,
        'Away Films',
        profileId: away,
      );
      container.listen(searchSortProvider, (_, _) {});
      container.read(searchSortProvider.notifier).choose(SearchSort.newest);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );

      await search.app.services.registry.switchTo(away);
      await _wait(
        tester,
        () => container.read(scopeProvider)?.profileId == away,
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      expect(container.read(searchSortProvider), SearchSort.bestMatch);
      container
          .read(searchSortProvider.notifier)
          .choose(SearchSort.highestRated);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );

      await search.app.services.registry.switchTo(home);
      await _wait(
        tester,
        () => container.read(scopeProvider)?.profileId == home,
      );
      await _wait(
        tester,
        () => container.read(searchSortProvider) == SearchSort.newest,
      );
      final preferences = search.app.services.preferences;
      expect(
        await tester.runAsync(() => preferences.searchSort(away)),
        'highestRated',
      );
      expect(
        await tester.runAsync(() => preferences.searchSort(home)),
        'newest',
      );
      await search.stop(tester);
    });
  });

  group('The chip rows', () {
    List<SearchKindChoice> choices(String long) => [
      for (final name in [long, 'Two'])
        (id: name, label: name, selected: false, onSelected: () {}),
    ];

    testWidgets('cap a long chip at a quarter more than the page', (
      tester,
    ) async {
      final long = List.filled(60, 'Longword').join(' ');
      await _pumpRows(tester, rows: [SearchKindRow(choices: choices(long))]);

      final width = tester.getSize(find.widgetWithText(ChoiceChip, long)).width;
      expect(width, closeTo((320 - 2 * 16) * 1.25, 1));
    });

    testWidgets('cap the library filter chips the same way at text 3.0', (
      tester,
    ) async {
      await _pumpRows(
        tester,
        scale: 3,
        rows: [
          SearchFilterRow(
            hits: const [],
            selected: SearchFilter.all,
            onSelected: (_) {},
            margin: 16,
            onSort: (_) {},
          ),
        ],
      );

      final chip = find.widgetWithText(ChoiceChip, 'Not in your library (0)');
      expect(tester.getSize(chip).width, closeTo((320 - 2 * 16) * 1.25, 1));
    });

    testWidgets('keep the sort button 48 dp tall without the tap padding', (
      tester,
    ) async {
      await _pumpRows(
        tester,
        shrink: true,
        rows: [
          SearchFilterRow(
            hits: const [],
            selected: SearchFilter.all,
            onSelected: (_) {},
            margin: 16,
            onSort: (_) {},
          ),
        ],
      );

      final button = find.widgetWithText(OutlinedButton, 'Sort: Best match');
      expect(tester.getSize(button).height, 48);
    });
  });
}
