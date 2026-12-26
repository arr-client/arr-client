import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/text_fits.dart';

import '../contract/support.dart';
import 'support.dart';

const _movie = 'seerr/titles/movie/155';

FakeSeerr _server(Map<String, Object?> Function(Map<String, Object?>) change) {
  final server = FakeSeerr()
    ..set('GET api/v1/auth/me', ok(fixture('auth_me_admin')))
    ..set('GET api/v1/user/1/quota', ok(fixture('quota_used')));
  server.set('GET api/v1/movie/155', json(change(recorded('movie_credits'))));
  return server;
}

void main() {
  testWidgets('a title page says the vote average out of 10 with a star', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await openSeerr(tester, _server((wire) => wire), at: _movie);

    expect(find.text('8.5 out of 10'), findsOneWidget);
    expect(find.byIcon(Icons.star), findsOneWidget);
    expect(find.bySemanticsLabel('8.5 out of 10'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('a title nobody voted on shows no rating at all', (tester) async {
    await openSeerr(
      tester,
      _server((wire) => {...wire, 'voteAverage': 0, 'voteCount': 0}),
      at: _movie,
    );

    expect(find.textContaining('out of 10'), findsNothing);
    expect(find.byIcon(Icons.star), findsNothing);
  });

  testWidgets('a title with no vote fields shows no rating', (tester) async {
    await openSeerr(
      tester,
      _server(
        (wire) => {
          for (final entry in wire.entries)
            if (entry.key != 'voteAverage' && entry.key != 'voteCount')
              entry.key: entry.value,
        },
      ),
      at: _movie,
    );

    expect(find.textContaining('out of 10'), findsNothing);
  });

  for (final (name, brightness, black) in [
    ('light', Brightness.light, false),
    ('dark', Brightness.dark, false),
    ('true black', Brightness.dark, true),
  ]) {
    for (final scale in [1.0, 2.0, 3.0]) {
      testWidgets('the rating fits 320 dp at ${scale * 100}% text, $name', (
        tester,
      ) async {
        await openSeerr(
          tester,
          _server((wire) => wire),
          at: _movie,
          size: const Size(320, 3000),
          textScale: scale,
          brightness: brightness,
          trueBlack: black,
        );

        expect(tester.takeException(), isNull);
        expectTextFits(find.text('8.5 out of 10'));
      });
    }
  }
}
