import 'dart:convert';

import 'package:core/core.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seerr/src/screens/discover_controller.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/testing/text_fits.dart';

import '../contract/support.dart';
import 'support.dart';

const _longOverview =
    'A long synopsis that keeps going across many words so that it needs '
    'more than two lines on a narrow phone at any text size, and ends with '
    'the sentence that must never be read in the row.';

const _empty = {'page': 1, 'totalPages': 1, 'results': <Object?>[]};

String _day(String iso) =>
    DateFormat.yMMMd('en_US').format(DateTime.parse(iso));

Override _on(DateTime day) =>
    discoverClockProvider.overrideWithValue(() => day);

String _text(Map<String, Object?> entry, String key) => entry[key]! as String;

Map<String, Object?> _entry(Map<String, Object?> page, int index) =>
    (page['results']! as List<Object?>)[index]! as Map<String, Object?>;

Map<int, String> _genreNames(String name, [Product product = Product.seerr]) =>
    {
      for (final genre in jsonDecode(fixture(name, product)) as List<Object?>)
        (genre! as Map<String, Object?>)['id']! as int:
            (genre as Map<String, Object?>)['name']! as String,
    };

HeldServer _upcoming({
  Product product = Product.seerr,
  String list = 'discover_movies_upcoming',
  String path = 'discover/movies/upcoming',
  Map<String, Object?>? answer,
}) => HeldServer(product: product)
  ..set('GET api/v1/auth/me', ok(fixture('auth_me_member', product)))
  ..set('GET api/v1/user/2/quota', ok(fixture('quota_used', product)))
  ..set('GET api/v1/discover/trending', json(_empty))
  ..set('GET api/v1/$path', json(answer ?? recorded(list, product)))
  ..set('GET api/v1/genres/movie', ok(fixture('genres_movie', product)))
  ..set('GET api/v1/genres/tv', ok(fixture('genres_tv', product)));

Future<void> _open(
  WidgetTester tester,
  HeldServer server, {
  String chip = 'Upcoming movies',
  DateTime? now,
  Size size = const Size(400, 2000),
  double textScale = 1,
  Brightness brightness = Brightness.light,
  bool trueBlack = false,
  bool followsPlatform = false,
  DisplayPreferences? display,
}) async {
  await openSeerr(
    tester,
    server,
    size: size,
    textScale: textScale,
    brightness: brightness,
    trueBlack: trueBlack,
    followsPlatform: followsPlatform,
    display: display,
    overrides: [_on(now ?? DateTime(2026, 12, 10, 15))],
  );
  await tester.ensureVisible(find.text(chip));
  await tapOn(tester, find.text(chip));
}

Map<String, Object?> _with(
  Map<String, Object?> page,
  int index,
  Map<String, Object?> changes,
) {
  final results = [...(page['results']! as List<Object?>)];
  results[index] = {...(results[index]! as Map<String, Object?>), ...changes};
  return {...page, 'results': results};
}

void main() {
  group('Upcoming movies rows', () {
    final page = recorded('discover_movies_upcoming');
    final first = _entry(page, 0);
    final second = _entry(page, 1);
    final names = _genreNames('genres_movie');

    testWidgets('show the date, how far away it is, the synopsis and genres', (
      tester,
    ) async {
      await _open(tester, _upcoming());

      expect(
        find.text('${_day(_text(first, 'releaseDate'))}, in 6 days'),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.calendar_today_outlined), findsWidgets);
      expect(find.text(_text(first, 'overview')), findsWidgets);
      final ids = first['genreIds']! as List<Object?>;
      expect(find.text('${names[ids[0]]}, ${names[ids[1]]}'), findsOneWidget);
    });

    testWidgets('keep the order the server gave', (tester) async {
      await _open(tester, _upcoming());
      final top = tester.getTopLeft(find.text(_text(first, 'title'))).dy;
      final below = tester.getTopLeft(find.text(_text(second, 'title'))).dy;
      expect(top, lessThan(below));
    });

    testWidgets('say today', (tester) async {
      await _open(tester, _upcoming(), now: DateTime(2026, 12, 16, 23, 30));
      expect(
        find.text('${_day(_text(first, 'releaseDate'))}, today'),
        findsOneWidget,
      );
    });

    testWidgets('say tomorrow', (tester) async {
      await _open(tester, _upcoming(), now: DateTime(2026, 12, 15, 0, 5));
      expect(
        find.text('${_day(_text(first, 'releaseDate'))}, tomorrow'),
        findsOneWidget,
      );
    });

    testWidgets('show only the date of a title that is already out', (
      tester,
    ) async {
      await _open(tester, _upcoming(), now: DateTime(2027, 1, 5));
      expect(find.text(_day(_text(first, 'releaseDate'))), findsOneWidget);
      expect(find.textContaining(', in '), findsNothing);
      expect(find.textContaining('tomorrow'), findsNothing);
    });

    testWidgets('keep the date of the right row', (tester) async {
      await _open(tester, _upcoming());
      final row = find.ancestor(
        of: find.text(_text(second, 'title')),
        matching: find.byType(MergeSemantics),
      );
      expect(
        find.descendant(
          of: row.first,
          matching: find.textContaining(_day(_text(second, 'releaseDate'))),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: row.first,
          matching: find.textContaining(_day(_text(first, 'releaseDate'))),
        ),
        findsNothing,
      );
    });

    testWidgets('read the name, the date and the state aloud', (tester) async {
      final semantics = tester.ensureSemantics();
      await _open(tester, _upcoming());
      final label = tester.getSemantics(find.text(_text(first, 'title'))).label;
      final name = label.indexOf(_text(first, 'title'));
      final date = label.indexOf(_day(_text(first, 'releaseDate')));
      final state = label.indexOf('Not available');
      expect(name, greaterThanOrEqualTo(0));
      expect(date, greaterThan(name));
      expect(state, greaterThan(date));
      semantics.dispose();
    });

    testWidgets('hide the lines a title has no value for', (tester) async {
      final bare = _with(page, 0, {'releaseDate': '', 'overview': ''});
      await _open(tester, _upcoming(answer: bare));
      expect(find.text(_day(_text(first, 'releaseDate'))), findsNothing);
      expect(find.text(_text(first, 'overview')), findsNothing);
      expect(find.text(_text(first, 'title')), findsOneWidget);
      expect(
        find.textContaining(_day(_text(second, 'releaseDate'))),
        findsOneWidget,
      );
    });

    testWidgets('skip a genre the list does not name', (tester) async {
      final ids = first['genreIds']! as List<Object?>;
      final odd = _with(page, 0, {
        'genreIds': [999999, ids[1]],
      });
      await _open(tester, _upcoming(answer: odd));
      expect(find.text('${names[ids[1]]}'), findsOneWidget);
    });

    testWidgets('read the genres once and not for each row', (tester) async {
      final server = _upcoming();
      await _open(tester, server);
      await tester.tap(find.byTooltip('Refresh'));
      await settle(tester);
      expect(server.reads('genres/movie'), hasLength(1));
      expect(server.reads('genres/tv'), isEmpty);
    });

    testWidgets('are shown without genres when the genres cannot be read', (
      tester,
    ) async {
      final server = _upcoming()
        ..set('GET api/v1/genres/movie', answered(500, '{}'));
      await _open(tester, server);
      expect(find.text(_text(first, 'title')), findsOneWidget);
      expect(
        find.text('${_day(_text(first, 'releaseDate'))}, in 6 days'),
        findsOneWidget,
      );
      expect(find.text(_text(first, 'overview')), findsWidgets);
      expect(find.textContaining('redacted-24'), findsNothing);
      expect(find.textContaining('could not'), findsNothing);
    });

    testWidgets('keep the request state chip', (tester) async {
      final info = {
        'id': 4,
        'status': 2,
        'status4k': 1,
        'requests': [
          {'id': 1, 'status': 1, 'is4k': false},
        ],
      };
      final server = _upcoming(answer: _with(page, 0, {'mediaInfo': info}))
        ..set(
          'GET api/v1/movie/${first['id']}',
          json({...first, 'mediaInfo': info}),
        );
      await _open(tester, server);
      expect(find.text('Waiting for approval'), findsOneWidget);
      expect(find.byIcon(Icons.calendar_today_outlined), findsWidgets);
    });
  });

  group('Upcoming movies row rating', () {
    final page = recorded('discover_movies_upcoming');
    final name = _text(_entry(page, 0), 'title');
    final star = String.fromCharCode(Icons.star.codePoint);

    Map<String, Object?> voted(Map<String, Object?> vote) =>
        _with(page, 0, vote);

    Finder facts() => find.textContaining('out of 10', findRichText: true);

    testWidgets('is added to the facts with a star', (tester) async {
      await _open(
        tester,
        _upcoming(answer: voted({'voteAverage': 8.14, 'voteCount': 90})),
      );
      final line = tester
          .widget<RichText>(facts())
          .text
          .toPlainText(includeSemanticsLabels: false);
      expect(line, contains(star));
      expect(line, endsWith(' 8.1'));
    });

    testWidgets('is said in words to a screen reader', (tester) async {
      final handle = tester.ensureSemantics();
      await _open(
        tester,
        _upcoming(answer: voted({'voteAverage': 8.14, 'voteCount': 90})),
      );
      final label = tester.getSemantics(find.text(name)).label;
      expect(label, contains('8.1 out of 10'));
      expect(label, isNot(contains(star)));
      expect(label, contains('Movie · 2026 ·'));
      handle.dispose();
    });

    testWidgets('is left out when there is no vote', (tester) async {
      final handle = tester.ensureSemantics();
      await _open(tester, _upcoming());
      expect(facts(), findsNothing);
      expect(
        tester.getSemantics(find.text(name)).label,
        isNot(contains('out of 10')),
      );
      handle.dispose();
    });

    testWidgets('is left out when nobody voted', (tester) async {
      await _open(
        tester,
        _upcoming(answer: voted({'voteAverage': 8.1, 'voteCount': 0})),
      );
      expect(facts(), findsNothing);
    });

    testWidgets('is left out for an average of zero', (tester) async {
      await _open(
        tester,
        _upcoming(answer: voted({'voteAverage': 0, 'voteCount': 40})),
      );
      expect(facts(), findsNothing);
    });

    for (final (label, brightness, black) in [
      ('light', Brightness.light, false),
      ('dark', Brightness.dark, false),
      ('true black', Brightness.dark, true),
    ]) {
      for (final scale in [1.0, 2.0, 3.0]) {
        testWidgets('fits 320 dp at ${scale * 100}% text, $label', (
          tester,
        ) async {
          await _open(
            tester,
            _upcoming(answer: voted({'voteAverage': 8.14, 'voteCount': 90})),
            size: const Size(320, 3000),
            textScale: scale,
            brightness: brightness,
            trueBlack: black,
          );
          expect(tester.takeException(), isNull);
          expectCaptionFits(facts());
          expect(tester.getRect(facts()).right, lessThanOrEqualTo(320));
        });
      }
    }
  });

  group('Upcoming series rows', () {
    final page = recorded('discover_tv_upcoming');
    final first = _entry(page, 0);
    final second = _entry(page, 1);

    testWidgets('use the first air date and hide a missing synopsis', (
      tester,
    ) async {
      final server = _upcoming(
        list: 'discover_tv_upcoming',
        path: 'discover/tv/upcoming',
      );
      await _open(tester, server, chip: 'Upcoming series');
      expect(
        find.text('${_day(_text(first, 'firstAirDate'))}, in 15 days'),
        findsOneWidget,
      );
      expect(find.text(_day(_text(second, 'firstAirDate'))), findsOneWidget);
      expect(find.text(_text(first, 'overview')), findsWidgets);
      expect(server.reads('genres/tv'), hasLength(1));
      final names = _genreNames('genres_tv');
      final ids = first['genreIds']! as List<Object?>;
      expect(find.text('${names[ids[0]]}, ${names[ids[1]]}'), findsOneWidget);
    });
  });

  group('rows from older servers', () {
    testWidgets('Jellyseerr decodes the same', (tester) async {
      final page = recorded('discover_movies_upcoming', Product.jellyseerr);
      final first = _entry(page, 0);
      final server = _upcoming(product: Product.jellyseerr);
      await _open(tester, server, size: const Size(400, 640));
      expect(
        find.text('${_day(_text(first, 'releaseDate'))}, in 5 days'),
        findsWidgets,
      );
      expect(find.text(_text(first, 'overview')), findsWidgets);
    });

    testWidgets('Jellyseerr series use the first air date', (tester) async {
      final page = recorded('discover_tv_upcoming', Product.jellyseerr);
      final first = _entry(page, 0);
      final server = _upcoming(
        product: Product.jellyseerr,
        list: 'discover_tv_upcoming',
        path: 'discover/tv/upcoming',
      );
      await _open(
        tester,
        server,
        chip: 'Upcoming series',
        size: const Size(400, 640),
      );
      expect(
        find.text('${_day(_text(first, 'firstAirDate'))}, in 5 days'),
        findsOneWidget,
      );
    });

    testWidgets('Overseerr rows decode the same', (tester) async {
      final page = recorded('discover_movies_genre', Product.overseerr);
      final first = _entry(page, 0);
      final server = _upcoming(product: Product.overseerr, answer: page)
        ..set('GET api/v1/discover/trending', json(page));
      await openSeerr(
        tester,
        server,
        size: const Size(400, 640),
        overrides: [_on(DateTime(2026, 12, 10))],
      );
      expect(find.text(_day(_text(first, 'releaseDate'))), findsOneWidget);
      expect(find.text(_text(first, 'overview')), findsWidgets);
    });

    testWidgets('Overseerr series rows use the first air date', (tester) async {
      final page = recorded('discover_tv_genre', Product.overseerr);
      final first = _entry(page, 0);
      final server = _upcoming(product: Product.overseerr, answer: page)
        ..set('GET api/v1/discover/trending', json(page));
      await openSeerr(
        tester,
        server,
        size: const Size(400, 640),
        overrides: [_on(DateTime(2026, 12, 10))],
      );
      expect(find.text(_day(_text(first, 'firstAirDate'))), findsOneWidget);
    });
  });

  group('how far away', () {
    final first = _entry(recorded('discover_movies_upcoming'), 0);
    final release = DateTime.parse(_text(first, 'releaseDate'));

    for (final (days, words) in [
      (0, 'today'),
      (1, 'tomorrow'),
      (2, 'in 2 days'),
      (89, 'in 89 days'),
      (90, 'in 3 months'),
      (729, 'in 24 months'),
      (730, 'in 2 years'),
    ]) {
      testWidgets('says "$words" $days days before the release', (
        tester,
      ) async {
        final now = DateTime(
          release.year,
          release.month,
          release.day - days,
          9,
        );
        await _open(tester, _upcoming(), now: now);
        expect(
          find.text('${_day(_text(first, 'releaseDate'))}, $words'),
          findsOneWidget,
        );
      });
    }

    testWidgets('shows the date alone when relative dates are off', (
      tester,
    ) async {
      await _open(
        tester,
        _upcoming(),
        display: const DisplayPreferences(relativeDates: false),
      );
      expect(find.text(_day(_text(first, 'releaseDate'))), findsOneWidget);
      expect(find.textContaining(', in '), findsNothing);
      expect(find.textContaining('today'), findsNothing);
      expect(find.textContaining('tomorrow'), findsNothing);
    });
  });

  group('genres after a failed read', () {
    final page = recorded('discover_movies_upcoming');
    final first = _entry(page, 0);
    final names = _genreNames('genres_movie');
    final ids = first['genreIds']! as List<Object?>;

    testWidgets('are read again on the next refresh', (tester) async {
      final server = _upcoming(
        answer: _with(page, 0, {
          'genreIds': [999999, ids[0], ids[1]],
        }),
      )..set('GET api/v1/genres/movie', answered(500, '{}'));
      await _open(tester, server);
      expect(server.reads('genres/movie'), hasLength(1));
      expect(find.textContaining(names[ids[0]]!), findsNothing);

      server.set('GET api/v1/genres/movie', ok(fixture('genres_movie')));
      await tester.tap(find.byTooltip('Refresh'));
      await settle(tester);
      expect(server.reads('genres/movie'), hasLength(2));
      expect(find.text('${names[ids[0]]}, ${names[ids[1]]}'), findsOneWidget);

      await tester.tap(find.byTooltip('Refresh'));
      await settle(tester);
      expect(server.reads('genres/movie'), hasLength(2));
    });
  });

  group('rows stay lazy', () {
    testWidgets('only the rows on screen are built', (tester) async {
      final page = recorded('discover_movies_upcoming', Product.jellyseerr);
      final results = page['results']! as List<Object?>;
      final last = results.last! as Map<String, Object?>;
      await _open(
        tester,
        _upcoming(product: Product.jellyseerr),
        size: const Size(400, 640),
      );
      expect(find.text(_text(last, 'title')), findsNothing);
    });
  });

  group('layout', () {
    final base = recorded('discover_movies_upcoming');
    final long = _with(base, 0, {'overview': _longOverview});
    final title = _text(_entry(base, 0), 'title');

    for (final scale in [1.0, 2.0, 3.0]) {
      final percent = (scale * 100).round();

      testWidgets('fits at 320 dp and $percent% text', (tester) async {
        await _open(
          tester,
          _upcoming(answer: long),
          size: const Size(320, 640),
          textScale: scale,
        );
        expect(tester.takeException(), isNull);
        expect(find.text(title), findsOneWidget);
        final synopsis = find.textContaining('A long synopsis');
        final paragraph = tester.renderObject<RenderParagraph>(synopsis.first);
        expect(paragraph.maxLines, 2);
        expect(paragraph.didExceedMaxLines, isTrue);
        expectTextFits(find.text(title));
        expectTextFits(synopsis);
        expectTextFits(find.textContaining(', in 6 days'));
      });

      testWidgets('is accessible in three themes at $percent% text', (
        tester,
      ) async {
        await _open(
          tester,
          _upcoming(answer: long),
          size: const Size(320, 640),
          textScale: scale,
          followsPlatform: true,
        );
        await expectAccessible(tester);
      });
    }

    for (final (label, black) in [('dark', false), ('true black', true)]) {
      testWidgets('rows are drawn on a truly dark page in $label', (
        tester,
      ) async {
        await _open(
          tester,
          _upcoming(answer: long),
          size: const Size(320, 640),
          brightness: Brightness.dark,
          trueBlack: black,
        );
        final page = Theme.of(tester.element(find.byType(Scaffold).first));
        expect(page.brightness, Brightness.dark);
        final luminance = page.colorScheme.surface.computeLuminance();
        expect(black ? luminance == 0 : luminance < 0.05, isTrue);
        expect(find.text(title), findsOneWidget);
        expectTextFits(find.text(title));
      });
    }
  });
}
