import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lidarr/src/screens/artist_steps.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';
import 'support.dart';

Artist _artist(int id, String sortTitle, {bool monitored = true}) => Artist(
  ref: artistRef(id),
  title: 'T$id',
  sortTitle: sortTitle,
  monitored: monitored,
  state: ItemState.missing,
);

FakeLidarr _server() {
  final server = FakeLidarr();
  final base = {...byId(server.artists, 1)};
  for (final (id, name, sort) in [
    (1, 'Beta', 'beta'),
    (2, 'Alpha Upper', 'Alpha'),
    (3, 'Gamma', 'gamma'),
    (4, 'Alpha Lower', 'alpha'),
  ]) {
    final record = id <= 2 ? byId(server.artists, id) : {...base};
    record
      ..['id'] = id
      ..['artistName'] = name
      ..['sortName'] = sort;
    if (id > 2) server.artists.add(record);
  }
  return server;
}

const _order = [2, 4, 1, 3];

String _name(FakeLidarr server, int id) =>
    '${byId(server.artists, id)['artistName']}';

Future<void> _open(
  WidgetTester tester,
  Screens screens,
  int id, {
  double width = 412,
  double textScale = 1,
  bool cached = true,
}) async {
  useScreenSize(tester, width, 4000);
  if (cached) await screens.harness.library.list();
  await screens.open(
    tester,
    screens.harness.library.detailRoute(artistRef(id)),
    textScale: textScale,
  );
}

void main() {
  group('the neighbours of an artist', () {
    final all = [
      _artist(3, 'b'),
      _artist(1, 'a'),
      _artist(2, 'b'),
      _artist(4, 'c'),
    ];

    test('are the ones before and after it by sort name, then id', () {
      final middle = artistNeighbours(all, artistRef(2));

      expect(middle.previous?.ref, artistRef(1));
      expect(middle.next?.ref, artistRef(3));
      expect(artistNeighbours(all, artistRef(3)).previous?.ref, artistRef(2));
      expect(artistNeighbours(all, artistRef(3)).next?.ref, artistRef(4));
    });

    test('order mixed-case sort names without regard to case', () {
      final mixed = [
        _artist(1, 'b'),
        _artist(2, 'A'),
        _artist(3, 'C'),
        _artist(4, 'a'),
      ];

      expect(artistNeighbours(mixed, artistRef(2)).next?.ref, artistRef(4));
      expect(artistNeighbours(mixed, artistRef(4)).next?.ref, artistRef(1));
      expect(artistNeighbours(mixed, artistRef(1)).next?.ref, artistRef(3));
      expect(artistNeighbours(mixed, artistRef(3)).previous?.ref, artistRef(1));
    });

    test('stop at the first and the last, without wrapping round', () {
      expect(artistNeighbours(all, artistRef(1)).previous, isNull);
      expect(artistNeighbours(all, artistRef(1)).next?.ref, artistRef(2));
      expect(artistNeighbours(all, artistRef(4)).next, isNull);
      expect(artistNeighbours(all, artistRef(4)).previous?.ref, artistRef(3));
    });

    test('are none for an artist the list does not hold, or alone', () {
      expect(artistNeighbours(all, artistRef(9)).previous, isNull);
      expect(artistNeighbours(all, artistRef(9)).next, isNull);
      expect(artistNeighbours(const [], artistRef(1)).next, isNull);
      final alone = artistNeighbours([_artist(1, 'a')], artistRef(1));
      expect(alone.previous, isNull);
      expect(alone.next, isNull);
    });

    test('count unmonitored artists and ignore what is not an artist', () {
      final mixed = <LibraryItem>[
        _artist(1, 'a'),
        _artist(2, 'b', monitored: false),
        Album(
          ref: albumRef(7),
          title: 'Album',
          sortTitle: 'ab',
          monitored: true,
          state: ItemState.missing,
        ),
        _artist(3, 'c'),
      ];

      expect(artistNeighbours(mixed, artistRef(1)).next?.ref, artistRef(2));
      expect(artistNeighbours(mixed, artistRef(3)).previous?.ref, artistRef(2));
    });
  });

  group('the artist page', () {
    testWidgets('steps to the artist before and after it', (tester) async {
      final server = _server();
      final screens = Screens(server: server);
      await _open(tester, screens, _order[1]);

      expect(find.text('Previous artist'), findsOneWidget);
      expect(find.text('Next artist'), findsOneWidget);
      expect(
        find.bySemanticsLabel('Previous artist: ${_name(server, _order[0])}'),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel('Next artist: ${_name(server, _order[2])}'),
        findsOneWidget,
      );
    });

    testWidgets('Next opens the next artist and Previous the previous', (
      tester,
    ) async {
      final server = _server();
      final screens = Screens(server: server);
      await _open(tester, screens, _order[1]);

      await tester.tap(find.text('Next artist'));
      await tester.pumpAndSettle();

      expect(
        find.bySemanticsLabel('Previous artist: ${_name(server, _order[1])}'),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel('Next artist: ${_name(server, _order[3])}'),
        findsOneWidget,
      );
      await screens.back(tester);
      await _open(tester, screens, _order[1]);

      await tester.tap(find.text('Previous artist'));
      await tester.pumpAndSettle();

      expect(find.text('Previous artist'), findsNothing);
      expect(
        find.bySemanticsLabel('Next artist: ${_name(server, _order[1])}'),
        findsOneWidget,
      );
    });

    testWidgets('Back returns to where the user came from', (tester) async {
      final screens = Screens(server: _server());
      await _open(tester, screens, _order[1]);

      await tester.tap(find.text('Next artist'));
      await tester.pumpAndSettle();
      await screens.back(tester);

      expect(find.text('Next artist'), findsNothing);
      expect(find.text('Previous artist'), findsNothing);
    });

    testWidgets('the first has no Previous and the last no Next', (
      tester,
    ) async {
      final screens = Screens(server: _server());
      await _open(tester, screens, _order.first);

      expect(find.text('Previous artist'), findsNothing);
      expect(find.text('Next artist'), findsOneWidget);
      await screens.back(tester);
      await _open(tester, screens, _order.last);

      expect(find.text('Previous artist'), findsOneWidget);
      expect(find.text('Next artist'), findsNothing);
    });

    testWidgets('shows nothing when the library is not saved', (tester) async {
      final screens = Screens(server: _server());
      await _open(tester, screens, _order[1], cached: false);

      expect(find.text('Previous artist'), findsNothing);
      expect(find.text('Next artist'), findsNothing);
    });

    testWidgets('shows nothing for the only artist', (tester) async {
      final server = _server()..artists.removeWhere((a) => a['id'] != 1);
      final screens = Screens(server: server);
      await _open(tester, screens, 1);

      expect(find.text('Previous artist'), findsNothing);
      expect(find.text('Next artist'), findsNothing);
    });

    testWidgets('steps through unmonitored artists too', (tester) async {
      final server = _server();
      byId(server.artists, _order[2])['monitored'] = false;
      final screens = Screens(server: server);
      await _open(tester, screens, _order[1]);

      expect(
        find.bySemanticsLabel('Next artist: ${_name(server, _order[2])}'),
        findsOneWidget,
      );
    });

    testWidgets('a library reordered on the server changes only the next '
        'page', (tester) async {
      final server = _server();
      final screens = Screens(server: server);
      await _open(tester, screens, _order[1]);
      byId(server.artists, 3)['sortName'] = 'alpha0';
      await screens.harness.library.list();

      await tester.tap(find.text('Next artist'));
      await tester.pumpAndSettle();

      expect(
        find.bySemanticsLabel('Previous artist: ${_name(server, 3)}'),
        findsOneWidget,
      );
      expect(find.text('Next artist'), findsNothing);
    });

    testWidgets('asks the server for no list to step', (tester) async {
      final screens = Screens(server: _server());
      await _open(tester, screens, _order[1]);
      final before = screens.server.requests.length;

      await tester.tap(find.text('Next artist'));
      await tester.pumpAndSettle();

      final added = screens.server.requests.skip(before).map((r) => r.path);
      expect(added.where((path) => path == 'api/v1/artist'), isEmpty);
    });

    testWidgets('the buttons are 48 dp and named for TalkBack', (tester) async {
      final semantics = tester.ensureSemantics();
      final server = _server();
      final screens = Screens(server: server);
      await _open(tester, screens, _order[1]);

      for (final word in ['Previous artist', 'Next artist']) {
        final size = tester.getSize(find.widgetWithText(OutlinedButton, word));
        expect(size.height, greaterThanOrEqualTo(48));
        expect(size.width, greaterThanOrEqualTo(48));
      }
      expect(
        tester.getSemantics(
          find.bySemanticsLabel('Next artist: ${_name(server, _order[2])}'),
        ),
        matchesSemantics(
          label: 'Next artist: ${_name(server, _order[2])}',
          isButton: true,
          hasTapAction: true,
        ),
      );
      semantics.dispose();
    });

    for (final (name, theme) in [
      ('light', ArrTheme.light()),
      ('dark', ArrTheme.dark()),
      ('true black', ArrTheme.dark(trueBlack: true)),
    ]) {
      for (final scale in [largestTextScale, 3.0]) {
        testWidgets('fits 320 dp at ${scale * 100}% text in $name', (
          tester,
        ) async {
          final semantics = tester.ensureSemantics();
          final screens = Screens(server: _server())..theme = theme;
          await _open(
            tester,
            screens,
            _order[1],
            width: narrowWidth,
            textScale: scale,
          );

          await scrollTo(tester, find.text('Previous artist'));
          expect(find.text('Previous artist'), findsOneWidget);
          expect(find.text('Next artist'), findsOneWidget);
          expect(tester.takeException(), isNull);
          expectTextFits(find.text('Previous artist'));
          expectTextFits(find.text('Next artist'));
          await expectAccessibleThroughout(
            tester,
            bothThemes: false,
            pages: 250,
          );
          semantics.dispose();
        });
      }
    }
  });
}
