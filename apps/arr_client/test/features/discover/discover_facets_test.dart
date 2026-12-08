library;

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';

import '../../text_fits.dart';
import 'support.dart';

const _movie = DiscoveryMediaType.movie;

const _drama = DiscoveryFacet(
  kind: DiscoveryFacetKind.genre,
  id: 18,
  name: 'Drama',
);

const _comedy = DiscoveryFacet(
  kind: DiscoveryFacetKind.genre,
  id: 35,
  name: 'Comedy',
);

const _action = DiscoveryFacet(
  kind: DiscoveryFacetKind.genre,
  id: 28,
  name: 'Action',
);

List<Series> _shows(String id) => [
  show(id, 1, 'Held By Tmdb', tmdb: 101, added: DateTime(2026, 1, 1)),
];

List<Movie> _films(String id) => [
  film(id, 1, 'Held Film', tmdb: 101, added: DateTime(2026, 1, 1)),
];

Finder _chip(String name) => find.widgetWithText(ChoiceChip, name);

Finder _scroller() => find
    .descendant(
      of: find.byType(CustomScrollView),
      matching: find.byType(Scrollable),
    )
    .first;

Future<void> _open(WidgetTester tester, String name) async {
  await tester.tap(_chip(name));
  await tester.pump();
  await tester.pump();
}

void main() {
  testWidgets('offers the genres and the networks, and no shelf of them', (
    tester,
  ) async {
    final home = await DiscoverHarness.start(tester, shows: _shows);
    home.seerr!.genreAnswer = const Ok([_drama, _comedy]);
    await home.pump(tester);

    expect(find.text('Browse'), findsOneWidget);
    expect(
      find.text('Pick a genre or a network to see its shows below.'),
      findsOneWidget,
    );
    expect(_chip('Drama'), findsOneWidget);
    expect(_chip('Comedy'), findsOneWidget);
    expect(_chip('Netflix'), findsOneWidget);
    expect(_chip('Marvel'), findsNothing);
    expect(home.seerr!.count('genres series'), 1);
    expect(home.seerr!.asked.where((ask) => ask.startsWith('browse')), isEmpty);
    await home.stop(tester);
  });

  testWidgets('a genre chip opens a shelf of that genre, not held', (
    tester,
  ) async {
    final home = await DiscoverHarness.start(tester, shows: _shows);
    home.seerr!.genreAnswer = const Ok([_drama, _comedy]);
    home.seerr!.browsed['genre 18'] = pageOf([
      title(101, name: 'In Library'),
      title(401, name: 'Drama Fresh'),
      title(900, name: 'A Film', type: _movie),
    ]);
    await home.pump(tester);

    await _open(tester, 'Drama');

    expect(find.text('Drama Fresh'), findsOneWidget);
    expect(find.text('In Library'), findsNothing);
    expect(find.text('A Film'), findsNothing);
    expect(
      find.text(
        'Shows under Drama that are not in your library. Pick the chip again '
        'to close this shelf.',
      ),
      findsOneWidget,
    );
    expect(home.seerr!.count('browse genre 18'), 1);
    await home.stop(tester);
  });

  testWidgets('the chosen chip says so with a mark, not by colour only', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final home = await DiscoverHarness.start(tester, shows: _shows);
    home.seerr!.genreAnswer = const Ok([_drama]);
    await home.pump(tester);
    expect(tester.widget<ChoiceChip>(_chip('Drama')).selected, isFalse);
    expect(
      find.descendant(
        of: _chip('Drama'),
        matching: find.byIcon(Icons.theater_comedy_outlined),
      ),
      findsOneWidget,
    );

    await _open(tester, 'Drama');

    final chosen = tester.widget<ChoiceChip>(_chip('Drama'));
    expect(chosen.selected, isTrue);
    expect(chosen.showCheckmark, isTrue);
    expect(
      tester.getSemantics(_chip('Drama')),
      matchesSemantics(
        label: 'Drama',
        isButton: true,
        isEnabled: true,
        hasEnabledState: true,
        isSelected: true,
        hasSelectedState: true,
        isFocusable: true,
        hasTapAction: true,
        hasFocusAction: true,
      ),
    );
    semantics.dispose();
    await home.stop(tester);
  });

  testWidgets('the chip again closes the shelf', (tester) async {
    final home = await DiscoverHarness.start(tester, shows: _shows);
    home.seerr!.genreAnswer = const Ok([_drama]);
    home.seerr!.browsed['genre 18'] = pageOf([title(401, name: 'Drama Fresh')]);
    await home.pump(tester);
    await _open(tester, 'Drama');
    expect(find.text('Drama Fresh'), findsOneWidget);

    await tester.tap(_chip('Drama'));
    await tester.pump();

    expect(find.text('Drama Fresh'), findsNothing);
    await home.stop(tester);
  });

  testWidgets('another chip replaces the shelf', (tester) async {
    final home = await DiscoverHarness.start(tester, shows: _shows);
    home.seerr!.genreAnswer = const Ok([_drama, _comedy]);
    home.seerr!.browsed['genre 18'] = pageOf([title(401, name: 'Drama Fresh')]);
    home.seerr!.browsed['genre 35'] = pageOf([
      title(402, name: 'Comedy Fresh'),
    ]);
    await home.pump(tester);
    await _open(tester, 'Drama');

    await _open(tester, 'Comedy');

    expect(find.text('Drama Fresh'), findsNothing);
    expect(find.text('Comedy Fresh'), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('a network chip opens the shelf of that network', (tester) async {
    final home = await DiscoverHarness.start(tester, shows: _shows);
    home.seerr!.browsed['network 213'] = pageOf([
      title(403, name: 'Netflix Fresh'),
    ]);
    await home.pump(tester);

    await _open(tester, 'Netflix');

    expect(find.text('Netflix Fresh'), findsOneWidget);
    expect(home.seerr!.count('browse network 213'), 1);
    await home.stop(tester);
  });

  testWidgets('says so when a genre has nothing new', (tester) async {
    final home = await DiscoverHarness.start(tester, shows: _shows);
    home.seerr!.genreAnswer = const Ok([_drama]);
    await home.pump(tester);

    await _open(tester, 'Drama');

    expect(
      find.textContaining('Shows under Drama that are not in your library'),
      findsOneWidget,
    );
    expect(
      find.text('Nothing to show on this shelf right now.'),
      findsNWidgets(4),
    );
    await home.stop(tester);
  });

  testWidgets('a failed genre list says so and can be tried again', (
    tester,
  ) async {
    final home = await DiscoverHarness.start(tester, shows: _shows);
    home.seerr!.genreAnswer = const Err(Unreachable());
    await home.pump(tester);

    expect(find.text('The genres could not be loaded.'), findsOneWidget);
    expect(_chip('Netflix'), findsNothing);
    home.seerr!.genreAnswer = const Ok([_drama]);

    await tester.tap(find.widgetWithText(TextButton, 'Retry').first);
    await tester.pump();
    await tester.pump();

    expect(_chip('Drama'), findsOneWidget);
    expect(home.seerr!.count('genres series'), 2);
    await home.stop(tester);
  });

  testWidgets('a failed shelf of a genre has its own retry', (tester) async {
    final semantics = tester.ensureSemantics();
    final home = await DiscoverHarness.start(tester, shows: _shows);
    home.seerr!.genreAnswer = const Ok([_drama]);
    home.seerr!.browsed['genre 18'] = const Err(Unreachable());
    await home.pump(tester);

    await _open(tester, 'Drama');

    expect(find.bySemanticsLabel('Retry Drama'), findsOneWidget);
    semantics.dispose();
    await home.stop(tester);
  });

  testWidgets('films offer genres and studios, and browse by studio', (
    tester,
  ) async {
    final home = await DiscoverHarness.start(
      tester,
      movies: true,
      films: _films,
    );
    home.seerr!.genreAnswer = const Ok([_action]);
    home.seerr!.browsed['studio 420'] = pageOf([
      title(501, name: 'Marvel Fresh', type: _movie),
      title(101, name: 'Held Film', type: _movie),
    ]);
    await home.pump(tester);

    expect(
      find.text('Pick a genre or a studio to see its films below.'),
      findsOneWidget,
    );
    expect(_chip('Action'), findsOneWidget);
    expect(_chip('Netflix'), findsNothing);
    expect(home.seerr!.count('genres movie'), 1);

    await _open(tester, 'Marvel');

    expect(find.text('Marvel Fresh'), findsOneWidget);
    expect(find.text('Held Film'), findsNothing);
    expect(
      find.textContaining('Films under Marvel that are not in your library'),
      findsOneWidget,
    );
    await home.stop(tester);
  });

  testWidgets('refreshing reads the genres again', (tester) async {
    final home = await DiscoverHarness.start(tester, shows: _shows);
    home.seerr!.genreAnswer = const Ok([_drama]);
    await home.pump(tester);

    await tester.tap(find.byIcon(Icons.refresh).last);
    await tester.pump();
    await tester.pump();

    expect(home.seerr!.count('genres series'), 2);
    await home.stop(tester);
  });

  for (final trueBlack in [false, true]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets('is accessible at 320 dp, ${scale * 100}% text'
          '${trueBlack ? ', true black' : ''}', (tester) async {
        final semantics = tester.ensureSemantics();
        final home = await DiscoverHarness.start(
          tester,
          shows: _shows,
          size: const Size(320, 640),
        );
        home.seerr!.genreAnswer = const Ok([_drama, _comedy]);
        home.seerr!.browsed['genre 18'] = pageOf([
          title(401, name: 'Drama Fresh With A Rather Long Name Indeed'),
        ]);
        await home.pump(tester, textScale: scale, trueBlack: trueBlack);
        await _open(tester, 'Drama');

        expect(tester.takeException(), isNull);
        final tap = tester.getSize(_chip('Drama'));
        expect(tap.height, greaterThanOrEqualTo(48));
        await expectAccessibleThroughout(
          tester,
          scrollable: _scroller(),
          bothThemes: !trueBlack,
        );
        semantics.dispose();
        await home.stop(tester);
      });
    }
  }

  testWidgets('the browse chips show whole labels at large text', (
    tester,
  ) async {
    const long = 'Action and Adventure Documentaries';
    final home = await DiscoverHarness.start(
      tester,
      shows: _shows,
      size: const Size(320, 3000),
    );
    home.seerr!.genreAnswer = const Ok([
      DiscoveryFacet(kind: DiscoveryFacetKind.genre, id: 1, name: long),
    ]);
    await home.pump(tester, textScale: 3);

    expectChipLabelsFit([long]);
    await home.stop(tester);
  });
}
