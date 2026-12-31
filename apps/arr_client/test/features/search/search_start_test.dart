library;

import 'package:arr_client/features/discover/discover_quick_sheet.dart';
import 'package:arr_client/features/discover/discover_rail_view.dart';
import 'package:arr_client/features/search/search_screen.dart';
import 'package:arr_client/features/search/search_start.dart';
import 'package:core/core.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../../app/fake_library.dart';
import '../../text_fits.dart';
import 'search_screen_test.dart'
    show Search, Server, step, tab, title, typeAndWait;

const _films = {'Films': 'movies'};
const _withSeerr = {'Films': 'movies', 'Requests': 'requests'};

Server _trending(List<DiscoveryTitle> titles) => Server()..trending = titles;

Future<List<String>> _stored(Search search) async => search
    .app
    .services
    .preferences
    .recentSearches(await search.app.activeProfile);

List<String> _cards(WidgetTester tester) => [
  for (final card in tester.widgetList<PosterCard>(find.byType(PosterCard)))
    card.title,
];

Finder _chip(String term) => find.widgetWithText(ActionChip, term);

Future<void> _submit(WidgetTester tester, String term) async {
  await tester.enterText(find.byType(TextField), term);
  await tester.testTextInput.receiveAction(TextInputAction.search);
  await step(tester);
}

void main() {
  group('the first use', () {
    testWidgets('keeps the hint and offers nothing else without a source', (
      tester,
    ) async {
      final search = await Search.start(tester, instances: _films);

      expect(find.textContaining('Type a name'), findsOneWidget);
      expect(find.byIcon(Icons.search), findsOneWidget);
      expect(find.text('Recent searches'), findsNothing);
      expect(find.text('Clear recent searches'), findsNothing);
      expect(find.text('Trending'), findsNothing);
      expect(find.byType(PosterRail), findsNothing);
      expect(find.byType(DiscoverCategoryRail), findsNothing);
      expect(find.byType(PosterCard), findsNothing);
      expect(find.text('Retry'), findsNothing);
      expect(find.textContaining('Could not read'), findsNothing);
      await search.stop(tester);
    });

    testWidgets('with recents and no source shows no rail and no error', (
      tester,
    ) async {
      final search = await Search.start(
        tester,
        instances: _films,
        recents: ['alien'],
      );

      expect(_chip('alien'), findsOneWidget);
      expect(find.byType(PosterRail), findsNothing);
      expect(find.byType(DiscoverCategoryRail), findsNothing);
      expect(find.byType(DiscoverRailEmpty), findsNothing);
      expect(find.byType(DiscoverRailSkeleton), findsNothing);
      expect(find.text('Retry'), findsNothing);
      expect(find.textContaining('Could not read'), findsNothing);
      expect(find.textContaining('Not picked for you'), findsNothing);
      await search.stop(tester);
    });

    testWidgets('with a source shows Trending and says whose it is', (
      tester,
    ) async {
      final requests = _trending([title('Heat', 11), title('Alien', 12)]);
      final search = await Search.start(
        tester,
        instances: _withSeerr,
        served: {'Requests': requests},
      );

      expect(find.text('Trending'), findsOneWidget);
      expect(find.text('Trending on Requests. Not picked for you.'), findsOne);
      expect(find.byType(PosterCard), findsNWidgets(2));
      expect(find.text('Recent searches'), findsNothing);
      expect(find.textContaining('Type a name'), findsOneWidget);
      expect(requests.shelves, [DiscoveryCategory.trending]);
      await search.stop(tester);
    });

    testWidgets('a poster opens the title page', (tester) async {
      final search = await Search.start(
        tester,
        instances: _withSeerr,
        served: {
          'Requests': _trending([title('Heat', 11)]),
        },
      );

      await tester.tap(find.byType(PosterCard));
      await tester.pumpAndSettle();

      final router = GoRouter.of(tester.element(find.byType(Scaffold).first));
      expect(
        router.routerDelegate.currentConfiguration.last.matchedLocation,
        contains('items/11'),
      );
      await search.stop(tester);
    });

    testWidgets('a long press on a Trending poster opens the quick sheet', (
      tester,
    ) async {
      final search = await Search.start(
        tester,
        instances: _withSeerr,
        served: {
          'Requests': _trending([title('Heat', 11)]),
        },
      );

      await tester.longPress(find.byType(PosterCard));
      await tester.pumpAndSettle();

      expect(find.byType(DiscoverQuickSheet), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(DiscoverQuickSheet),
          matching: find.text('Open page'),
        ),
        findsOneWidget,
      );
      await search.stop(tester);
    });

    testWidgets('a Trending poster has the quick look screen reader action', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final search = await Search.start(
        tester,
        instances: _withSeerr,
        served: {
          'Requests': _trending([title('Heat', 11)]),
        },
      );

      final data = tester
          .getSemantics(find.bySemanticsLabel(RegExp('^Heat')))
          .getSemanticsData();
      expect(
        [
          for (final id in data.customSemanticsActionIds ?? const <int>[])
            CustomSemanticsAction.getAction(id)!.label!,
        ],
        ['Quick look'],
      );
      await search.stop(tester);
      handle.dispose();
    });

    testWidgets('a Trending that cannot be read says so and retries', (
      tester,
    ) async {
      final requests = _trending(const [])
        ..trendingFailure = const Unreachable();
      final search = await Search.start(
        tester,
        instances: _withSeerr,
        served: {'Requests': requests},
        recents: ['alien'],
      );

      expect(find.textContaining('Could not read'), findsWidgets);
      expect(find.text('Retry'), findsOneWidget);
      expect(_chip('alien'), findsOneWidget);
      requests
        ..trendingFailure = null
        ..trending = [title('Heat', 11)];
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.byType(PosterCard), findsOneWidget);
      expect(find.text('Retry'), findsNothing);
      await search.stop(tester);
    });

    testWidgets('with artwork off Trending builds no image', (tester) async {
      final withPoster = DiscoveryTitle(
        tmdbId: 11,
        mediaType: DiscoveryMediaType.movie,
        title: 'Heat',
        poster: MediaImage(
          type: MediaImageType.poster,
          remoteUrl: Uri.parse('https://images.invalid/11.jpg'),
        ),
        availability: Availability.unknown,
        availability4k: Availability.unknown,
      );
      final search = await Search.start(
        tester,
        instances: _withSeerr,
        artwork: false,
        served: {
          'Requests': _trending([withPoster]),
        },
      );

      expect(find.byType(PosterCard), findsOneWidget);
      expect(find.byType(Image, skipOffstage: false), findsNothing);
      await search.stop(tester);
    });
  });

  group('recent searches', () {
    testWidgets('come first, run again with one tap and are not Trending', (
      tester,
    ) async {
      final search = await Search.start(
        tester,
        instances: _films,
        recents: ['alien', 'tvdb:123'],
      );

      expect(find.text('Recent searches'), findsOneWidget);
      expect(_chip('alien'), findsOneWidget);
      expect(_chip('tvdb:123'), findsOneWidget);
      expect(find.textContaining('Type a name'), findsOneWidget);
      expect(find.text('Trending'), findsNothing);
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump();
      await tester.tap(_chip('alien'));
      await step(tester);

      expect(search['Films'].terms, ['alien']);
      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.focusNode!.hasFocus, isTrue);
      expect(field.controller!.selection.baseOffset, 'alien'.length);
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        'alien',
      );
      expect(find.text('Recent searches'), findsNothing);
      await search.stop(tester);
    });

    testWidgets('are told as kept on the device and never sent', (
      tester,
    ) async {
      final search = await Search.start(
        tester,
        instances: _films,
        recents: ['alien'],
      );

      expect(
        find.text(
          'Kept on this device only, for this profile. Never sent anywhere.',
        ),
        findsOneWidget,
      );
      await search.stop(tester);
    });

    testWidgets('are kept when a search is submitted, as typed', (
      tester,
    ) async {
      final search = await Search.start(tester, instances: _films);

      await _submit(tester, '  tvdb:71663 ');
      expect(await _stored(search), ['tvdb:71663']);
      await search.stop(tester);
    });

    testWidgets('are not kept for a search that was only typed', (
      tester,
    ) async {
      final search = await Search.start(tester, instances: _films);

      await typeAndWait(tester, 'alien');
      expect(await _stored(search), isEmpty);
      await search.stop(tester);
    });

    testWidgets('are kept when a result is opened', (tester) async {
      final search = await Search.start(tester, instances: _films);

      await typeAndWait(tester, 'alien');
      search['Films'].answer([search.movie('Films', 'Alien', 348)]);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Alien'));
      await tester.pumpAndSettle();

      expect(await _stored(search), ['alien']);
      await search.stop(tester);
    });

    testWidgets('are kept when a requestable result is opened', (tester) async {
      final search = await Search.start(tester, instances: _withSeerr);

      await typeAndWait(tester, 'heat');
      search['Films'].answer(const []);
      search['Requests'].answerTitles([title('Heat', 11)]);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Heat'));
      await tester.pumpAndSettle();

      expect(await _stored(search), ['heat']);
      await search.stop(tester);
    });

    testWidgets('are newest first, without repeats, at most ten', (
      tester,
    ) async {
      final search = await Search.start(tester, instances: _films);

      for (var n = 0; n < 11; n++) {
        await _submit(tester, 'term $n');
      }
      await _submit(tester, 'TERM 5');
      final stored = await _stored(search);

      expect(stored, hasLength(10));
      expect(stored.first, 'TERM 5');
      expect(
        stored.where((term) => term.toLowerCase() == 'term 5'),
        hasLength(1),
      );
      expect(stored, isNot(contains('term 0')));
      expect(stored, contains('term 1'));
      await tester.tap(find.byTooltip('Clear search'));
      await tester.pumpAndSettle();
      expect(find.byType(ActionChip), findsNWidgets(10));
      expect(_chip('TERM 5'), findsOneWidget);
      expect(_chip('term 5'), findsNothing);
      await search.stop(tester);
    });

    testWidgets('show at most ten chips', (tester) async {
      final search = await Search.start(
        tester,
        instances: _films,
        recents: [for (var n = 0; n < 14; n++) 'term $n'],
      );

      expect(find.byType(ActionChip), findsNWidgets(10));
      await search.stop(tester);
    });

    testWidgets('are left alone by another profile', (tester) async {
      final search = await Search.start(tester, instances: _films);
      final other = await search.app.addProfile('Guest');
      await search.app.services.preferences.saveRecentSearches(other, [
        'secret',
      ]);

      await _submit(tester, 'alien');

      expect(await _stored(search), ['alien']);
      expect(await search.app.services.preferences.recentSearches(other), [
        'secret',
      ]);
      await search.stop(tester);
    });

    testWidgets('the cleared line goes once the field is used again', (
      tester,
    ) async {
      final search = await Search.start(
        tester,
        instances: _films,
        recents: ['alien'],
      );

      await tester.tap(find.text('Clear recent searches'));
      await tester.pumpAndSettle();
      expect(find.text('Recent searches cleared'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'a');
      await tester.pump();
      await tester.enterText(find.byType(TextField), '');
      await tester.pumpAndSettle();

      expect(find.text('Recent searches cleared'), findsNothing);
      expect(find.textContaining('Type a name'), findsOneWidget);
      await search.stop(tester);
    });

    testWidgets('one control clears them, on screen and on the device', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final search = await Search.start(
        tester,
        instances: _films,
        recents: ['alien', 'heat'],
      );

      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump();
      await tester.tap(find.text('Clear recent searches'));
      await tester.pumpAndSettle();

      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.focusNode!.hasFocus, isTrue);
      expect(find.text('Recent searches cleared'), findsOneWidget);
      expect(
        tester.getSemantics(find.text('Recent searches cleared')),
        isSemantics(label: 'Recent searches cleared', isLiveRegion: true),
      );
      expect(find.byType(ActionChip), findsNothing);
      expect(find.text('Recent searches'), findsNothing);
      expect(find.text('Clear recent searches'), findsNothing);
      expect(find.textContaining('Type a name'), findsOneWidget);
      expect(await _stored(search), isEmpty);
      semantics.dispose();
      await search.stop(tester);
    });

    testWidgets('are not sent to any service until one is run', (tester) async {
      final search = await Search.start(
        tester,
        instances: _withSeerr,
        recents: ['alien'],
        served: {'Requests': _trending(const [])},
      );

      expect(search['Films'].asked, isEmpty);
      expect(search['Requests'].asked, isEmpty);
      await search.stop(tester);
    });

    testWidgets('and Trending sit together, recents first', (tester) async {
      final search = await Search.start(
        tester,
        instances: _withSeerr,
        recents: ['alien'],
        served: {
          'Requests': _trending([title('Heat', 11)]),
        },
      );

      expect(
        tester.getTopLeft(find.text('Recent searches')).dy,
        lessThan(tester.getTopLeft(find.text('Trending')).dy),
      );
      expect(find.byType(PosterCard), findsOneWidget);
      await search.stop(tester);
    });
  });

  group('a search with no result', () {
    testWidgets('without a source is the message and nothing more', (
      tester,
    ) async {
      final search = await Search.start(tester, instances: _films);

      await typeAndWait(tester, 'zzzz');
      search['Films'].answer(const []);
      await tester.pumpAndSettle();

      expect(find.textContaining('Nothing found'), findsWidgets);
      expect(find.text('Try these'), findsNothing);
      expect(find.text('Browse Discover'), findsNothing);
      expect(find.byType(PosterRail), findsNothing);
      await search.stop(tester);
    });

    testWidgets('with a source offers Trending and Browse Discover', (
      tester,
    ) async {
      final search = await Search.start(
        tester,
        instances: _withSeerr,
        served: {
          'Requests': _trending([title('Heat', 11)]),
        },
      );

      await typeAndWait(tester, 'zzzz');
      search['Films'].answer(const []);
      search['Requests'].answerTitles(const []);
      await tester.pumpAndSettle();

      expect(find.textContaining('Nothing found'), findsWidgets);
      expect(find.text('Try these'), findsOneWidget);
      expect(find.text('Trending'), findsOneWidget);
      expect(find.byType(PosterCard), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Browse Discover'), findsOne);
      await tester.tap(find.text('Browse Discover'));
      await tester.pumpAndSettle();
      expect(find.byType(SearchScreen), findsNothing);
      await search.stop(tester);
    });

    testWidgets('with Discover but no Trending offers only Browse', (
      tester,
    ) async {
      final search = await Search.start(
        tester,
        instances: {'Music': 'music'},
        musicLibraries: {'Music': FakeLibrary(itemKind: MediaKind.artist)},
        recents: ['bonobo'],
      );

      expect(_chip('bonobo'), findsOneWidget);
      expect(find.text('Trending'), findsNothing);
      await typeAndWait(tester, 'zzzz');
      search['Music'].answer(const []);
      await tester.pumpAndSettle();

      expect(find.text('Try these'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Browse Discover'), findsOne);
      expect(find.text('Trending'), findsNothing);
      expect(find.byType(PosterRail), findsNothing);
      await search.stop(tester);
    });

    testWidgets('keeps the retry of a failed service', (tester) async {
      final search = await Search.start(
        tester,
        instances: _withSeerr,
        served: {
          'Requests': _trending([title('Heat', 11)]),
        },
      );

      await typeAndWait(tester, 'zzzz');
      search['Films'].fail();
      search['Requests'].answerTitles(const []);
      await tester.pumpAndSettle();

      expect(find.byTooltip('Retry'), findsOneWidget);
      expect(find.text('Try these'), findsOneWidget);
      await search.stop(tester);
    });
  });

  group('on a small screen', () {
    for (final scale in [1.0, 1.5, 2.0, 2.5, 3.0]) {
      testWidgets('the start fits at ${scale * 100}% text', (tester) async {
        useTextScale(tester, scale);
        final semantics = tester.ensureSemantics();
        final search = await Search.start(
          tester,
          instances: _withSeerr,
          size: const Size(320, 640),
          recents: [
            'a very long search term that has to wrap onto lines',
            for (var n = 1; n < 10; n++) 'term $n',
          ],
          served: {
            'Requests': _trending([title('Heat', 11), title('Alien', 12)]),
          },
        );

        expect(find.byType(ActionChip), findsNWidgets(10));
        final screen = tester.getRect(find.byType(Scaffold).first);
        final heading = tester.getRect(find.text('Recent searches'));
        final first = tester.getRect(find.byType(ActionChip).first);
        expect(screen.contains(heading.topLeft), isTrue);
        expect(first.bottom, lessThanOrEqualTo(screen.bottom));
        expect(first.right, lessThanOrEqualTo(screen.right));
        for (final chip in find.byType(ActionChip).evaluate()) {
          final size = tester.getSize(find.byWidget(chip.widget));
          expect(size.height, greaterThanOrEqualTo(48));
          expect(size.width, lessThanOrEqualTo(320));
        }
        final list = find
            .descendant(
              of: find.byType(SearchStart),
              matching: find.byType(Scrollable),
            )
            .first;
        await tester.scrollUntilVisible(
          find.text('Clear recent searches'),
          100,
          scrollable: list,
        );
        expect(find.text('Clear recent searches'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.byType(PosterRail),
          100,
          scrollable: list,
        );
        expect(find.byType(PosterCard), findsWidgets);
        await expectAccessibleThroughout(tester);
        semantics.dispose();
        await search.stop(tester);
      });

      testWidgets('no result fits at ${scale * 100}% text', (tester) async {
        useTextScale(tester, scale);
        final semantics = tester.ensureSemantics();
        final search = await Search.start(
          tester,
          instances: _withSeerr,
          size: const Size(320, 640),
          served: {
            'Requests': _trending([title('Heat', 11)]),
          },
        );

        await typeAndWait(tester, 'zzzz');
        search['Films'].answer(const []);
        search['Requests'].answerTitles(const []);
        await tester.pumpAndSettle();

        expect(find.text('Try these'), findsOneWidget);
        await expectAccessibleThroughout(tester);
        semantics.dispose();
        await search.stop(tester);
      });
    }
  });

  group('Not for me', () {
    HiddenTitle hidden(Search search, int id, String name) => HiddenTitle(
      serviceId: search.ids['Requests']!,
      mediaType: DiscoveryMediaType.movie,
      tmdbId: id,
      title: name,
    );

    testWidgets('Trending leaves a hidden title out', (tester) async {
      final search = await Search.start(
        tester,
        instances: _withSeerr,
        served: {
          'Requests': _trending([title('Heat', 11), title('Alien', 12)]),
        },
      );
      expect(find.byType(PosterCard), findsNWidgets(2));

      await search.app.services.preferences.saveHiddenTitles(
        await search.app.activeProfile,
        [hidden(search, 11, 'Heat')],
      );
      await tester.pumpAndSettle();

      expect(_cards(tester), ['Alien']);
      await search.stop(tester);
    });

    testWidgets('a long press hides it with an Undo', (tester) async {
      final search = await Search.start(
        tester,
        instances: _withSeerr,
        served: {
          'Requests': _trending([title('Heat', 11), title('Alien', 12)]),
        },
      );

      expect(_cards(tester), ['Heat', 'Alien']);
      await tester.longPress(find.byType(PosterCard).first);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(OutlinedButton, 'Not for me'));
      await tester.pumpAndSettle();

      expect(find.text('Hidden: Heat'), findsOneWidget);
      expect(_cards(tester), ['Alien']);
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(_cards(tester), ['Heat', 'Alien']);
      await search.stop(tester);
    });

    testWidgets('a hidden title is still found by name, with a note and a '
        'way back', (tester) async {
      final semantics = tester.ensureSemantics();
      final search = await Search.start(
        tester,
        instances: {'Films': 'movies', 'Requests': 'requests'},
        served: {'Requests': _trending(const [])},
      );
      await search.app.services.preferences.saveHiddenTitles(
        await search.app.activeProfile,
        [hidden(search, 1, 'Alien')],
      );

      await typeAndWait(tester, 'alien');
      search['Requests'].answerTitles([title('Alien', 1), title('Heat', 2)]);
      search['Films'].answer(const []);
      await tester.pumpAndSettle();

      expect(find.text('Alien'), findsOneWidget);
      expect(find.text('You hid this from suggestions'), findsOneWidget);
      expect(find.text('Show in suggestions'), findsOneWidget);
      expect(
        find.bySemanticsLabel(RegExp('Show Alien in suggestions')),
        findsOneWidget,
      );
      await tester.tap(find.text('Show in suggestions'));
      await tester.pumpAndSettle();

      expect(find.text('You hid this from suggestions'), findsNothing);
      expect(
        await search.app.services.preferences.hiddenTitles(
          await search.app.activeProfile,
        ),
        isEmpty,
      );
      semantics.dispose();
      await search.stop(tester);
    });

    for (final hiddenType in DiscoveryMediaType.values) {
      testWidgets('the note is on the ${hiddenType.name} with the number that '
          'was hidden and not on the other kind', (tester) async {
        final search = await Search.start(
          tester,
          instances: {'Films': 'movies', 'Requests': 'requests'},
          served: {'Requests': _trending(const [])},
        );
        await search.app.services.preferences.saveHiddenTitles(
          await search.app.activeProfile,
          [
            HiddenTitle(
              serviceId: search.ids['Requests']!,
              mediaType: hiddenType,
              tmdbId: 5,
              title: 'Five',
            ),
          ],
        );

        await typeAndWait(tester, 'five');
        search['Requests'].answerTitles([
          title('Movie Five', 5),
          DiscoveryTitle(
            tmdbId: 5,
            mediaType: DiscoveryMediaType.series,
            title: 'Series Five',
            availability: Availability.unknown,
            availability4k: Availability.unknown,
          ),
        ]);
        search['Films'].answer(const []);
        await tester.pumpAndSettle();

        final note = find.text('You hid this from suggestions');
        final movieNote = hiddenType == DiscoveryMediaType.movie;
        expect(note, movieNote ? findsOneWidget : findsNothing);
        await tester.tap(tab('Series (1)'));
        await tester.pumpAndSettle();
        expect(note, movieNote ? findsNothing : findsOneWidget);
        await search.stop(tester);
      });
    }

    testWidgets('Show in suggestions works by the screen reader action', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final search = await Search.start(
        tester,
        instances: {'Films': 'movies', 'Requests': 'requests'},
        served: {'Requests': _trending(const [])},
      );
      await search.app.services.preferences.saveHiddenTitles(
        await search.app.activeProfile,
        [hidden(search, 1, 'Alien')],
      );
      await typeAndWait(tester, 'alien');
      search['Requests'].answerTitles([title('Alien', 1)]);
      search['Films'].answer(const []);
      await tester.pumpAndSettle();

      tester.semantics.tap(
        find.semantics.byLabel(RegExp('Show Alien in suggestions')),
      );
      await tester.pumpAndSettle();

      expect(find.text('You hid this from suggestions'), findsNothing);
      expect(
        await search.app.services.preferences.hiddenTitles(
          await search.app.activeProfile,
        ),
        isEmpty,
      );
      semantics.dispose();
      await search.stop(tester);
    });

    testWidgets('the note and button fit at 320 dp and 300% text', (
      tester,
    ) async {
      useTextScale(tester, 3);
      final search = await Search.start(
        tester,
        instances: {'Films': 'movies', 'Requests': 'requests'},
        served: {'Requests': _trending(const [])},
        size: const Size(320, 640),
      );
      await search.app.services.preferences.saveHiddenTitles(
        await search.app.activeProfile,
        [hidden(search, 1, 'Alien')],
      );

      await typeAndWait(tester, 'alien');
      search['Requests'].answerTitles([title('Alien', 1)]);
      search['Films'].answer(const []);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expectTextFits(find.text('You hid this from suggestions'));
      final button = find.widgetWithText(TextButton, 'Show in suggestions');
      expect(tester.getSize(button).height, greaterThanOrEqualTo(48));
      await expectAccessibleThroughout(tester);
      await search.stop(tester);
    });
  });
}
