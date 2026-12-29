import 'dart:async';
import 'dart:ui' show CheckedState, Tristate;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seerr/src/screens/title_facts.dart';
import 'package:ui/testing/text_fits.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';
import 'support.dart';

const _series = 'seerr/titles/series/1100';
const _asking = 'request?is4k=false';
const _asking4k = 'request?is4k=true';

final _today = DateTime(2026, 12, 29);

typedef _Spec = (int number, int? episodes, Object? airDate);

const List<_Spec> _five = [
  (1, 10, '2019-03-04'),
  (2, 12, '2020-05-06'),
  (3, 8, '2022-09-12'),
  (4, 9, '2024-01-15'),
  (5, 6, '2027-03-10'),
];

Map<String, Object?> _season(_Spec spec) {
  final template =
      (recorded('tv')['seasons']! as List<Object?>)[1]! as Map<String, Object?>;
  final (number, episodes, airDate) = spec;
  return {
    ...template,
    'seasonNumber': number,
    'episodeCount': episodes,
    'airDate': airDate,
  }..removeWhere((key, _) => key == 'episodeCount' && episodes == null);
}

HeldServer _server({
  List<_Spec> seasons = _five,
  Map<String, Object?>? mediaInfo,
  Map<String, Object?> settings = const {},
  bool overseerr = false,
  String me = 'auth_me_member',
}) => HeldServer()
  ..set('GET api/v1/auth/me', ok(fixture(me)))
  ..set(
    'GET api/v1/tv/1100',
    json({
      ...recorded('tv'),
      'name': 'A series',
      'mediaInfo': mediaInfo,
      'seasons': [for (final spec in seasons) _season(spec)],
    }),
  )
  ..set(
    'GET api/v1/settings/public',
    json(
      {...publicSettings(), ...settings}
        ..removeWhere((key, _) => overseerr && key == 'enableSpecialEpisodes'),
    ),
  )
  ..set('POST api/v1/request', answered(201, fixture('request_created_tv')));

Map<String, Object?> _media({
  List<int> requested = const [],
  List<int> available = const [],
  bool is4k = false,
}) => {
  'id': 10,
  'status': 4,
  'status4k': 1,
  'seasons': [
    for (final number in available)
      {
        'seasonNumber': number,
        'status': is4k ? 1 : 5,
        'status4k': is4k ? 5 : 1,
      },
  ],
  'requests': [
    if (requested.isNotEmpty)
      {
        'id': 7,
        'status': 1,
        'is4k': is4k,
        'seasons': [
          for (final number in requested) {'seasonNumber': number},
        ],
      },
  ],
};

Future<void> _open(
  WidgetTester tester,
  HeldServer server, {
  Size size = const Size(400, 3000),
  double textScale = 1,
  Brightness brightness = Brightness.light,
  bool trueBlack = false,
  DateTime? now,
  bool is4k = false,
  Widget Function(Widget child)? wrap,
}) async {
  await openSeerr(
    tester,
    server,
    at: '$_series/${is4k ? _asking4k : _asking}',
    size: size,
    textScale: textScale,
    brightness: brightness,
    trueBlack: trueBlack,
    overrides: [titleClockProvider.overrideWithValue(() => now ?? _today)],
    wrap: wrap ?? (child) => child,
  );
}

Finder _row(int number) => find.byKey(ValueKey(number));

Finder _chip(String label) => find.widgetWithText(ChoiceChip, label);

bool? _ticked(WidgetTester tester, int number) =>
    tester.widget<CheckboxListTile>(_row(number)).value;

bool _rowEnabled(WidgetTester tester, int number) =>
    tester.widget<CheckboxListTile>(_row(number)).onChanged != null;

bool _chipSelected(WidgetTester tester, String label) =>
    tester.widget<ChoiceChip>(_chip(label)).selected;

List<int> _chosen(WidgetTester tester, List<int> numbers) => [
  for (final number in numbers)
    if (_ticked(tester, number) ?? false) number,
];

Finder _subtitle(int number) =>
    find.descendant(of: _row(number), matching: find.byType(Text)).at(1);

String _facts(WidgetTester tester, int number) {
  final texts = find
      .descendant(of: _row(number), matching: find.byType(Text))
      .evaluate()
      .map((element) => (element.widget as Text).data)
      .whereType<String>()
      .toList();
  return texts.length > 1 ? texts[1] : '';
}

class _Words extends DefaultMaterialLocalizations {
  const _Words();

  @override
  String formatYear(DateTime date) => 'Y${date.year}';

  @override
  String formatMonthYear(DateTime date) => 'M${date.month}/${date.year}';
}

class _WordsDelegate extends LocalizationsDelegate<MaterialLocalizations> {
  const _WordsDelegate();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<MaterialLocalizations> load(Locale locale) async => const _Words();

  @override
  bool shouldReload(_WordsDelegate old) => false;
}

Widget _inWords(Widget child) => Builder(
  builder: (context) => Localizations.override(
    context: context,
    delegates: const [_WordsDelegate()],
    child: child,
  ),
);

Widget _rtl(Widget child) =>
    Directionality(textDirection: TextDirection.rtl, child: child);

Future<void> _tapAt(WidgetTester tester, Offset at) async {
  await tester.tapAt(at);
  await settle(tester);
}

void main() {
  group('the rows say when each season aired', () {
    testWidgets('an open season shows its year and its episodes', (
      tester,
    ) async {
      await _open(tester, _server());

      expect(find.text('2019 · 10 episodes'), findsOneWidget);
      expect(find.text('2020 · 12 episodes'), findsOneWidget);
      expect(find.text('2022 · 8 episodes'), findsOneWidget);
      expect(find.text('2024 · 9 episodes'), findsOneWidget);
    });

    testWidgets('a season that has not aired says Airs and the month', (
      tester,
    ) async {
      await _open(tester, _server());

      expect(find.text('Airs March 2027 · 6 episodes'), findsOneWidget);
      expect(find.textContaining('2027 ·'), findsOneWidget);
    });

    testWidgets('a season airing today shows its year, tomorrow says Airs', (
      tester,
    ) async {
      await _open(
        tester,
        _server(
          seasons: const [
            (1, 10, '2026-12-29'),
            (2, 10, '2026-12-30'),
            (3, 10, '2026-12-28'),
          ],
        ),
      );

      expect(_facts(tester, 1), '2026 · 10 episodes');
      expect(_facts(tester, 2), 'Airs December 2026 · 10 episodes');
      expect(_facts(tester, 3), '2026 · 10 episodes');
    });

    testWidgets('the year and the month come from the platform words', (
      tester,
    ) async {
      await _open(tester, _server(), wrap: _inWords);

      expect(_facts(tester, 3), 'Y2022 · 8 episodes');
      expect(_facts(tester, 5), 'Airs M3/2027 · 6 episodes');
    });

    for (final unknown in <Object?>[
      null,
      '',
      'soon',
      '2024',
      20240115,
      '2024-13-45',
    ]) {
      testWidgets('an unknown air date ($unknown) shows nothing, not null', (
        tester,
      ) async {
        await _open(
          tester,
          _server(seasons: [(1, 10, unknown), (2, 12, '2020-05-06')]),
        );

        expect(_facts(tester, 1), '10 episodes');
        expect(_facts(tester, 2), '2020 · 12 episodes');
        expect(find.textContaining('null'), findsNothing);
        expect(find.textContaining('Airs'), findsNothing);
      });
    }

    testWidgets('a season without an episode count still shows its year', (
      tester,
    ) async {
      final server = _server();
      final wire = recorded('tv');
      final seasons = [for (final spec in _five) _season(spec)];
      seasons[2].remove('episodeCount');
      server.set(
        'GET api/v1/tv/1100',
        json({...wire, 'mediaInfo': null, 'seasons': seasons}),
      );
      await _open(tester, server);

      expect(_facts(tester, 3), '2022');
    });

    testWidgets('requested and available seasons keep their words', (
      tester,
    ) async {
      await _open(
        tester,
        _server(
          mediaInfo: _media(requested: [1, 2], available: [3]),
        ),
      );

      expect(_facts(tester, 1), '10 episodes · Requested');
      expect(_facts(tester, 2), '12 episodes · Requested');
      expect(_facts(tester, 3), '8 episodes · Available');
      expect(_facts(tester, 4), '2024 · 9 episodes');
    });
  });

  group('the quick choices', () {
    testWidgets('Newest season ticks only the highest open season', (
      tester,
    ) async {
      await _open(tester, _server());
      expect(filledEnabled(tester, 'Choose seasons'), isFalse);

      await tapOn(tester, _chip('Newest season'));

      expect(_chosen(tester, [1, 2, 3, 4, 5]), [5]);
      expect(filledButton('Request 1 season'), findsOneWidget);
      expect(_chipSelected(tester, 'Newest season'), isTrue);
      expect(_chipSelected(tester, 'All seasons'), isFalse);
    });

    testWidgets('Newest season skips seasons that are requested', (
      tester,
    ) async {
      await _open(
        tester,
        _server(
          mediaInfo: _media(requested: [5], available: [4]),
        ),
      );

      await tapOn(tester, _chip('Newest season'));

      expect(_chosen(tester, [1, 2, 3, 4, 5]), [3]);
    });

    testWidgets('Newest season replaces what was ticked and toggles off', (
      tester,
    ) async {
      await _open(tester, _server());
      await tapOn(tester, find.text('Season 1'));
      await tapOn(tester, find.text('Season 2'));
      expect(_chipSelected(tester, 'Newest season'), isFalse);

      await tapOn(tester, _chip('Newest season'));
      expect(_chosen(tester, [1, 2, 3, 4, 5]), [5]);

      await tapOn(tester, find.text('Season 4'));
      expect(_chosen(tester, [1, 2, 3, 4, 5]), [4, 5]);
      expect(_chipSelected(tester, 'Newest season'), isFalse);

      await tapOn(tester, find.text('Season 4'));
      expect(_chipSelected(tester, 'Newest season'), isTrue);
      await tapOn(tester, _chip('Newest season'));
      expect(_chosen(tester, [1, 2, 3, 4, 5]), isEmpty);
      expect(filledEnabled(tester, 'Choose seasons'), isFalse);
    });

    testWidgets('All seasons ticks every open season and toggles off', (
      tester,
    ) async {
      await _open(tester, _server(mediaInfo: _media(requested: [1, 2])));

      await tapOn(tester, _chip('All seasons'));

      expect(_chosen(tester, [1, 2, 3, 4, 5]), [3, 4, 5]);
      expect(_ticked(tester, 1), isFalse);
      expect(_ticked(tester, 2), isFalse);
      expect(filledButton('Request 3 seasons'), findsOneWidget);
      expect(_chipSelected(tester, 'All seasons'), isTrue);
      expect(_chipSelected(tester, 'Newest season'), isFalse);

      await tapOn(tester, _chip('All seasons'));
      expect(_chosen(tester, [1, 2, 3, 4, 5]), isEmpty);
      expect(filledEnabled(tester, 'Choose seasons'), isFalse);
    });

    testWidgets('specials stay out of All seasons and of Newest season', (
      tester,
    ) async {
      await _open(
        tester,
        _server(
          seasons: const [(0, 4, '2018-01-01'), (1, 10, '2019-03-04')],
          overseerr: true,
        ),
      );
      expect(_chip('All seasons'), findsNothing);

      await _open(
        tester,
        _server(
          seasons: const [
            (0, 4, '2018-01-01'),
            (1, 10, '2019-03-04'),
            (2, 10, '2020-03-04'),
          ],
          overseerr: true,
        ),
      );
      await tapOn(tester, _chip('All seasons'));
      expect(_chosen(tester, [0, 1, 2]), [1, 2]);
      await tapOn(tester, _chip('Newest season'));
      expect(_chosen(tester, [0, 1, 2]), [2]);
    });

    testWidgets('All seasons after one row ticks every open season', (
      tester,
    ) async {
      await _open(tester, _server());
      await tapOn(tester, find.text('Season 2'));
      expect(_chipSelected(tester, 'All seasons'), isFalse);

      await tapOn(tester, _chip('All seasons'));
      expect(_chosen(tester, [1, 2, 3, 4, 5]), [1, 2, 3, 4, 5]);
      expect(filledButton('Request 5 seasons'), findsOneWidget);
      expect(_chipSelected(tester, 'All seasons'), isTrue);

      await tapOn(tester, _chip('All seasons'));
      expect(_chosen(tester, [1, 2, 3, 4, 5]), isEmpty);
      expect(_chipSelected(tester, 'All seasons'), isFalse);
    });

    testWidgets('on the 4K screen the 4K state decides what is open', (
      tester,
    ) async {
      final media = _media(requested: [3], available: [1, 2], is4k: true);
      final server = _server(
        mediaInfo: media,
        me: 'auth_me_admin',
        settings: const {'series4kEnabled': true},
      );
      await _open(tester, server, is4k: true);

      expect(_rowEnabled(tester, 1), isFalse);
      expect(_rowEnabled(tester, 2), isFalse);
      expect(_rowEnabled(tester, 3), isFalse);
      expect(_facts(tester, 1), '10 episodes · Available');
      expect(_facts(tester, 3), '8 episodes · Requested');
      await tapOn(tester, _chip('Newest season'));
      expect(_chosen(tester, [1, 2, 3, 4, 5]), [5]);
      await tapOn(tester, _chip('All seasons'));
      expect(_chosen(tester, [1, 2, 3, 4, 5]), [4, 5]);
      expect(filledButton('Request 2 seasons'), findsOneWidget);

      await tapOn(tester, filledButton('Request 2 seasons'));

      expect(sent(server.writes.single), {
        'mediaType': 'tv',
        'mediaId': 1100,
        'is4k': true,
        'seasons': [4, 5],
      });
    });

    testWidgets('the standard screen is not held back by the 4K state', (
      tester,
    ) async {
      final media = _media(requested: [3], available: [1, 2], is4k: true);
      await _open(tester, _server(mediaInfo: media));

      for (final number in [1, 2, 3, 4, 5]) {
        expect(_rowEnabled(tester, number), isTrue, reason: 'season $number');
      }
      await tapOn(tester, _chip('All seasons'));
      expect(_chosen(tester, [1, 2, 3, 4, 5]), [1, 2, 3, 4, 5]);
    });

    testWidgets('a show with one season has no quick choices', (tester) async {
      await _open(tester, _server(seasons: const [(1, 10, '2019-03-04')]));

      expect(find.byType(ChoiceChip), findsNothing);
      expect(find.text('Season 1'), findsOneWidget);
    });

    testWidgets('a show with one season left has no quick choices', (
      tester,
    ) async {
      await _open(tester, _server(mediaInfo: _media(requested: [1, 2, 3, 4])));

      expect(find.byType(ChoiceChip), findsNothing);
      expect(find.text('Season 5'), findsOneWidget);
    });

    testWidgets('a server that takes all seasons together has none', (
      tester,
    ) async {
      await _open(
        tester,
        _server(settings: const {'partialRequestsEnabled': false}),
      );

      expect(find.byType(ChoiceChip), findsNothing);
      expect(
        find.text(
          'This server takes requests for all remaining seasons '
          'together.',
        ),
        findsOneWidget,
      );
    });
  });

  group('what is sent', () {
    testWidgets('exactly the seasons chosen, in the same body as before', (
      tester,
    ) async {
      final server = _server();
      await _open(tester, server);
      await tapOn(tester, find.text('Season 2'));
      await tapOn(tester, find.text('Season 4'));
      expect(filledButton('Request 2 seasons'), findsOneWidget);

      await tapOn(tester, filledButton('Request 2 seasons'));

      expect(sent(server.writes.single), {
        'mediaType': 'tv',
        'mediaId': 1100,
        'is4k': false,
        'seasons': [2, 4],
      });
    });

    testWidgets('Newest season sends only that season', (tester) async {
      final server = _server();
      await _open(tester, server);
      await tapOn(tester, _chip('Newest season'));

      await tapOn(tester, filledButton('Request 1 season'));

      expect(sent(server.writes.single), {
        'mediaType': 'tv',
        'mediaId': 1100,
        'is4k': false,
        'seasons': [5],
      });
    });

    testWidgets('All seasons never sends a season that is already asked for', (
      tester,
    ) async {
      final server = _server(
        mediaInfo: _media(requested: [1], available: [2]),
      );
      await _open(tester, server);
      await tapOn(tester, _chip('All seasons'));

      await tapOn(tester, filledButton('Request 3 seasons'));

      expect(sent(server.writes.single)['seasons'], [3, 4, 5]);
    });

    testWidgets('a season asked for meanwhile is dropped from the send', (
      tester,
    ) async {
      final server = _server();
      await _open(tester, server);
      await tapOn(tester, find.text('Season 3'));
      await tapOn(tester, find.text('Season 4'));
      expect(filledButton('Request 2 seasons'), findsOneWidget);

      server.set(
        'GET api/v1/tv/1100',
        json({
          ...recorded('tv'),
          'name': 'A series',
          'mediaInfo': _media(requested: [3]),
          'seasons': [for (final spec in _five) _season(spec)],
        }),
      );
      await tapOn(tester, find.byIcon(Icons.refresh));

      expect(_ticked(tester, 3), isFalse);
      expect(_ticked(tester, 4), isTrue);
      expect(filledButton('Request 1 season'), findsOneWidget);
      await tapOn(tester, filledButton('Request 1 season'));
      expect(sent(server.writes.single)['seasons'], [4]);
    });

    testWidgets('a requested or available season cannot be ticked', (
      tester,
    ) async {
      final server = _server(
        mediaInfo: _media(requested: [1], available: [2]),
      );
      await _open(tester, server);

      expect(_rowEnabled(tester, 1), isFalse);
      expect(_rowEnabled(tester, 2), isFalse);
      expect(_rowEnabled(tester, 3), isTrue);
      await tapOn(tester, find.text('Season 1'));
      await tapOn(tester, find.text('Season 2'));

      expect(_ticked(tester, 1), isFalse);
      expect(_ticked(tester, 2), isFalse);
      expect(filledEnabled(tester, 'Choose seasons'), isFalse);
      expect(server.writes, isEmpty);
    });

    testWidgets('the button is off until a season is chosen and counts', (
      tester,
    ) async {
      await _open(tester, _server());
      expect(filledEnabled(tester, 'Choose seasons'), isFalse);

      await tapOn(tester, find.text('Season 3'));
      expect(filledEnabled(tester, 'Request 1 season'), isTrue);
      await tapOn(tester, find.text('Season 1'));
      expect(filledEnabled(tester, 'Request 2 seasons'), isTrue);
      await tapOn(tester, find.text('Season 3'));
      await tapOn(tester, find.text('Season 1'));
      expect(filledEnabled(tester, 'Choose seasons'), isFalse);
    });

    testWidgets('a second tap while sending sends nothing more', (
      tester,
    ) async {
      final server = _server();
      final held = Completer<void>();
      server.held['POST api/v1/request'] = held;
      await _open(tester, server);
      await tapOn(tester, _chip('Newest season'));

      await tester.tap(filledButton('Request 1 season'));
      await tester.pump();
      expect(find.text('Sending request'), findsOneWidget);
      expect(
        tester.widget<FilledButton>(filledButton('Sending request')).onPressed,
        isNull,
      );
      await tester.tap(filledButton('Sending request'), warnIfMissed: false);
      await tester.pump();
      expect(server.writes, hasLength(1));

      held.complete();
      await settle(tester);
      expect(server.writes, hasLength(1));
    });
  });

  group('for a screen reader', () {
    testWidgets('a row reads season, year, episodes and its state', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _open(tester, _server());

      final node = tester.getSemantics(_row(3));
      expect(node.label, 'Season 3\n2022 · 8 episodes');
      var flags = node.getSemanticsData().flagsCollection;
      expect(flags.isChecked, CheckedState.isFalse);
      expect(flags.isEnabled, Tristate.isTrue);

      await tapOn(tester, find.text('Season 3'));
      flags = tester.getSemantics(_row(3)).getSemanticsData().flagsCollection;
      expect(flags.isChecked, CheckedState.isTrue);
      handle.dispose();
    });

    testWidgets('a season that is asked for reads as off', (tester) async {
      final handle = tester.ensureSemantics();
      await _open(tester, _server(mediaInfo: _media(requested: [1])));

      final node = tester.getSemantics(_row(1));
      expect(node.label, 'Season 1\n10 episodes · Requested');
      final flags = node.getSemanticsData().flagsCollection;
      expect(flags.isChecked, CheckedState.isFalse);
      expect(flags.isEnabled, Tristate.isFalse);
      handle.dispose();
    });

    testWidgets('the quick choices say whether they are selected', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _open(tester, _server());

      Tristate selected(String label) => tester
          .getSemantics(_chip(label))
          .getSemanticsData()
          .flagsCollection
          .isSelected;
      expect(selected('Newest season'), Tristate.isFalse);
      expect(selected('All seasons'), Tristate.isFalse);
      await tapOn(tester, _chip('Newest season'));
      expect(selected('Newest season'), Tristate.isTrue);
      expect(selected('All seasons'), Tristate.isFalse);
      handle.dispose();
    });

    testWidgets('the heading comes first, then the choices, then the rows', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _open(tester, _server(), size: const Size(800, 3000));

      final heading = tester.getSemantics(find.text('Seasons'));
      expect(heading.getSemanticsData().flagsCollection.isHeader, isTrue);
      final tops = [
        tester.getTopLeft(find.text('Seasons')).dy,
        tester.getTopLeft(_chip('Newest season')).dy,
        tester.getTopLeft(_row(1)).dy,
        tester.getTopLeft(_row(2)).dy,
        tester.getTopLeft(_row(5)).dy,
        tester.getTopLeft(filledButton('Choose seasons')).dy,
      ];
      expect([...tops]..sort(), tops);
      expect(
        tester.getTopLeft(_chip('Newest season')).dx,
        lessThan(tester.getTopLeft(_chip('All seasons')).dx),
      );
      handle.dispose();
    });
  });

  group('the targets are 48 dp', () {
    testWidgets('every row and quick choice, drawn and tapped', (tester) async {
      final handle = tester.ensureSemantics();
      await _open(tester, _server(mediaInfo: _media(requested: [1])));

      for (final finder in [
        _chip('Newest season'),
        _chip('All seasons'),
        for (final number in [1, 2, 3, 4, 5]) _row(number),
      ]) {
        final size = tester.getSize(finder);
        expect(size.height, greaterThanOrEqualTo(48));
        expect(size.width, greaterThanOrEqualTo(48));
        final node = tester.getSemantics(finder);
        expect(node.rect.height, greaterThanOrEqualTo(48));
        expect(node.rect.width, greaterThanOrEqualTo(48));
      }
      for (final label in ['Newest season', 'All seasons']) {
        final box = tester.getRect(_chip(label));
        await _tapAt(tester, box.topCenter + const Offset(0, 1));
        expect(_chipSelected(tester, label), isTrue, reason: 'top of $label');
        await _tapAt(tester, box.bottomCenter - const Offset(0, 1));
        expect(_chipSelected(tester, label), isFalse, reason: 'low $label');
      }
      for (final number in [2, 3]) {
        final box = tester.getRect(_row(number));
        await _tapAt(tester, box.topCenter + const Offset(0, 1));
        expect(_ticked(tester, number), isTrue, reason: 'top of $number');
        await _tapAt(tester, box.bottomCenter - const Offset(0, 1));
        expect(_ticked(tester, number), isFalse, reason: 'low $number');
      }
      handle.dispose();
    });
  });

  group('a row with nothing under its name', () {
    testWidgets('is still 48 dp, drawn, spoken and tapped', (tester) async {
      final handle = tester.ensureSemantics();
      await _open(
        tester,
        _server(
          seasons: const [
            (1, null, null),
            (2, null, null),
            (3, 8, '2022-09-12'),
          ],
        ),
      );

      expect(
        find.descendant(of: _row(1), matching: find.byType(Text)),
        findsOneWidget,
      );
      for (final number in [1, 2]) {
        final size = tester.getSize(_row(number));
        expect(size.height, greaterThanOrEqualTo(48));
        expect(size.width, greaterThanOrEqualTo(48));
        final node = tester.getSemantics(_row(number));
        expect(node.rect.height, greaterThanOrEqualTo(48));
        expect(node.label, 'Season $number');
        final box = tester.getRect(_row(number));
        await _tapAt(tester, box.topCenter + const Offset(0, 1));
        expect(_ticked(tester, number), isTrue, reason: 'top of $number');
        await _tapAt(tester, box.bottomCenter - const Offset(0, 1));
        expect(_ticked(tester, number), isFalse, reason: 'low $number');
      }
      handle.dispose();
    });
  });

  group('large text and dark themes at 320 dp', () {
    testWidgets('the platform scale really reaches the rows', (tester) async {
      await _open(tester, _server(), size: const Size(320, 9000));
      final plain = tester.getSize(find.text('Season 3')).height;
      final subtitle = tester.getSize(_subtitle(3)).height;

      await _open(tester, _server(), size: const Size(320, 9000), textScale: 3);

      expect(
        MediaQuery.textScalerOf(tester.element(_row(3))).scale(10),
        closeTo(30, 0.001),
      );
      expect(
        tester.getSize(find.text('Season 3')).height,
        greaterThan(plain * 2.5),
      );
      expect(tester.getSize(_subtitle(3)).height, greaterThan(subtitle * 2.5));
    });

    for (final (name, brightness, trueBlack) in [
      ('light', Brightness.light, false),
      ('dark', Brightness.dark, false),
      ('true black', Brightness.dark, true),
    ]) {
      for (var step = 0; step <= 8; step++) {
        final scale = 1 + step * 0.25;
        testWidgets('the season block holds at text $scale, $name', (
          tester,
        ) async {
          await _open(
            tester,
            _server(mediaInfo: _media(requested: [1])),
            size: const Size(320, 9000),
            textScale: scale,
            brightness: brightness,
            trueBlack: trueBlack,
          );

          expect(tester.takeException(), isNull);
          for (final label in ['Newest season', 'All seasons']) {
            expectTextFits(find.text(label));
            final paragraph =
                find
                        .descendant(
                          of: find.text(label),
                          matching: find.byType(RichText),
                        )
                        .evaluate()
                        .single
                        .renderObject!
                    as RenderParagraph;
            expect(paragraph.didExceedMaxLines, isFalse, reason: label);
            expect(paragraph.maxLines, isNull, reason: label);
            expect(paragraph.overflow, isNot(TextOverflow.ellipsis));
            expect(
              tester.getRect(_chip(label)).right,
              lessThanOrEqualTo(320 - 16 + 0.5),
            );
          }
          for (final number in [1, 2, 3, 4, 5]) {
            final texts = find.descendant(
              of: _row(number),
              matching: find.byType(Text),
            );
            expect(texts, findsNWidgets(2));
            for (final text in texts.evaluate()) {
              final finder = find.byWidget(text.widget);
              expectTextFits(finder);
              final paragraph =
                  find
                          .descendant(
                            of: finder,
                            matching: find.byType(RichText),
                          )
                          .evaluate()
                          .single
                          .renderObject!
                      as RenderParagraph;
              expect(paragraph.didExceedMaxLines, isFalse);
              expect(paragraph.maxLines, isNull);
              expect(paragraph.overflow, isNot(TextOverflow.ellipsis));
            }
            expect(tester.getSize(_row(number)).width, lessThanOrEqualTo(320));
          }
          expect(_facts(tester, 5), 'Airs March 2027 · 6 episodes');
          expectTextFits(find.byType(FilledButton));
        });
      }
    }
  });

  group('across the width of the page', () {
    for (final width in [360.0, 600.0, 1000.0, 1200.0]) {
      testWidgets('the season block sits on the page margins at $width', (
        tester,
      ) async {
        await _open(tester, _server(), size: Size(width, 3000));

        final margin = contentMargin(width);
        for (final finder in [
          _row(1),
          _row(5),
          _chip('Newest season'),
          filledButton('Choose seasons'),
        ]) {
          expect(tester.getTopLeft(finder).dx, closeTo(margin, 0.5));
        }
        expect(tester.getTopRight(_row(1)).dx, closeTo(width - margin, 0.5));
        expect(
          tester.getTopRight(filledButton('Choose seasons')).dx,
          closeTo(width - margin, 0.5),
        );
      });
    }
  });

  group('right to left', () {
    testWidgets('the choices start on the right and the boxes lead there', (
      tester,
    ) async {
      await _open(tester, _server(), size: const Size(800, 3000), wrap: _rtl);

      expect(
        tester.getTopRight(_chip('Newest season')).dx,
        greaterThan(tester.getTopRight(_chip('All seasons')).dx),
      );
      expect(
        tester.getTopRight(_chip('Newest season')).dx,
        closeTo(800 - contentMargin(800), 0.5),
      );
      final row = tester.getRect(_row(3));
      final box = tester.getRect(
        find.descendant(of: _row(3), matching: find.byType(Checkbox)),
      );
      expect(box.center.dx, greaterThan(row.center.dx));
      final title = tester.getRect(find.text('Season 3'));
      expect(title.right, lessThan(box.left));
      expect(tester.takeException(), isNull);
    });

    testWidgets('the same rows read the same way', (tester) async {
      await _open(tester, _server(), wrap: _rtl);

      expect(_facts(tester, 3), '2022 · 8 episodes');
      await tapOn(tester, _chip('Newest season'));
      expect(_chosen(tester, [1, 2, 3, 4, 5]), [5]);
    });
  });
}
