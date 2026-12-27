import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prowlarr/prowlarr_module.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/testing/empty_state_checks.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';

const _none = 'Nothing found. Try another word or kind.';
const _why =
    'Why? An indexer that fails a search is left out without a warning.';
const _noneStale = 'Nothing was found when this search was last read.';
const _again = 'Search again';
const _without = 'Search without filters';

const _historyNone = 'Nothing here yet.';
const _historyNote =
    'Searches and grabs made through Prowlarr are listed here.';
const _historyStale = 'No history was listed when it was last read.';
const _historyFiltered =
    'Nothing matches these filters. Clear them to see every line.';
const _historyFilteredStale =
    'No history in the list as last read matches these filters.';

const _appsNone =
    'No applications are connected yet. Its indexers are not copied to any app.';
const _appsStale = 'Prowlarr listed no applications when it was last read.';
const _clientsNone =
    'No download clients are set up yet. A grab from here has nowhere to go.';
const _clientsStale =
    'Prowlarr listed no download clients when it was last read.';
const _tagsNone = 'No tags yet.';
const _tagsStale = 'Prowlarr listed no tags when it was last read.';

class _Server extends FakeProwlarr {
  _Server() {
    routes['GET search'] = jsonAnswer(<Object?>[]);
    routes['GET history'] = jsonAnswer({
      'page': 1,
      'pageSize': 50,
      'totalRecords': 0,
      'records': <Object?>[],
    });
    routes['GET applications'] = jsonAnswer(<Object?>[]);
    routes['GET downloadclient'] = jsonAnswer(<Object?>[]);
    routes['GET tag/detail'] = jsonAnswer(<Object?>[]);
  }

  Completer<void>? gate;

  List<ServiceRequest> get searches =>
      requests.where((r) => asked(r) == 'GET search').toList();

  @override
  Future<Result<ServiceResponse, HttpError>> send(
    ServiceRequest request,
  ) async {
    if (gate case final gate? when asked(request) == 'GET search') {
      await gate.future;
    }
    return super.send(request);
  }
}

Future<_Server> _open(
  WidgetTester tester, {
  _Server? server,
  String? tab,
  Size size = const Size(400, 800),
  double textScale = 1,
  Brightness brightness = Brightness.light,
  bool trueBlack = false,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final opened = server ?? _Server();
  final harness = Harness(server: opened);
  final screen = ProwlarrModule().routes().single;
  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp(
        theme: brightness == Brightness.light
            ? ArrTheme.light()
            : ArrTheme.dark(trueBlack: trueBlack),
        localizationsDelegates: const [
          ProwlarrLocalizations.delegate,
          ...uiLocalizationsDelegates,
        ],
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: Builder(
          builder: (context) =>
              screen.builder(context, harness.context, const {}),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  if (tab != null) {
    await tester.ensureVisible(find.widgetWithText(Tab, tab));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(Tab, tab));
    await tester.pumpAndSettle();
  }
  return opened;
}

Future<void> _search(WidgetTester tester, [String term = 'zzz']) async {
  await tester.enterText(find.byType(TextField), term);
  await tester.testTextInput.receiveAction(TextInputAction.search);
  await tester.pumpAndSettle();
}

Future<void> _chooseMovie(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Filters'));
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.widgetWithText(ChoiceChip, 'Movie'));
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(ChoiceChip, 'Movie'));
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.text('Done'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Done'));
  await tester.pumpAndSettle();
}

Finder get _list => find
    .descendant(
      of: find.byType(RefreshIndicator),
      matching: find.byType(Scrollable),
    )
    .first;

Finder get _body => find.byType(EmptyState);

void main() {
  group('a search that finds nothing', () {
    testWidgets('says so plainly, with a quiet Why? and one next step', (
      tester,
    ) async {
      await _open(tester);
      await _search(tester);

      expect(find.text(_none), findsOneWidget);
      expect(find.text(_why), findsOneWidget);
      expect(find.byIcon(Icons.search_off), findsOneWidget);
      expect(find.text(_again), findsOneWidget);
      expect(find.text(_without), findsNothing);
      expect(find.textContaining('No results'), findsNothing);
      expectColourNotAlone(tester);
    });

    testWidgets('Why? comes after the plain sentence', (tester) async {
      await _open(tester);
      await _search(tester);

      expect(
        tester.getTopLeft(find.text(_none)).dy,
        lessThan(tester.getTopLeft(find.text(_why)).dy),
      );
    });

    testWidgets('the button follows the words by default', (
      tester,
    ) async {
      await _open(tester);
      await _search(tester);

      expect(
        tester.getTopLeft(find.text(_none)).dy,
        lessThan(tester.getTopLeft(find.text(_again)).dy),
      );
    });

    testWidgets('the button comes before the words with larger text', (
      tester,
    ) async {
      await _open(tester, textScale: 2);
      await _search(tester);

      expect(
        tester.getTopLeft(find.text(_again)).dy,
        lessThan(tester.getTopLeft(find.text(_none)).dy),
      );
    });

    testWidgets('Search again asks the indexers once more', (tester) async {
      final server = await _open(tester);
      await _search(tester);
      final before = server.searches.length;

      await tester.tap(find.text(_again));
      await tester.pumpAndSettle();

      expect(server.searches.length, before + 1);
    });

    testWidgets('after changing the kind it offers Search without filters', (
      tester,
    ) async {
      final server = await _open(tester);
      await _chooseMovie(tester);
      await _search(tester);

      expect(server.searches.last.query['type'], ['movie']);
      expect(find.text(_without), findsOneWidget);
      expect(find.text(_again), findsNothing);

      await tester.tap(find.text(_without));
      await tester.pumpAndSettle();

      expect(server.searches.last.query['type'], ['search']);
      expect(find.byTooltip('Filters'), findsOneWidget);
      expect(find.text(_again), findsOneWidget);
      expect(find.text(_without), findsNothing);
    });

    testWidgets('Search again is at least 48 dp tall and wide', (tester) async {
      await _open(tester);
      await _search(tester);

      expectButtonAtLeast48(tester, _again, within: _body);
    });

    testWidgets('Search without filters is at least 48 dp tall and wide', (
      tester,
    ) async {
      await _open(tester);
      await _chooseMovie(tester);
      await _search(tester);

      expectButtonAtLeast48(tester, _without, within: _body);
    });

    testWidgets('an old empty search says so with no Why? and no button', (
      tester,
    ) async {
      final server = await _open(tester);
      await _search(tester);
      server.down = failedAnswer(const Unreachable());
      await tester.tap(find.byTooltip('Search the indexers'));
      await tester.pumpAndSettle();

      expect(find.byType(StaleNotice), findsOneWidget);
      expect(find.text(_noneStale), findsOneWidget);
      expect(find.text(_none), findsNothing);
      expect(find.text(_why), findsNothing);
      expect(find.text(_again), findsNothing);
      expect(find.text(_without), findsNothing);
    });

    testWidgets('a search that is still running is no empty state', (
      tester,
    ) async {
      final server = _Server()..gate = Completer<void>();
      await _open(tester, server: server);
      await tester.enterText(find.byType(TextField), 'zzz');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pump();

      expect(find.text(_none), findsNothing);
      expect(find.text(_noneStale), findsNothing);
      expect(find.text(_why), findsNothing);
      server.gate!.complete();
      await tester.pumpAndSettle();
    });

    testWidgets('a failed search is no empty state', (tester) async {
      final server = await _open(tester);
      server.down = failedAnswer(const Unreachable());
      await _search(tester);

      expect(find.text(_none), findsNothing);
      expect(find.text(_noneStale), findsNothing);
      expect(find.text(_why), findsNothing);
      expect(find.text('Retry'), findsOneWidget);
    });
  });

  group('the history with nothing in it', () {
    testWidgets('says so plainly with a second sentence and an icon', (
      tester,
    ) async {
      await _open(tester, tab: 'History');

      expect(find.text(_historyNone), findsOneWidget);
      expect(find.text(_historyNote), findsOneWidget);
      expect(find.text('Clear filters'), findsNothing);
      expect(find.byIcon(Icons.history), findsWidgets);
      expect(find.textContaining('has no history'), findsNothing);
      expectColourNotAlone(tester);
    });

    testWidgets('an old empty history says so and gives no second line', (
      tester,
    ) async {
      final server = await _open(tester, tab: 'History');
      server.down = failedAnswer(const Unreachable());
      await tester.tap(find.byTooltip('Refresh'));
      await tester.pumpAndSettle();

      expect(find.byType(StaleNotice), findsOneWidget);
      expect(find.text(_historyStale), findsOneWidget);
      expect(find.text(_historyNone), findsNothing);
      expect(find.text(_historyNote), findsNothing);
      expect(find.text('Clear filters'), findsNothing);
    });

    testWidgets('a failed history is no empty state', (tester) async {
      final server = _Server()..down = failedAnswer(const Unreachable());
      await _open(tester, server: server, tab: 'History');

      expect(find.text(_historyNone), findsNothing);
      expect(find.text(_historyStale), findsNothing);
      expect(find.text(_historyNote), findsNothing);
    });

    testWidgets('a filter that leaves nothing offers Clear filters', (
      tester,
    ) async {
      final server = await _open(tester, tab: 'History');
      await tester.tap(find.widgetWithText(ChoiceChip, 'Sign-ins'));
      await tester.pumpAndSettle();

      final empty = find.byType(EmptyStateBody);
      expect(find.text(_historyFiltered), findsOneWidget);
      expect(find.text(_historyNote), findsNothing);
      expect(
        find.descendant(of: empty, matching: find.text('Clear filters')),
        findsOneWidget,
      );
      expectButtonAtLeast48(tester, 'Clear filters', within: empty);

      final before = server.requests.length;
      await tester.tap(
        find.descendant(of: empty, matching: find.text('Clear filters')),
      );
      await tester.pumpAndSettle();

      expect(server.requests.length, greaterThan(before));
      expect(find.text(_historyFiltered), findsNothing);
      expect(find.text(_historyNone), findsOneWidget);
    });

    testWidgets('an old filtered history says it is of the last read', (
      tester,
    ) async {
      final server = await _open(tester, tab: 'History');
      await tester.tap(find.widgetWithText(ChoiceChip, 'Sign-ins'));
      await tester.pumpAndSettle();
      server.down = failedAnswer(const Unreachable());
      await tester.tap(find.byTooltip('Refresh'));
      await tester.pumpAndSettle();

      expect(find.text(_historyFilteredStale), findsOneWidget);
      expect(find.text(_historyFiltered), findsNothing);
      expect(
        find.descendant(
          of: find.byType(EmptyStateBody),
          matching: find.text('Clear filters'),
        ),
        findsOneWidget,
      );
    });
  });

  group('the setup with nothing set up', () {
    testWidgets('says each section plainly', (tester) async {
      await _open(tester, tab: 'Setup', size: const Size(400, 3000));

      expect(find.text(_appsNone), findsOneWidget);
      expect(find.text(_clientsNone), findsOneWidget);
      expect(find.text(_tagsNone), findsOneWidget);
      expect(find.textContaining('refused'), findsNothing);
      expect(find.textContaining('fault'), findsNothing);
    });

    testWidgets('an old empty setup says so for every section', (tester) async {
      final server = await _open(
        tester,
        tab: 'Setup',
        size: const Size(400, 3000),
      );
      server.down = failedAnswer(const Unreachable());
      await tester.tap(find.text('Refresh'));
      await tester.pumpAndSettle();

      expect(find.text(_appsStale), findsOneWidget);
      expect(find.text(_clientsStale), findsOneWidget);
      expect(find.text(_tagsStale), findsOneWidget);
      expect(find.text(_appsNone), findsNothing);
      expect(find.text(_clientsNone), findsNothing);
      expect(find.text(_tagsNone), findsNothing);
    });

    testWidgets('a failed setup is no empty state', (tester) async {
      final server = _Server()..down = failedAnswer(const Unreachable());
      await _open(
        tester,
        server: server,
        tab: 'Setup',
        size: const Size(400, 3000),
      );

      expect(find.text(_appsNone), findsNothing);
      expect(find.text(_appsStale), findsNothing);
      expect(find.text(_clientsNone), findsNothing);
      expect(find.text(_tagsNone), findsNothing);
    });
  });

  group('at 320 x 640', () {
    const screen = Size(320, 640);
    for (final theme in emptyThemes) {
      for (final scale in emptyTextScales) {
        final label = '$scale times text, ${emptyThemeName(theme)}';

        testWidgets('an empty search at $label', (tester) async {
          await _open(
            tester,
            size: screen,
            textScale: scale,
            brightness: theme.$1,
            trueBlack: theme.$2,
          );
          await _search(tester);

          expect(tester.takeException(), isNull);
          await tester.ensureVisible(find.text(_none));
          await tester.pumpAndSettle();
          expectWordsFit(tester, find.text(_none), screen);
          expectWordsFit(tester, find.text(_why), screen);
          await tester.ensureVisible(find.text(_again));
          await tester.pumpAndSettle();
          expectButtonOnScreen(tester, _again, screen, within: _body);
          expectButtonAtLeast48(tester, _again, within: _body);
        });

        testWidgets('an empty filtered search at $label', (tester) async {
          await _open(
            tester,
            size: screen,
            textScale: scale,
            brightness: theme.$1,
            trueBlack: theme.$2,
          );
          await _chooseMovie(tester);
          await _search(tester);

          expect(tester.takeException(), isNull);
          await tester.ensureVisible(find.text(_without));
          await tester.pumpAndSettle();
          expectButtonOnScreen(tester, _without, screen, within: _body);
          expectButtonAtLeast48(tester, _without, within: _body);
        });

        testWidgets('an empty history at $label', (tester) async {
          await _open(
            tester,
            tab: 'History',
            size: screen,
            textScale: scale,
            brightness: theme.$1,
            trueBlack: theme.$2,
          );

          expect(tester.takeException(), isNull);
          await tester.scrollUntilVisible(
            find.text(_historyNote),
            100,
            scrollable: _list,
          );
          await tester.pumpAndSettle();
          expectWordsFit(tester, find.text(_historyNone), screen);
          expectWordsFit(tester, find.text(_historyNote), screen);
        });

        testWidgets('an empty setup at $label', (tester) async {
          await _open(
            tester,
            tab: 'Setup',
            size: screen,
            textScale: scale,
            brightness: theme.$1,
            trueBlack: theme.$2,
          );

          expect(tester.takeException(), isNull);
          for (final words in [_appsNone, _clientsNone, _tagsNone]) {
            await tester.scrollUntilVisible(
              find.text(words),
              200,
              scrollable: _list,
            );
            await tester.pumpAndSettle();
            expectWordsFit(tester, find.text(words), screen);
          }
        });
      }
    }
  });
}
