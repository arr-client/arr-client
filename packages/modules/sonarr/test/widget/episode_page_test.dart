import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sonarr/src/l10n/generated/sonarr_localizations.dart';
import 'package:sonarr/src/screens/episode_airing.dart';
import 'package:sonarr/src/screens/episode_steps.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';
import 'support.dart';

Map<String, Object?> _episode(Screens screens, int id) =>
    byId(screens.server.episodes[1]!, id);

Map<String, Object?> _file(Screens screens) =>
    _episode(screens, 13)['episodeFile']! as Map<String, Object?>;

Episode _numbered(int season, int number) => Episode(
  ref: episodeRef(season * 100 + number),
  title: 'T',
  sortTitle: '$season-$number',
  monitored: true,
  state: ItemState.missing,
  seasonNumber: season,
  episodeNumber: number,
  hasFile: false,
);

Future<void> _open(WidgetTester tester, Screens screens, int id) {
  useScreenSize(tester, 412, 4000);
  return screens.open(
    tester,
    screens.harness.library.detailRoute(episodeRef(id)),
  );
}

Future<List<String>> _lines(
  WidgetTester tester,
  DisplayPreferences display,
) async {
  late List<String> lines;
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: const [
        SonarrLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
      ],
      supportedLocales: const [Locale('en')],
      home: DisplayFormatsScope(
        preferences: display,
        child: Builder(
          builder: (context) {
            lines = episodeAiringLines(
              context,
              SonarrLocalizations.of(context),
              Episode(
                ref: episodeRef(1),
                title: 'T',
                sortTitle: 'T',
                monitored: true,
                state: ItemState.missing,
                seasonNumber: 1,
                episodeNumber: 1,
                hasFile: false,
                airDateUtc: DateTime(2026, 12, 7, 15, 30).toUtc(),
              ),
              now: DateTime(2026, 12, 5, 12),
            );
            return const SizedBox();
          },
        ),
      ),
    ),
  );
  return lines;
}

void main() {
  group('the display choices on the airing lines', () {
    testWidgets('say in 2 days with relative dates on', (tester) async {
      final lines = await _lines(tester, const DisplayPreferences());

      expect(lines.first, 'Airs in 2 days at 3:30 PM');
    });

    testWidgets('say the date with relative dates off', (tester) async {
      final lines = await _lines(
        tester,
        const DisplayPreferences(relativeDates: false),
      );

      expect(lines.first, 'Airs Monday, December 7, 2026 at 3:30 PM');
    });

    testWidgets('use the chosen 24 hour time', (tester) async {
      final lines = await _lines(
        tester,
        const DisplayPreferences(timeFormat: TimeFormat.twentyFourHour),
      );

      expect(lines.first, 'Airs in 2 days at 15:30');
      expect(lines[1], contains('15:30'));
    });
  });

  group('the neighbours of an episode', () {
    final all = [
      _numbered(1, 3),
      _numbered(0, 1),
      _numbered(1, 1),
      _numbered(2, 1),
      _numbered(1, 2),
    ];

    test('are the ones before and after it in its season', () {
      final middle = episodeNeighbours(all, _numbered(1, 2));

      expect(middle.previous?.episodeNumber, 1);
      expect(middle.next?.episodeNumber, 3);
      expect(middle.previous?.seasonNumber, 1);
      expect(middle.next?.seasonNumber, 1);
    });

    test('stop at the first and the last of the season', () {
      expect(episodeNeighbours(all, _numbered(1, 1)).previous, isNull);
      expect(episodeNeighbours(all, _numbered(1, 1)).next, isNotNull);
      expect(episodeNeighbours(all, _numbered(1, 3)).next, isNull);
      expect(episodeNeighbours(all, _numbered(1, 3)).previous, isNotNull);
      expect(episodeNeighbours(all, _numbered(0, 1)).previous, isNull);
      expect(episodeNeighbours(all, _numbered(0, 1)).next, isNull);
    });

    test('are none for an episode the list does not hold', () {
      final none = episodeNeighbours(all, _numbered(1, 9));

      expect(none.previous, isNull);
      expect(none.next, isNull);
    });
  });

  group('the airing sentence', () {
    final now = DateTime(2026, 12, 5, 12);
    late SonarrLocalizations strings;

    setUp(() async {
      strings = await SonarrLocalizations.delegate.load(const Locale('en'));
    });

    String sentence(DateTime aired) =>
        airingSentence(strings, aired: aired, now: now, time: '21:00');

    test('says how long ago an episode aired', () {
      expect(sentence(DateTime(2026, 12, 2, 9)), 'Aired 3 days ago');
      expect(sentence(DateTime(2026, 12, 4, 9)), 'Aired yesterday');
      expect(sentence(DateTime(2026, 12, 5, 9)), 'Aired today');
      expect(sentence(DateTime(1962, 9, 26, 9)), 'Aired 64 years ago');
    });

    test('says when an episode will air, with the time', () {
      expect(sentence(DateTime(2026, 12, 6, 21)), 'Airs tomorrow at 21:00');
      expect(sentence(DateTime(2026, 12, 7, 21)), 'Airs in 2 days at 21:00');
      expect(sentence(DateTime(2026, 12, 5, 21)), 'Airs today at 21:00');
    });
  });

  group('the episode page', () {
    testWidgets('says when it aired, the exact date, the network and runtime', (
      tester,
    ) async {
      final screens = Screens();
      await _open(tester, screens, 13);

      expect(find.textContaining('Aired '), findsOneWidget);
      expect(find.textContaining('years ago'), findsOneWidget);
      expect(
        find.textContaining(
          RegExp(r'^Air date: \w+, September 2[67], 1962, .+$'),
        ),
        findsOneWidget,
      );
      expect(find.text('Network: redacted-4'), findsOneWidget);
      expect(find.text('25 min'), findsOneWidget);
    });

    testWidgets('shows the state with its icon and word', (tester) async {
      final screens = Screens();
      await _open(tester, screens, 13);

      expect(find.text('Downloaded as HDTV-720p'), findsOneWidget);
      expect(find.byIcon(Icons.check_circle), findsOneWidget);

      await screens.back(tester);
      await _open(tester, screens, 15);
      expect(find.text('Missing'), findsOneWidget);
      expect(find.byIcon(Icons.error_outline), findsWidgets);
    });

    testWidgets('keeps the monitor switch and both searches', (tester) async {
      final screens = Screens();
      await _open(tester, screens, 13);

      expect(find.byType(MonitorSwitch), findsOneWidget);
      expect(find.text('Search automatically'), findsOneWidget);
      expect(find.text('Interactive search'), findsOneWidget);
    });

    testWidgets('the file card lists everything the server knows', (
      tester,
    ) async {
      final screens = Screens();
      _file(screens)
        ..['sceneName'] = 'Show.S01E01.720p.HDTV-GRP'
        ..['indexerFlags'] = 9
        ..['customFormatScore'] = 25
        ..['customFormats'] = [
          {'id': 1, 'name': 'Atmos'},
        ]
        ..['qualityCutoffNotMet'] = true
        ..['mediaInfo'] = {
          'videoCodec': 'x265',
          'resolution': '1920x1080',
          'videoBitDepth': 10,
          'videoDynamicRangeType': 'HDR10',
          'audioCodec': 'EAC3',
          'audioChannels': 5.1,
          'audioLanguages': 'eng/jpn',
          'subtitles': 'eng/fre',
          'runTime': '0:24:10',
        };
      useScreenSize(tester, 412, 4000);
      await _open(tester, screens, 13);

      expect(find.text('Cutoff not met'), findsNWidgets(2));
      for (final text in [
        'Path (cannot be changed here)',
        'Relative path',
        'Quality',
        'HDTV-720p',
        'Cutoff',
        'Languages',
        'English',
        'x265 1920x1080, 10-bit, HDR10',
        'EAC3 5.1',
        'eng/jpn',
        'eng/fre',
        '0:24:10',
        'Show.S01E01.720p.HDTV-GRP',
        'Atmos',
        '25',
        'Freeleech, Internal',
        'Added',
      ]) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
    });

    testWidgets('a file without media info shows no blank rows', (
      tester,
    ) async {
      final screens = Screens();
      _file(screens)
        ..remove('mediaInfo')
        ..remove('sceneName')
        ..remove('indexerFlags');
      useScreenSize(tester, 412, 4000);
      await _open(tester, screens, 13);

      expect(find.text('Quality'), findsOneWidget);
      for (final name in [
        'Video',
        'Audio',
        'Audio languages',
        'Subtitles',
        'Run time',
        'Scene name',
        'Indexer flags',
      ]) {
        expect(find.text(name), findsNothing, reason: name);
      }
    });

    testWidgets('an episode without a file says so and has no file card', (
      tester,
    ) async {
      final screens = Screens();
      await _open(tester, screens, 15);

      expect(find.text('No file'), findsOneWidget);
      expect(find.text('Delete file'), findsNothing);
    });

    testWidgets('steps to the next and the previous episode', (tester) async {
      final screens = Screens();
      useScreenSize(tester, 412, 4000);
      await _open(tester, screens, 13);

      expect(find.text('Previous episode'), findsNothing);
      expect(find.text('Next episode'), findsOneWidget);

      await tester.tap(find.text('Next episode'));
      await tester.pumpAndSettle();

      expect(find.text('Season 1, episode 2'), findsNWidgets(2));
      expect(find.text('Previous episode'), findsOneWidget);
      expect(find.text('Next episode'), findsOneWidget);

      await tester.tap(find.text('Previous episode'));
      await tester.pumpAndSettle();

      expect(find.text('Season 1, episode 1'), findsNWidgets(2));
      expect(find.text('Previous episode'), findsNothing);
    });

    testWidgets('the step buttons are 48 dp high and have a spoken name', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final screens = Screens();
      useScreenSize(tester, 412, 4000);
      await _open(tester, screens, 14);

      for (final button in find.byType(OutlinedButton).evaluate()) {
        expect(tester.getSize(find.byWidget(button.widget)).height, 48);
      }
      expect(
        find.bySemanticsLabel(RegExp(r'^Next episode: 3\. ')),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(RegExp(r'^Previous episode: 1\. ')),
        findsOneWidget,
      );
      semantics.dispose();
    });

    testWidgets('shows scene numbering the way the row does', (tester) async {
      final screens = Screens();
      _episode(screens, 13)
        ..['series'] = {
          ...(_episode(screens, 13)['series']! as Map<String, Object?>),
          'useSceneNumbering': true,
        }
        ..['sceneSeasonNumber'] = 2
        ..['sceneEpisodeNumber'] = 5;
      await _open(tester, screens, 13);

      expect(find.text('Season 2, episode 5 as scene'), findsOneWidget);
    });

    testWidgets('the hero uses the episode still when there is one', (
      tester,
    ) async {
      final screens = Screens();
      await _open(tester, screens, 13);

      expect(find.byType(ArtworkThumbnail), findsWidgets);
    });

    for (final (name, theme) in [
      ('light', ArrTheme.light()),
      ('dark', ArrTheme.dark()),
      ('true black', ArrTheme.dark(trueBlack: true)),
    ]) {
      testWidgets('fits 320 dp at 200% text in $name', (tester) async {
        final semantics = tester.ensureSemantics();
        final screens = Screens()..theme = theme;
        _file(screens)
          ..['sceneName'] = 'Show.S01E01.720p.HDTV-GRP'
          ..['indexerFlags'] = 9
          ..['mediaInfo'] = {
            'videoCodec': 'x265',
            'resolution': '1920x1080',
            'videoBitDepth': 10,
            'videoDynamicRangeType': 'HDR10',
            'audioCodec': 'EAC3',
            'audioChannels': 5.1,
            'audioLanguages': 'eng/jpn',
            'subtitles': 'eng/fre',
            'runTime': '0:24:10',
          };
        useScreenSize(tester, narrowWidth);
        await screens.open(
          tester,
          screens.harness.library.detailRoute(episodeRef(14)),
          textScale: largestTextScale,
        );

        expect(tester.takeException(), isNull);
        await expectAccessibleThroughout(tester, bothThemes: false, pages: 250);
        semantics.dispose();
      });
    }
  });
}
