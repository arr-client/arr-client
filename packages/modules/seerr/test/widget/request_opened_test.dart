import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/text_fits.dart';

import '../contract/support.dart';
import 'support.dart';

class _Server extends FakeSeerr {
  _Server({this.me});

  final Answer? me;

  @override
  Answer decide(ServiceRequest request) {
    if (request.method == HttpMethod.get &&
        request.path == 'api/v1/request' &&
        on['GET api/v1/request'] == null) {
      return switch (request.query['filter']?.single) {
        'failed' => ok(fixture('requests_failed')),
        'pending' => ok(fixture('requests_member_pending')),
        'available' || 'completed' => ok(fixture('requests_member_completed')),
        _ => ok(fixture('requests')),
      };
    }
    if (request.method == HttpMethod.get &&
        request.path == 'api/v1/auth/me' &&
        me != null &&
        on['GET api/v1/auth/me'] == null) {
      return me!;
    }
    return super.decide(request);
  }

  Map<String, List<String>> get firstAsked => reads('request').first.query;
}

Finder _chip(String label) => find.widgetWithText(ChoiceChip, label);

bool _selected(WidgetTester tester, String label) =>
    tester.widget<ChoiceChip>(_chip(label)).selected;

Future<GoRouter> _open(
  WidgetTester tester,
  FakeSeerr server,
  String query, {
  Size size = const Size(400, 2000),
  double textScale = 1,
  Brightness brightness = Brightness.light,
  bool trueBlack = false,
}) => openSeerr(
  tester,
  server,
  at: 'seerr/requests?$query',
  size: size,
  textScale: textScale,
  brightness: brightness,
  trueBlack: trueBlack,
);

void main() {
  group('requests opened from a count', () {
    for (final (state, label, wire) in [
      ('pending', 'Waiting for approval', 'pending'),
      ('processing', 'Approved, not yet available', 'processing'),
      ('available', 'Available', 'available'),
      ('failed', 'Failed', 'failed'),
    ]) {
      testWidgets('$state opens on that filter and asks for it first', (
        tester,
      ) async {
        final server = _Server();

        await _open(tester, server, 'state=$state');

        expect(server.firstAsked['filter'], [wire]);
        expect(server.reads('request'), hasLength(1));
        expect(_selected(tester, label), isTrue);
        expect(_selected(tester, 'All'), isFalse);
      });
    }

    testWidgets('a count of the own requests opens on Mine', (tester) async {
      final server = _Server(
        me: json({
          ...recorded('auth_me_member'),
          'permissions': Bits.request | Bits.requestView,
        }),
      );

      await _open(tester, server, 'state=failed&scope=own');

      expect(server.firstAsked['requestedBy'], [
        '${recorded('auth_me_member')['id']}',
      ]);
      expect(_selected(tester, 'Mine'), isTrue);
      expect(_selected(tester, "Everyone's"), isFalse);
    });

    testWidgets('a count of every request opens on Everyone', (tester) async {
      final server = _Server(
        me: json({
          ...recorded('auth_me_member'),
          'permissions': Bits.request | Bits.requestView,
        }),
      );

      await _open(tester, server, 'state=failed&scope=everyone');

      expect(server.firstAsked, isNot(contains('requestedBy')));
      expect(_selected(tester, "Everyone's"), isTrue);
    });

    testWidgets('a list that shows what the count said says nothing', (
      tester,
    ) async {
      await _open(tester, _Server(), 'state=processing&counted=3');

      expect(find.textContaining('counted on the service page'), findsNothing);
    });

    testWidgets('a list that shows another number says so, and why', (
      tester,
    ) async {
      await _open(tester, _Server(), 'state=processing&counted=5');

      expect(
        find.text(
          '5 counted on the service page, 3 listed here. The page was read earlier, or a request has changed since.',
        ),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.info_outline), findsOneWidget);
    });

    testWidgets('the note goes once the filter is changed', (tester) async {
      await _open(tester, _Server(), 'state=processing&counted=5');

      await tester.ensureVisible(_chip('All'));
      await tapOn(tester, _chip('All'));

      expect(find.textContaining('counted on the service page'), findsNothing);
    });

    testWidgets('a list with more pages makes no claim about the number', (
      tester,
    ) async {
      await _open(tester, _Server(), 'state=failed&counted=2');

      expect(find.textContaining('counted on the service page'), findsNothing);
    });

    testWidgets('a count replaces the choices made on an earlier visit', (
      tester,
    ) async {
      final server = _Server();
      final router = await _open(tester, server, 'state=pending');
      await tester.ensureVisible(_chip('Failed'));
      await tapOn(tester, _chip('Failed'));
      expect(_selected(tester, 'Failed'), isTrue);

      unawaited(
        router.push<void>('/instances/i1/seerr/requests?state=available'),
      );
      await tester.pumpAndSettle();

      expect(_selected(tester, 'Available'), isTrue);
      expect(_selected(tester, 'Failed'), isFalse);
    });

    testWidgets('without a state the list opens as it always did', (
      tester,
    ) async {
      final server = _Server();

      await _open(tester, server, 'counted=4');

      expect(server.firstAsked['filter'], ['pending']);
      expect(find.textContaining('counted on the service page'), findsNothing);
    });

    for (final scale in [for (var i = 0; i <= 8; i++) 1 + i * 0.25]) {
      for (final (brightness, trueBlack) in [
        (Brightness.light, false),
        (Brightness.dark, false),
        (Brightness.dark, true),
      ]) {
        testWidgets(
          'the note fits at 320 dp, text x$scale, $brightness black $trueBlack',
          (tester) async {
            await _open(
              tester,
              _Server(),
              'state=processing&counted=5',
              size: const Size(320, 900),
              textScale: scale,
              brightness: brightness,
              trueBlack: trueBlack,
            );

            expectTextFits(find.textContaining('counted on the service page'));
            expect(tester.takeException(), isNull);
          },
        );
      }
    }
  });
}
