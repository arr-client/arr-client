import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../contract/support.dart';
import 'support.dart';

const _emptyTitles = {'page': 1, 'totalPages': 1, 'results': <Object?>[]};

class _Server extends HeldServer {
  _Server({this.member = false, this.failing = false});

  final bool member;

  bool failing;

  @override
  Answer decide(ServiceRequest request) {
    if (request.method == HttpMethod.get) {
      switch (request.path) {
        case 'api/v1/auth/me':
          if (member && on['GET api/v1/auth/me'] == null) {
            return json(recorded('auth_me_member'));
          }
        case 'api/v1/request':
          if (on['GET api/v1/request'] == null) {
            return failing
                ? answered(500, '{"message":"x"}')
                : ok(fixture('requests_member_completed'));
          }
        case 'api/v1/issue':
          if (on['GET api/v1/issue'] == null) {
            return failing
                ? answered(500, '{"message":"x"}')
                : ok(fixture('issues_member_resolved_one'));
          }
        case 'api/v1/issue/count':
          if (on['GET api/v1/issue/count'] == null) {
            return ok(fixture('issue_count'));
          }
        case 'api/v1/search':
        case 'api/v1/discover/trending':
        case 'api/v1/discover/movies':
        case 'api/v1/discover/tv':
          if (on['GET ${request.path}'] == null) {
            return failing
                ? answered(500, '{"message":"x"}')
                : json(_emptyTitles);
          }
      }
    }
    return super.decide(request);
  }
}

Future<GoRouter> _open(
  WidgetTester tester,
  _Server server,
  String at, {
  Size size = const Size(400, 800),
  double textScale = 1,
  Brightness brightness = Brightness.light,
  bool trueBlack = false,
}) => openSeerr(
  tester,
  server,
  at: at,
  size: size,
  textScale: textScale,
  brightness: brightness,
  trueBlack: trueBlack,
);

Finder _chip(String label) => find.widgetWithText(ChoiceChip, label);

Future<void> _choose(WidgetTester tester, String label) async {
  await tester.ensureVisible(_chip(label));
  await tapOn(tester, _chip(label));
}

Future<void> _search(WidgetTester tester, String term) async {
  await tester.enterText(find.byType(TextField), term);
  await tester.testTextInput.receiveAction(TextInputAction.search);
  await settle(tester);
}

Finder _button(String label) => find.ancestor(
  of: find.text(label),
  matching: find.byWidgetPredicate(
    (widget) => widget is FilledButton || widget is OutlinedButton,
  ),
);

void _expectReachable(WidgetTester tester, String label, Size screen) {
  final button = _button(label);
  expect(button, findsOneWidget);
  final rect = tester.getRect(button);
  expect(rect.width, greaterThanOrEqualTo(48));
  expect(rect.height, greaterThanOrEqualTo(48));
  expect(rect.top, greaterThanOrEqualTo(0));
  expect(rect.bottom, lessThanOrEqualTo(screen.height));
  expect(rect.left, greaterThanOrEqualTo(0));
  expect(rect.right, lessThanOrEqualTo(screen.width));
}

typedef _Case = ({
  String name,
  String at,
  bool member,
  Future<void> Function(WidgetTester tester) before,
  String text,
  String button,
  IconData icon,
});

Future<void> _nothing(WidgetTester tester) async {}

final _cases = <_Case>[
  (
    name: 'no requests of my own',
    at: 'seerr/requests',
    member: true,
    before: (tester) => _choose(tester, 'All'),
    text: 'Nothing requested yet. See what is popular.',
    button: 'Open Discover',
    icon: Icons.explore_outlined,
  ),
  (
    name: 'no failed requests',
    at: 'seerr/requests',
    member: false,
    before: (tester) => _choose(tester, 'Failed'),
    text: 'There are no failed requests.',
    button: 'Show all requests',
    icon: Icons.list_alt,
  ),
  (
    name: 'no open issues',
    at: 'seerr/issues',
    member: false,
    before: _nothing,
    text: 'There are no open issues.',
    button: 'Show all issues',
    icon: Icons.list_alt,
  ),
  (
    name: 'no issues at all',
    at: 'seerr/issues',
    member: false,
    before: (tester) => _choose(tester, 'All: 5'),
    text: 'There are no issues. See what is popular.',
    button: 'Open Discover',
    icon: Icons.explore_outlined,
  ),
  (
    name: 'a search that finds nothing',
    at: 'seerr/discover',
    member: false,
    before: (tester) => _search(tester, 'Zzyzx'),
    text: 'No movie or series matches “Zzyzx”.',
    button: 'Clear search',
    icon: Icons.clear,
  ),
];

void main() {
  group('an empty list points the way on', () {
    testWidgets('requests of my own open Discover on this Seerr', (
      tester,
    ) async {
      final server = _Server(member: true);
      final router = await _open(tester, server, 'seerr/requests');
      await _choose(tester, 'All');

      expect(
        find.text('Nothing requested yet. See what is popular.'),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.explore_outlined), findsOneWidget);
      expect(find.text('You have not made any requests.'), findsNothing);

      await tapOn(tester, _button('Open Discover'));

      expect(router.state.uri.path, endsWith('/seerr/discover'));
      expect(router.state.uri.path, contains('/instances/i1/'));
      expect(find.byType(TextField), findsOneWidget);
    });

    testWidgets('requests of everyone open Discover', (tester) async {
      final server = _Server();
      final router = await _open(tester, server, 'seerr/requests');
      await _choose(tester, 'All');

      expect(
        find.text('No requests yet. See what is popular.'),
        findsOneWidget,
      );
      await tapOn(tester, _button('Open Discover'));

      expect(router.state.uri.path, endsWith('/seerr/discover'));
    });

    testWidgets('a state with none keeps its words and offers all requests', (
      tester,
    ) async {
      final server = _Server();
      await _open(tester, server, 'seerr/requests');
      await _choose(tester, 'Failed');

      expect(find.text('There are no failed requests.'), findsOneWidget);
      expect(find.text('Nothing needs your attention.'), findsOneWidget);
      expect(find.byIcon(Icons.check_circle_outline), findsWidgets);
      expect(_button('Open Discover'), findsNothing);

      await tapOn(tester, _button('Show all requests'));

      expect(server.reads('request').last.query, isNot(contains('filter')));
    });

    testWidgets('a state that is not good news has no good news', (
      tester,
    ) async {
      final server = _Server();
      await _open(tester, server, 'seerr/requests');
      await _choose(tester, 'Available');

      expect(find.text('There are no available requests.'), findsOneWidget);
      expect(find.text('Nothing needs your attention.'), findsNothing);
      expect(find.byIcon(Icons.filter_alt_off_outlined), findsOneWidget);
      expect(_button('Show all requests'), findsOneWidget);
    });

    testWidgets('no open issues is good news and offers all issues', (
      tester,
    ) async {
      final server = _Server();
      await _open(tester, server, 'seerr/issues');

      expect(find.text('There are no open issues.'), findsOneWidget);
      expect(find.text('Nothing needs your attention.'), findsOneWidget);
      expect(find.byIcon(Icons.check_circle_outline), findsWidgets);

      await tapOn(tester, _button('Show all issues'));

      expect(server.reads('issue').last.query['filter'], ['all']);
    });

    testWidgets('no resolved issues keeps its words and offers all issues', (
      tester,
    ) async {
      final server = _Server();
      await _open(tester, server, 'seerr/issues');
      await _choose(tester, 'Resolved: 1');

      expect(find.text('There are no resolved issues.'), findsOneWidget);
      expect(find.text('Nothing needs your attention.'), findsNothing);
      expect(_button('Show all issues'), findsOneWidget);
    });

    testWidgets('no issues at all opens Discover', (tester) async {
      final server = _Server();
      final router = await _open(tester, server, 'seerr/issues');
      await _choose(tester, 'All: 5');

      expect(
        find.text('There are no issues. See what is popular.'),
        findsOneWidget,
      );
      await tapOn(tester, _button('Open Discover'));

      expect(router.state.uri.path, endsWith('/seerr/discover'));
    });

    testWidgets('a search that finds nothing names the term and clears it', (
      tester,
    ) async {
      final server = _Server();
      await _open(tester, server, 'seerr/discover');
      await _search(tester, 'Zzyzx');

      expect(find.text('No movie or series matches “Zzyzx”.'), findsOneWidget);
      expect(find.byIcon(Icons.search_off), findsOneWidget);
      expect(_button('Browse trending'), findsOneWidget);

      await tapOn(tester, _button('Clear search'));

      expect(find.textContaining('No movie or series matches'), findsNothing);
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        isEmpty,
      );
      expect(server.reads('search'), hasLength(1));
    });

    testWidgets('a search that finds nothing can browse trending', (
      tester,
    ) async {
      final server = _Server();
      await _open(tester, server, 'seerr/discover');
      await _search(tester, 'Zzyzx');

      await tapOn(tester, _button('Browse trending'));

      expect(find.textContaining('No movie or series matches'), findsNothing);
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        isEmpty,
      );
    });

    testWidgets('a list that cannot be read says so, not that it is empty', (
      tester,
    ) async {
      final server = _Server(failing: true);
      await _open(tester, server, 'seerr/requests');

      expect(find.text('Retry'), findsWidgets);
      expect(find.textContaining('Nothing requested'), findsNothing);
      expect(find.textContaining('No requests yet'), findsNothing);
      expect(_button('Open Discover'), findsNothing);
      expect(find.text('Nothing needs your attention.'), findsNothing);
    });

    testWidgets('a list that is still loading shows no empty state', (
      tester,
    ) async {
      final server = _Server();
      final gate = Completer<void>();
      server.held['GET api/v1/request'] = gate;
      try {
        await openSeerr(tester, server, at: 'seerr/requests');
      } on FlutterError {
        await tester.pump();
      }

      expect(find.byType(CircularProgressIndicator), findsWidgets);
      expect(_button('Open Discover'), findsNothing);
      expect(find.textContaining('No requests yet'), findsNothing);
      expect(find.text('Nothing needs your attention.'), findsNothing);

      gate.complete();
      await settle(tester);
    });

    testWidgets('an old empty read gives no good news and no invitation', (
      tester,
    ) async {
      final server = _Server();
      await _open(tester, server, 'seerr/requests');
      await _choose(tester, 'All');
      expect(
        find.text('No requests yet. See what is popular.'),
        findsOneWidget,
      );

      server.failing = true;
      await tapOn(tester, find.byTooltip('Refresh'));

      expect(find.text('There are no requests.'), findsOneWidget);
      expect(find.textContaining('See what is popular'), findsNothing);
      expect(find.text('Nothing needs your attention.'), findsNothing);
      expect(_button('Open Discover'), findsNothing);
    });

    testWidgets('an old empty failed list gives no good news', (tester) async {
      final server = _Server();
      await _open(tester, server, 'seerr/requests');
      await _choose(tester, 'Failed');
      expect(find.text('Nothing needs your attention.'), findsOneWidget);

      server.failing = true;
      await tapOn(tester, find.byTooltip('Refresh'));

      expect(find.text('There are no failed requests.'), findsOneWidget);
      expect(find.text('Nothing needs your attention.'), findsNothing);
      expect(_button('Show all requests'), findsOneWidget);
      expect(_button('Open Discover'), findsNothing);
    });

    testWidgets('an old empty list of open issues gives no good news', (
      tester,
    ) async {
      final server = _Server();
      await _open(tester, server, 'seerr/issues');
      expect(find.text('Nothing needs your attention.'), findsOneWidget);

      server.failing = true;
      await tapOn(tester, find.byTooltip('Refresh'));

      expect(find.text('There are no open issues.'), findsOneWidget);
      expect(find.text('Nothing needs your attention.'), findsNothing);
      expect(_button('Show all issues'), findsOneWidget);
      expect(_button('Open Discover'), findsNothing);
    });

    testWidgets('an old empty list of all issues has no invitation', (
      tester,
    ) async {
      final server = _Server();
      await _open(tester, server, 'seerr/issues');
      await _choose(tester, 'All: 5');
      expect(
        find.text('There are no issues. See what is popular.'),
        findsOneWidget,
      );

      server.failing = true;
      await tapOn(tester, find.byTooltip('Refresh'));

      expect(find.text('There are no issues.'), findsOneWidget);
      expect(find.textContaining('See what is popular'), findsNothing);
      expect(find.text('Nothing needs your attention.'), findsNothing);
      expect(_button('Open Discover'), findsNothing);
    });

    testWidgets('a request opened on its own that is gone stays plain', (
      tester,
    ) async {
      final server = _Server(member: true);
      await _open(tester, server, 'seerr/requests?request=9');

      expect(find.text('You have not made any requests.'), findsOneWidget);
      expect(find.textContaining('See what is popular'), findsNothing);
      expect(_button('Open Discover'), findsNothing);
    });

    testWidgets('an old empty search keeps its words and drops Browse', (
      tester,
    ) async {
      final server = _Server();
      await _open(tester, server, 'seerr/discover');
      await _search(tester, 'Zzyzx');
      expect(_button('Browse trending'), findsOneWidget);

      server.failing = true;
      await tapOn(tester, find.byTooltip('Refresh'));

      expect(find.text('No movie or series matches “Zzyzx”.'), findsOneWidget);
      expect(_button('Clear search'), findsOneWidget);
      expect(_button('Browse trending'), findsNothing);
    });

    testWidgets('an old empty list keeps its words and drops Browse', (
      tester,
    ) async {
      final server = _Server();
      await _open(tester, server, 'seerr/discover');
      await tester.ensureVisible(find.text('Popular movies'));
      await tapOn(tester, find.text('Popular movies'));
      expect(find.text('This list is empty.'), findsOneWidget);
      expect(_button('Browse trending'), findsOneWidget);

      server.failing = true;
      await tapOn(tester, find.byTooltip('Refresh'));

      expect(find.text('This list is empty.'), findsOneWidget);
      expect(_button('Browse trending'), findsNothing);
    });

    testWidgets('an empty trending list offers no Browse trending', (
      tester,
    ) async {
      await _open(tester, _Server(), 'seerr/discover');

      expect(find.text('This list is empty.'), findsOneWidget);
      expect(_button('Browse trending'), findsNothing);
    });
  });

  group('an empty list at 320 x 640', () {
    for (final (brightness, trueBlack) in [
      (Brightness.light, false),
      (Brightness.dark, false),
      (Brightness.dark, true),
    ]) {
      for (final scale in [1.0, 1.15, 1.3, 1.5, 2.0, 2.5, 3.0]) {
        for (final entry in _cases) {
          testWidgets('${entry.name} at $scale times text, $brightness'
              '${trueBlack ? ' true black' : ''}', (tester) async {
            const screen = Size(320, 640);
            final server = _Server(member: entry.member);
            await _open(
              tester,
              server,
              entry.at,
              size: screen,
              textScale: scale,
              brightness: brightness,
              trueBlack: trueBlack,
            );
            await entry.before(tester);

            expect(tester.takeException(), isNull);
            expect(find.text(entry.text), findsOneWidget);
            expect(find.byIcon(entry.icon), findsWidgets);
            _expectReachable(tester, entry.button, screen);
            final words = find.text(entry.text);
            final box = tester.getRect(words);
            expect(box.left, greaterThanOrEqualTo(0));
            expect(box.right, lessThanOrEqualTo(screen.width));
            expectCaptionFits(words);
          });
        }
      }
    }
  });
}
