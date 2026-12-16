import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/text_fits.dart';

import '../contract/support.dart';
import 'support.dart';

Map<String, Object?> _movie(int tmdbId) => {
  'id': tmdbId,
  'title': 'Film $tmdbId',
  'releaseDate': '1927-02-06',
  'mediaInfo': {'id': 4, 'status': 2, 'status4k': 1, 'requests': <Object?>[]},
};

FakeSeerr _server(Product product, {List<Object?>? requests}) {
  final wire = results('requests_destination', product);
  final server = FakeSeerr(product: product)
    ..set('GET api/v1/auth/me', ok(fixture('auth_me_admin', product)))
    ..set('GET api/v1/user/1/quota', ok(fixture('quota_used', product)))
    ..set(
      'GET api/v1/request',
      json({
        'pageInfo': {
          'pages': 1,
          'pageSize': 20,
          'results': (requests ?? wire).length,
        },
        'results': requests ?? wire,
      }),
    );
  for (final entry in requests ?? wire) {
    final media =
        (entry! as Map<String, Object?>)['media']! as Map<String, Object?>;
    final tmdbId = media['tmdbId']! as int;
    server.set('GET api/v1/movie/$tmdbId', json(_movie(tmdbId)));
  }
  return server;
}

String _named(Product product) =>
    results('requests_destination', product).firstWhere(
          (entry) => entry['status'] == 1 && entry.containsKey('profileName'),
        )['profileName']!
        as String;

void main() {
  for (final product in [Product.seerr, Product.jellyseerr]) {
    group('${product.label} ${product.version}', () {
      testWidgets('shows the quality profile of the requests that have one', (
        tester,
      ) async {
        await openSeerr(
          tester,
          _server(product),
          at: 'seerr/requests',
          size: const Size(400, 4000),
        );

        final named = results(
          'requests_destination',
          product,
        ).where((entry) => entry.containsKey('profileName')).length;
        expect(named, greaterThan(1));
        expect(find.textContaining('Quality profile: '), findsNWidgets(named));
        expect(
          find.text('Quality profile: ${_named(product)}'),
          findsAtLeastNWidgets(1),
        );
      });

      testWidgets('says it in the question before approving', (tester) async {
        final server = _server(product);
        await openSeerr(
          tester,
          server,
          at: 'seerr/requests',
          size: const Size(400, 4000),
        );
        final pending = results('requests_destination', product).firstWhere(
          (entry) => entry['status'] == 1 && entry.containsKey('profileName'),
        );
        final index = [
          for (final entry in results('requests_destination', product))
            if (entry['status'] == 1) entry['id'],
        ].indexOf(pending['id']);

        await tapOn(
          tester,
          find.widgetWithText(TextButton, 'Approve').at(index),
        );

        expect(find.text('Approve this request?'), findsOneWidget);
        expect(
          find.textContaining('Quality profile: ${pending['profileName']}'),
          findsNWidgets(2),
        );
        await tapOn(tester, find.text('Cancel'));
        expect(server.writes, isEmpty);
      });

      testWidgets('says it in the question before trying again', (
        tester,
      ) async {
        final wire = [
          for (final entry in results('requests_destination', product))
            if (entry.containsKey('profileName')) {...entry, 'status': 4},
        ];
        await openSeerr(
          tester,
          _server(product, requests: wire),
          at: 'seerr/requests',
          size: const Size(400, 4000),
        );

        await tapOn(tester, find.widgetWithText(TextButton, 'Try again').first);

        expect(find.text('Try this request again?'), findsOneWidget);
        expect(
          find.textContaining('Quality profile: ${wire.first['profileName']}'),
          findsNWidgets(2),
        );
      });

      testWidgets('does not put it in the question before declining', (
        tester,
      ) async {
        await openSeerr(
          tester,
          _server(product),
          at: 'seerr/requests',
          size: const Size(400, 4000),
        );
        final count = find
            .textContaining('Quality profile: ')
            .evaluate()
            .length;

        final wire = results('requests_destination', product);
        final index =
            [
              for (final entry in wire)
                if (entry['status'] == 1) entry['id'],
            ].indexOf(
              wire.firstWhere(
                (entry) =>
                    entry['status'] == 1 && entry.containsKey('profileName'),
              )['id'],
            );

        await tapOn(
          tester,
          find.widgetWithText(TextButton, 'Decline').at(index),
        );

        expect(find.text('Decline this request?'), findsOneWidget);
        expect(find.textContaining('Quality profile: '), findsNWidgets(count));
      });

      testWidgets('a request made with the defaults names no profile', (
        tester,
      ) async {
        final plain = [
          for (final entry in results('requests_destination', product))
            if (!entry.containsKey('profileName') && entry['status'] == 1)
              entry,
        ];
        expect(plain, isNotEmpty);
        await openSeerr(
          tester,
          _server(product, requests: plain),
          at: 'seerr/requests',
          size: const Size(400, 4000),
        );

        expect(find.textContaining('Quality profile'), findsNothing);
        await tapOn(tester, find.widgetWithText(TextButton, 'Approve').first);
        expect(find.textContaining('Quality profile'), findsNothing);
      });

      testWidgets('the row reads the profile aloud with the request', (
        tester,
      ) async {
        final handle = tester.ensureSemantics();
        await openSeerr(
          tester,
          _server(product),
          at: 'seerr/requests',
          size: const Size(400, 4000),
        );

        final label = tester
            .getSemantics(
              find.text('Quality profile: ${_named(product)}').first,
            )
            .label;

        expect(label, contains('Quality profile: ${_named(product)}'));
        expect(label, contains('Film'));
        handle.dispose();
      });

      for (final (name, brightness, trueBlack) in [
        ('light', Brightness.light, false),
        ('dark', Brightness.dark, false),
        ('true black', Brightness.dark, true),
      ]) {
        for (final scale in [1.0, 2.0, 3.0]) {
          testWidgets('fits 320 dp at $scale times text, $name', (
            tester,
          ) async {
            await openSeerr(
              tester,
              _server(product),
              at: 'seerr/requests',
              size: const Size(320, 30000),
              textScale: scale,
              brightness: brightness,
              trueBlack: trueBlack,
            );

            expect(tester.takeException(), isNull);
            expectTextFits(
              find.text('Quality profile: ${_named(product)}').first,
            );
          });
        }
      }
    });
  }
}
