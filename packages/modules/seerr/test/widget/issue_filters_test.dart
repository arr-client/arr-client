import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/text_fits.dart';

import '../contract/support.dart';
import 'support.dart';

class _Server extends FakeSeerr {
  _Server({this.bits = Bits.admin, this.counts = true});

  final int bits;

  final bool counts;

  @override
  Answer decide(ServiceRequest request) {
    if (request.method != HttpMethod.get ||
        on.containsKey('GET ${request.path}')) {
      return super.decide(request);
    }
    switch (request.path) {
      case 'api/v1/auth/me':
        return json({...recorded('auth_me_member'), 'permissions': bits});
      case 'api/v1/issue/count':
        return counts
            ? ok(fixture('issue_count'))
            : answered(500, '{"message":"x"}');
      case 'api/v1/issue':
        final filter = request.query['filter']!.single;
        if (request.query['take']!.single == '1') {
          return ok(
            fixture(
              filter == 'open'
                  ? 'issues_member_open_one'
                  : 'issues_member_resolved_one',
            ),
          );
        }
        if (bits & (Bits.admin | Bits.viewIssues) == 0) {
          return ok(fixture('issues_member_open'));
        }
        return ok(
          fixture(switch (filter) {
            'open' => 'issues_open',
            'resolved' => 'issues_resolved',
            _ => 'issues_changed',
          }),
        );
      case 'api/v1/tv/1396':
        return ok(fixture('tv'));
    }
    return super.decide(request);
  }

  List<String> get filters => [
    for (final read in reads('issue'))
      if (read.query['take']!.single != '1') read.query['filter']!.single,
  ];
}

Finder _chip(String label) => find.widgetWithText(ChoiceChip, label);

bool _selected(WidgetTester tester, String label) =>
    tester.widget<ChoiceChip>(_chip(label)).selected;

Future<GoRouter> _open(
  WidgetTester tester,
  FakeSeerr server, {
  Size size = const Size(400, 2000),
  double textScale = 1,
  Brightness brightness = Brightness.light,
  bool trueBlack = false,
}) => openSeerr(
  tester,
  server,
  at: 'seerr/issues',
  size: size,
  textScale: textScale,
  brightness: brightness,
  trueBlack: trueBlack,
);

Future<void> _choose(WidgetTester tester, String label) async {
  await tester.ensureVisible(_chip(label));
  await tapOn(tester, _chip(label));
}

Finder _inRow(IconData icon) =>
    find.descendant(of: find.byType(ListView), matching: find.byIcon(icon));

void main() {
  group('issue filters', () {
    testWidgets('open on the open ones with the counts of the server', (
      tester,
    ) async {
      final server = _Server();

      await _open(tester, server);

      expect(server.filters, ['open']);
      expect(_selected(tester, 'Open: 4'), isTrue);
      expect(_selected(tester, 'Resolved: 1'), isFalse);
      expect(_selected(tester, 'All: 5'), isFalse);
      expect(server.reads('issue/count'), hasLength(1));
      expect(
        find.text(
          'This account sees only the issues it reported, and the numbers count only those.',
        ),
        findsNothing,
      );
    });

    testWidgets('opened from the open count, show the open ones again', (
      tester,
    ) async {
      final server = _Server();
      final router = await _open(tester, server);
      await _choose(tester, 'Resolved: 1');
      expect(_selected(tester, 'Resolved: 1'), isTrue);

      unawaited(router.push<void>('/instances/i1/seerr/issues?state=open'));
      await tester.pumpAndSettle();

      expect(_selected(tester, 'Open: 4'), isTrue);
      expect(_selected(tester, 'Resolved: 1'), isFalse);
    });

    testWidgets('name open and resolved with a word, an icon and a tone', (
      tester,
    ) async {
      await _open(tester, _Server());

      for (final (label, icon) in [
        ('Open: 4', Icons.error_outline),
        ('Resolved: 1', Icons.check_circle),
        ('All: 5', Icons.list_alt),
      ]) {
        expect(
          find.descendant(of: _chip(label), matching: find.byIcon(icon)),
          findsOneWidget,
          reason: label,
        );
      }
      final open = tester.widget<ChoiceChip>(_chip('Open: 4'));
      final resolved = tester.widget<ChoiceChip>(_chip('Resolved: 1'));
      expect(open.selectedColor, isNotNull);
      expect(resolved.selectedColor, isNotNull);
      expect(open.selectedColor, isNot(resolved.selectedColor));
    });

    testWidgets('show an open row with its word and where it is', (
      tester,
    ) async {
      await _open(tester, _Server());

      expect(find.text('Season 1, episode 2'), findsOneWidget);
      expect(find.text('Season 1, episode 1'), findsOneWidget);
      expect(find.text('Season 1'), findsOneWidget);
      expect(find.text('Season 3, episode 4'), findsOneWidget);
      expect(inList('Open'), findsNWidgets(4));
      expect(inList('Resolved'), findsNothing);
      expect(_inRow(Icons.error_outline), findsNWidgets(4));
    });

    testWidgets('ask for the resolved ones and show them as done', (
      tester,
    ) async {
      final server = _Server();
      await _open(tester, server);

      await _choose(tester, 'Resolved: 1');

      expect(server.filters.last, 'resolved');
      expect(_selected(tester, 'Resolved: 1'), isTrue);
      expect(inList('Resolved'), findsOneWidget);
      expect(_inRow(Icons.check_circle), findsOneWidget);
      expect(inList('Open'), findsNothing);
      expect(find.textContaining('Season'), findsNothing);
    });

    testWidgets('ask for all of them', (tester) async {
      final server = _Server();
      await _open(tester, server);

      await _choose(tester, 'All: 5');

      expect(server.filters.last, 'all');
      expect(inList('Open'), findsNWidgets(4));
      expect(inList('Resolved'), findsOneWidget);
    });

    testWidgets('ask for the order of the last change only when chosen', (
      tester,
    ) async {
      final server = _Server();
      await _open(tester, server);
      expect(server.reads('issue').first.query.containsKey('sort'), isFalse);

      await tester.ensureVisible(find.textContaining('Sort: '));
      await tapOn(tester, find.textContaining('Sort: '));
      expect(find.text('Added, newest first'), findsOneWidget);
      expect(find.text('Added, oldest first'), findsNothing);
      await tapOn(tester, find.text('Changed, newest first'));

      expect(server.reads('issue').last.query['sort'], ['modified']);
      expect(find.text('Sort: Changed, newest first'), findsOneWidget);
    });

    testWidgets('read the counts again with the list', (tester) async {
      final server = _Server();
      await _open(tester, server);

      await tapOn(tester, find.byIcon(Icons.refresh));

      expect(server.reads('issue/count'), hasLength(2));
    });

    testWidgets('keep the chips and the list when the counts fail', (
      tester,
    ) async {
      final server = _Server(counts: false);

      await _open(tester, server);

      expect(_selected(tester, 'Open'), isTrue);
      expect(_chip('Resolved'), findsOneWidget);
      expect(_chip('All'), findsOneWidget);
      expect(inList('Open'), findsWidgets);
    });

    testWidgets('say when none is open or none is resolved', (tester) async {
      final server = _Server()
        ..set('GET api/v1/issue', ok(fixture('issues_member_resolved_one')));

      await _open(tester, server);
      expect(find.text('There are no open issues.'), findsOneWidget);

      await _choose(tester, 'Resolved: 1');
      expect(find.text('There are no resolved issues.'), findsOneWidget);

      await _choose(tester, 'All: 5');
      expect(
        find.text('There are no issues. See what is popular.'),
        findsOneWidget,
      );
    });

    testWidgets('count only their own for an account that sees its own', (
      tester,
    ) async {
      final server = _Server(bits: Bits.createIssues | Bits.request);

      await _open(tester, server);

      expect(server.reads('issue/count'), isEmpty);
      final open =
          (recorded('issues_member_open_one')['pageInfo']!
                  as Map<String, Object?>)['results']
              as int;
      final server2 = recorded('issue_count_member')['open']! as int;
      expect(open, lessThan(server2));
      expect(_chip('Open: $open'), findsOneWidget);
      expect(_chip('Resolved: 0'), findsOneWidget);
      expect(_chip('All: $open'), findsOneWidget);
      expect(_chip('Open: $server2'), findsNothing);
      expect(
        find.text(
          'This account sees only the issues it reported, and the numbers count only those.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('use the one count read for an account that sees all', (
      tester,
    ) async {
      final server = _Server(bits: Bits.viewIssues | Bits.request);

      await _open(tester, server);

      expect(server.reads('issue/count'), hasLength(1));
      expect(_chip('Open: 4'), findsOneWidget);
      expect(
        find.text(
          'This account sees only the issues it reported, and the numbers count only those.',
        ),
        findsNothing,
      );
    });

    testWidgets('are not offered to an account that may not see issues', (
      tester,
    ) async {
      final server = _Server(bits: Bits.request);

      await _open(tester, server);

      expect(find.byType(ChoiceChip), findsNothing);
      expect(server.reads('issue'), isEmpty);
      expect(server.reads('issue/count'), isEmpty);
      expect(find.text('Your account may not see issues.'), findsOneWidget);
    });

    for (final (brightness, trueBlack) in [
      (Brightness.light, false),
      (Brightness.dark, false),
      (Brightness.dark, true),
    ]) {
      for (final scale in [1.0, 2.0, 3.0]) {
        testWidgets(
          'fit 320 dp at $scale times text, $brightness${trueBlack ? ' true black' : ''}',
          (tester) async {
            await _open(
              tester,
              _Server(),
              size: const Size(320, 640),
              textScale: scale,
              brightness: brightness,
              trueBlack: trueBlack,
            );

            expect(tester.takeException(), isNull);
            for (final label in ['Open: 4', 'Resolved: 1', 'All: 5']) {
              await tester.ensureVisible(_chip(label));
              expect(_chip(label), findsOneWidget);
            }
            await _choose(tester, 'Resolved: 1');
            expect(tester.takeException(), isNull);
            await tester.ensureVisible(find.textContaining('Sort: '));
            await tapOn(tester, find.textContaining('Sort: '));
            expect(find.text('Changed, newest first'), findsOneWidget);
            expect(tester.takeException(), isNull);
          },
        );
      }
    }

    testWidgets('show the whole of each chip and row at large text', (
      tester,
    ) async {
      await _open(tester, _Server(), size: const Size(320, 2000), textScale: 3);

      expectChipLabelsFit(['Open: 4', 'Resolved: 1', 'All: 5']);
      expectTextFits(find.text('Season 1, episode 2'));
      expectTextFits(inList('Open').first);
    });
  });
}
