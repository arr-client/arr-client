import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';

import 'support.dart';

const _sorts = [
  WantedSort.title,
  WantedSort.inCinemas,
  WantedSort.digitalRelease,
  WantedSort.physicalRelease,
];

final _cinemas = DateTime.utc(2019, 1, 10, 12);
final _digital = DateTime.utc(2019, 3, 20, 12);
final _physical = DateTime.utc(2019, 5, 30, 12);

Future<WantedHarness> _start(
  WidgetTester tester, {
  Size size = const Size(400, 800),
  required List<Movie Function(WantedHarness)> movies,
  DisplayPreferences display = const DisplayPreferences(),
  double textScale = 1,
  bool trueBlack = false,
}) async {
  final wanted = await WantedHarness.start(tester, size: size);
  wanted.server('Films')
    ..controlled = true
    ..sorts = _sorts
    ..monitorable = const {MediaKind.movie}
    ..missing = [
      [for (final movie in movies) movie(wanted)],
    ];
  await wanted.pump(
    tester,
    display: display,
    textScale: textScale,
    trueBlack: trueBlack,
  );
  return wanted;
}

Movie Function(WantedHarness) _film({
  DateTime? inCinemas,
  DateTime? digital,
  DateTime? physical,
  ItemState state = ItemState.missing,
  String title = 'Alien',
}) =>
    (wanted) => wanted.movie(
      'Films',
      1,
      title: title,
      state: state,
      inCinemas: inCinemas,
      digitalRelease: digital,
      physicalRelease: physical,
    );

Future<void> _sortBy(WidgetTester tester, String option) async {
  await tester.tap(find.textContaining('Sort:'));
  await tester.pumpAndSettle();
  await tester.tap(find.text(option).last);
  await tester.pumpAndSettle();
}

String _spoken(WidgetTester tester, Finder finder) =>
    tester.getSemantics(finder).label;

void main() {
  group('a wanted movie row', () {
    testWidgets('shows the digital release first when sorted by title', (
      tester,
    ) async {
      final wanted = await _start(
        tester,
        movies: [
          _film(inCinemas: _cinemas, digital: _digital, physical: _physical),
        ],
      );

      expect(find.text('Digital release: 20 Mar 2019'), findsOneWidget);
      expect(find.textContaining('In cinemas'), findsNothing);
      expect(find.textContaining('Physical release'), findsNothing);
      await wanted.stop(tester);
    });

    testWidgets('falls back to physical and then to cinemas', (tester) async {
      final wanted = await _start(
        tester,
        movies: [_film(inCinemas: _cinemas, physical: _physical)],
      );
      expect(find.text('Physical release: 30 May 2019'), findsOneWidget);
      await wanted.stop(tester);
    });

    testWidgets('falls back to cinemas when it is the only date', (
      tester,
    ) async {
      final wanted = await _start(tester, movies: [_film(inCinemas: _cinemas)]);
      expect(find.text('In cinemas: 10 Jan 2019'), findsOneWidget);
      await wanted.stop(tester);
    });

    for (final (option, shown) in [
      ('In cinemas, newest first', 'In cinemas: 10 Jan 2019'),
      ('Digital release, newest first', 'Digital release: 20 Mar 2019'),
      ('Physical release, newest first', 'Physical release: 30 May 2019'),
    ]) {
      testWidgets('shows the date it is sorted by: $option', (tester) async {
        final wanted = await _start(
          tester,
          movies: [
            _film(inCinemas: _cinemas, digital: _digital, physical: _physical),
          ],
        );
        await _sortBy(tester, option);

        expect(find.text(shown), findsOneWidget);
        await wanted.stop(tester);
      });
    }

    testWidgets('shows the earliest relevant date when the sorted one is '
        'unknown', (tester) async {
      final wanted = await _start(
        tester,
        movies: [_film(inCinemas: _cinemas, physical: _physical)],
      );
      await _sortBy(tester, 'Digital release, newest first');

      expect(find.text('Physical release: 30 May 2019'), findsOneWidget);
      await wanted.stop(tester);
    });

    testWidgets('shows no date when none is known or one is the placeholder '
        'year', (tester) async {
      final wanted = await _start(
        tester,
        movies: [_film(digital: DateTime.utc(1), inCinemas: DateTime.utc(1))],
      );

      expect(find.textContaining('release'), findsNothing);
      expect(find.textContaining('In cinemas'), findsNothing);
      expect(find.textContaining('0001'), findsNothing);
      expect(find.textContaining('1/1'), findsNothing);
      await wanted.stop(tester);
    });

    testWidgets('says that a date is upcoming and keeps the unreleased '
        'state', (tester) async {
      final wanted = await _start(
        tester,
        movies: [
          _film(
            digital: DateTime.utc(2099, 3, 20, 12),
            state: ItemState.unreleased,
          ),
        ],
      );

      expect(
        find.text('Upcoming Digital release: 20 Mar 2099'),
        findsOneWidget,
      );
      expect(find.text('Unreleased'), findsOneWidget);
      await wanted.stop(tester);
    });

    testWidgets('names the kind and the day aloud', (tester) async {
      final semantics = tester.ensureSemantics();
      final wanted = await _start(
        tester,
        movies: [_film(digital: _digital, physical: _physical)],
      );

      final past = _spoken(tester, find.text('Digital release: 20 Mar 2019'));
      expect(past, contains('Digital release'));
      expect(past, contains('March 20, 2019'));
      semantics.dispose();
      await wanted.stop(tester);
    });

    testWidgets('names an upcoming kind and day aloud', (tester) async {
      final semantics = tester.ensureSemantics();
      final wanted = await _start(
        tester,
        movies: [_film(digital: DateTime.utc(2099, 3, 20, 12))],
      );
      final future = _spoken(
        tester,
        find.text('Upcoming Digital release: 20 Mar 2099'),
      );
      expect(future, contains('Upcoming Digital release'));
      expect(future, contains('March 20, 2099'));
      semantics.dispose();
      await wanted.stop(tester);
    });

    testWidgets('uses the relative days when they are on', (tester) async {
      final tomorrow = DateTime.now().add(const Duration(days: 1));
      final wanted = await _start(
        tester,
        movies: [
          _film(
            digital: DateTime.utc(
              tomorrow.year,
              tomorrow.month,
              tomorrow.day,
              12,
            ),
            state: ItemState.unreleased,
          ),
        ],
      );

      expect(find.text('Upcoming Digital release: Tomorrow'), findsOneWidget);
      await wanted.stop(tester);
    });

    for (final trueBlack in [false, true]) {
      testWidgets('fits 320 dp at 200% text and is accessible'
          '${trueBlack ? ' in true black' : ''}', (tester) async {
        final semantics = tester.ensureSemantics();
        final wanted = await _start(
          tester,
          size: const Size(320, 640),
          textScale: 2,
          trueBlack: trueBlack,
          movies: [
            _film(
              title: 'A very long film title that has to wrap onto lines',
              digital: _digital,
              physical: _physical,
            ),
          ],
        );

        expect(tester.takeException(), isNull);
        await expectAccessibleThroughout(tester);
        semantics.dispose();
        await wanted.stop(tester);
      });
    }
  });
}
