import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:readarr/src/readarr_routes.dart';
import 'package:readarr/src/screens/author_steps.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/testing/text_fits.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';
import 'support.dart';

Author _author(int id, String sortTitle, {bool monitored = true}) => Author(
  ref: authorRef(id),
  title: 'T$id',
  sortTitle: sortTitle,
  monitored: monitored,
  state: ItemState.missing,
);

FakeReadarr _server() {
  final server = FakeReadarr();
  final base = {...byId(server.authors, 1)};
  for (final (id, name, sort) in [
    (1, 'Beta', 'beta'),
    (2, 'Alpha Upper', 'Alpha'),
    (3, 'Gamma', 'gamma'),
    (9, 'Tie Nine', 'tie'),
    (10, 'Tie Ten', 'tie'),
  ]) {
    final record = id <= 2 ? byId(server.authors, id) : {...base};
    record
      ..['id'] = id
      ..['authorName'] = name
      ..['sortName'] = sort;
    if (id > 2) server.authors.add(record);
  }
  return server;
}

const _order = [2, 1, 3, 9, 10];

String _name(FakeReadarr server, int id) =>
    '${byId(server.authors, id)['authorName']}';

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
  await screens.open(tester, itemRoute(authorRef(id)), textScale: textScale);
}

void main() {
  group('the neighbours of an author', () {
    final all = [
      _author(3, 'b'),
      _author(1, 'a'),
      _author(2, 'b'),
      _author(4, 'c'),
    ];

    test('are the ones before and after it by sort name, then list place', () {
      final middle = authorNeighbours(all, authorRef(2));

      expect(middle.previous?.ref, authorRef(3));
      expect(middle.next?.ref, authorRef(4));
      expect(authorNeighbours(all, authorRef(3)).previous?.ref, authorRef(1));
      expect(authorNeighbours(all, authorRef(3)).next?.ref, authorRef(2));
    });

    test('break a tie as the library list does, not by id as text', () {
      final tied = [_author(9, 't'), _author(10, 't'), _author(11, 't')];

      expect(authorNeighbours(tied, authorRef(9)).previous, isNull);
      expect(authorNeighbours(tied, authorRef(9)).next?.ref, authorRef(10));
      expect(authorNeighbours(tied, authorRef(10)).next?.ref, authorRef(11));
      expect(
        authorNeighbours(tied, authorRef(11)).previous?.ref,
        authorRef(10),
      );
      final reversed = [_author(10, 't'), _author(9, 't')];
      expect(authorNeighbours(reversed, authorRef(10)).next?.ref, authorRef(9));
      expect(
        authorNeighbours(reversed, authorRef(9)).previous?.ref,
        authorRef(10),
      );
    });

    test('order mixed-case sort names without regard to case', () {
      final mixed = [
        _author(1, 'b'),
        _author(2, 'A'),
        _author(3, 'C'),
        _author(4, 'a'),
      ];

      expect(authorNeighbours(mixed, authorRef(2)).next?.ref, authorRef(4));
      expect(authorNeighbours(mixed, authorRef(4)).next?.ref, authorRef(1));
      expect(authorNeighbours(mixed, authorRef(1)).next?.ref, authorRef(3));
      expect(authorNeighbours(mixed, authorRef(3)).previous?.ref, authorRef(1));
    });

    test('stop at the first and the last, without wrapping round', () {
      expect(authorNeighbours(all, authorRef(1)).previous, isNull);
      expect(authorNeighbours(all, authorRef(1)).next?.ref, authorRef(3));
      expect(authorNeighbours(all, authorRef(4)).next, isNull);
      expect(authorNeighbours(all, authorRef(4)).previous?.ref, authorRef(2));
    });

    test('are none for an author the list does not hold, or alone', () {
      expect(authorNeighbours(all, authorRef(9)).previous, isNull);
      expect(authorNeighbours(all, authorRef(9)).next, isNull);
      expect(authorNeighbours(const [], authorRef(1)).next, isNull);
      final alone = authorNeighbours([_author(1, 'a')], authorRef(1));
      expect(alone.previous, isNull);
      expect(alone.next, isNull);
    });

    test('count unmonitored authors and ignore what is not an author', () {
      final mixed = <LibraryItem>[
        _author(1, 'a'),
        _author(2, 'b', monitored: false),
        Book(
          ref: bookRef(7),
          title: 'Book',
          sortTitle: 'ab',
          monitored: true,
          state: ItemState.missing,
        ),
        _author(3, 'c'),
      ];

      expect(authorNeighbours(mixed, authorRef(1)).next?.ref, authorRef(2));
      expect(authorNeighbours(mixed, authorRef(3)).previous?.ref, authorRef(2));
    });
  });

  group('the author page', () {
    testWidgets('steps to the author before and after it', (tester) async {
      final server = _server();
      final screens = Screens(server: server);
      await _open(tester, screens, _order[1]);

      expect(find.text('Previous author'), findsOneWidget);
      expect(find.text('Next author'), findsOneWidget);
      expect(
        find.bySemanticsLabel('Previous author: ${_name(server, _order[0])}'),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel('Next author: ${_name(server, _order[2])}'),
        findsOneWidget,
      );
    });

    testWidgets('Next opens the next author and Previous the previous', (
      tester,
    ) async {
      final server = _server();
      final screens = Screens(server: server);
      await _open(tester, screens, _order[1]);

      await tester.tap(find.text('Next author'));
      await tester.pumpAndSettle();

      expect(
        find.bySemanticsLabel('Previous author: ${_name(server, _order[1])}'),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel('Next author: ${_name(server, _order[3])}'),
        findsOneWidget,
      );
      await screens.back(tester);
      await _open(tester, screens, _order[1]);

      await tester.tap(find.text('Previous author'));
      await tester.pumpAndSettle();

      expect(find.text('Previous author'), findsNothing);
      expect(
        find.bySemanticsLabel('Next author: ${_name(server, _order[1])}'),
        findsOneWidget,
      );
    });

    testWidgets('an author tied on sort name steps by the list order', (
      tester,
    ) async {
      final server = _server();
      final screens = Screens(server: server);
      await _open(tester, screens, 9);

      expect(
        find.bySemanticsLabel('Previous author: ${_name(server, 3)}'),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel('Next author: ${_name(server, 10)}'),
        findsOneWidget,
      );
      await screens.back(tester);
      await _open(tester, screens, 10);

      expect(
        find.bySemanticsLabel('Previous author: ${_name(server, 9)}'),
        findsOneWidget,
      );
      expect(find.text('Next author'), findsNothing);
    });

    testWidgets('Back returns to where the user came from', (tester) async {
      final screens = Screens(server: _server());
      await _open(tester, screens, _order[1]);

      await tester.tap(find.text('Next author'));
      await tester.pumpAndSettle();
      await screens.back(tester);

      expect(find.text('Next author'), findsNothing);
      expect(find.text('Previous author'), findsNothing);
    });

    testWidgets('the first has no Previous and the last no Next', (
      tester,
    ) async {
      final screens = Screens(server: _server());
      await _open(tester, screens, _order.first);

      expect(find.text('Previous author'), findsNothing);
      expect(find.text('Next author'), findsOneWidget);
      await screens.back(tester);
      await _open(tester, screens, _order.last);

      expect(find.text('Previous author'), findsOneWidget);
      expect(find.text('Next author'), findsNothing);
    });

    testWidgets('shows nothing when the library is not saved', (tester) async {
      final screens = Screens(server: _server());
      await _open(tester, screens, _order[1], cached: false);

      expect(find.text('Previous author'), findsNothing);
      expect(find.text('Next author'), findsNothing);
    });

    testWidgets('shows nothing for the only author', (tester) async {
      final server = _server()..authors.removeWhere((a) => a['id'] != 1);
      final screens = Screens(server: server);
      await _open(tester, screens, 1);

      expect(find.text('Previous author'), findsNothing);
      expect(find.text('Next author'), findsNothing);
    });

    testWidgets('steps through unmonitored authors too', (tester) async {
      final server = _server();
      byId(server.authors, _order[2])['monitored'] = false;
      final screens = Screens(server: server);
      await _open(tester, screens, _order[1]);

      expect(
        find.bySemanticsLabel('Next author: ${_name(server, _order[2])}'),
        findsOneWidget,
      );
    });

    testWidgets('a library reordered on the server changes only the next '
        'page', (tester) async {
      final server = _server();
      final screens = Screens(server: server);
      await _open(tester, screens, _order[1]);
      byId(server.authors, 3)['sortName'] = 'alpha0';
      await screens.harness.library.list();

      await tester.tap(find.text('Next author'));
      await tester.pumpAndSettle();

      expect(
        find.bySemanticsLabel('Previous author: ${_name(server, 2)}'),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel('Next author: ${_name(server, 1)}'),
        findsOneWidget,
      );
    });

    testWidgets('asks the server for no list to step', (tester) async {
      final screens = Screens(server: _server());
      await _open(tester, screens, _order[1]);
      final before = screens.server.requests.length;

      await tester.tap(find.text('Next author'));
      await tester.pumpAndSettle();

      final added = screens.server.requests.skip(before).map((r) => r.path);
      expect(added.where((path) => path == 'api/v1/author'), isEmpty);
    });

    testWidgets('the buttons are 48 dp and named for TalkBack', (tester) async {
      final semantics = tester.ensureSemantics();
      final server = _server();
      final screens = Screens(server: server);
      await _open(tester, screens, _order[1]);

      for (final word in ['Previous author', 'Next author']) {
        final size = tester.getSize(find.widgetWithText(OutlinedButton, word));
        expect(size.height, greaterThanOrEqualTo(48));
        expect(size.width, greaterThanOrEqualTo(48));
      }
      expect(
        tester.getSemantics(
          find.bySemanticsLabel('Next author: ${_name(server, _order[2])}'),
        ),
        matchesSemantics(
          label: 'Next author: ${_name(server, _order[2])}',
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

          await scrollTo(tester, find.text('Previous author'));

          expect(find.text('Previous author'), findsOneWidget);
          expect(find.text('Next author'), findsOneWidget);
          expect(tester.takeException(), isNull);
          expectTextFits(find.text('Previous author'));
          expectTextFits(find.text('Next author'));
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
