import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/text_fits.dart';

import '../contract/support.dart';
import 'support.dart';

const _movie = 'seerr/titles/movie/155';

class _Scope implements SavedTitlesScope {
  _Scope([List<SavedTitle> initial = const []]) : saved = [...initial];

  List<SavedTitle> saved;

  bool failing = false;

  final _changes = StreamController<List<SavedTitle>>.broadcast();

  @override
  Future<List<SavedTitle>> read() async => saved;

  @override
  Future<List<SavedTitle>> add(SavedTitle title) async {
    if (failing) throw StateError('disk');
    saved = savedWith(saved, title);
    _changes.add(saved);
    return saved;
  }

  @override
  Future<List<SavedTitle>> remove(DiscoveryMediaType type, int tmdbId) async {
    if (failing) throw StateError('disk');
    saved = savedWithout(saved, type, tmdbId);
    _changes.add(saved);
    return saved;
  }

  @override
  Stream<List<SavedTitle>> changes() => _changes.stream;
}

FakeSeerr _server({bool held = false}) {
  final server = FakeSeerr()
    ..set('GET api/v1/auth/me', ok(fixture('auth_me_admin')))
    ..set('GET api/v1/user/1/quota', ok(fixture('quota_used')));
  final wire = recorded('movie_credits');
  server.set(
    'GET api/v1/movie/155',
    json({
      ...wire,
      'mediaInfo': held
          ? {
              'id': 2,
              'tmdbId': 155,
              'status': 5,
              'status4k': 1,
              'requests': <Object?>[],
            }
          : null,
    }),
  );
  return server;
}

Finder _save() => find.widgetWithText(OutlinedButton, 'Save for later');

Finder _unsave() => find.widgetWithText(OutlinedButton, 'Remove from saved');

void _expectWhole(Finder text) {
  expectTextFits(text);
  for (final element in text.evaluate()) {
    final paragraph = element.renderObject;
    if (paragraph is! RenderParagraph) continue;
    expect(
      paragraph.didExceedMaxLines,
      isFalse,
      reason: '"${paragraph.text.toPlainText()}" is cut off by a line limit',
    );
  }
}

const _note =
    'Kept on this device only, for this profile. Never sent anywhere.';

void main() {
  testWidgets('a title not in the library can be saved and says so', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final scope = _Scope();
    await openSeerr(tester, _server(), at: _movie, saved: scope);

    expect(_save(), findsOneWidget);
    expect(find.text(_note), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('^Save .* for later')), findsOneWidget);
    await tapOn(tester, _save());

    expect(scope.saved, hasLength(1));
    final kept = scope.saved.single;
    expect(kept.tmdbId, 155);
    expect(kept.mediaType, DiscoveryMediaType.movie);
    expect(kept.serviceId, 'i1');
    expect(kept.title, 'redacted-35');
    expect(kept.poster, isNotNull);
    expect(kept.year, 2008);
    expect(_unsave(), findsOneWidget);
    expect(_save(), findsNothing);
    final line = find.textContaining('is saved for later. Kept on this device');
    expect(line, findsOneWidget);
    expect(
      tester.getSemantics(line),
      matchesSemantics(
        label: tester.widget<Text>(line).data,
        isLiveRegion: true,
      ),
    );
    expect(
      find.bySemanticsLabel(RegExp('^Remove .* from saved')),
      findsOneWidget,
    );
    handle.dispose();
  });

  testWidgets('a series is saved and taken off as a series', (tester) async {
    final server = FakeSeerr()
      ..set('GET api/v1/auth/me', ok(fixture('auth_me_admin')))
      ..set('GET api/v1/user/1/quota', ok(fixture('quota_used')))
      ..set('GET api/v1/tv/1396', ok(fixture('tv_credits')));
    final scope = _Scope();
    await openSeerr(
      tester,
      server,
      at: 'seerr/titles/series/1396',
      saved: scope,
    );

    await tapOn(tester, _save());

    expect(scope.saved, hasLength(1));
    expect(scope.saved.single.mediaType, DiscoveryMediaType.series);
    expect(scope.saved.single.tmdbId, 1396);
    expect(_unsave(), findsOneWidget);

    await tapOn(tester, _unsave());

    expect(scope.saved, isEmpty);
  });

  testWidgets('a saved title can be taken off again, and says so', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final scope = _Scope();
    await openSeerr(tester, _server(), at: _movie, saved: scope);
    await tapOn(tester, _save());

    await tapOn(tester, _unsave());

    expect(scope.saved, isEmpty);
    expect(_save(), findsOneWidget);
    final line = find.textContaining('removed from saved.');
    expect(line, findsOneWidget);
    expect(
      tester.getSemantics(line),
      matchesSemantics(
        label: tester.widget<Text>(line).data,
        isLiveRegion: true,
      ),
    );
    handle.dispose();
  });

  testWidgets('a title already saved opens with Remove from saved', (
    tester,
  ) async {
    final scope = _Scope([
      const SavedTitle(
        serviceId: 'i1',
        mediaType: DiscoveryMediaType.movie,
        tmdbId: 155,
        title: 'x',
      ),
    ]);
    await openSeerr(tester, _server(), at: _movie, saved: scope);

    expect(_unsave(), findsOneWidget);
    expect(_save(), findsNothing);
  });

  testWidgets('a title in the library is not offered Save for later', (
    tester,
  ) async {
    await openSeerr(tester, _server(held: true), at: _movie, saved: _Scope());

    expect(_save(), findsNothing);
    expect(_unsave(), findsNothing);
    expect(find.text(_note), findsNothing);
  });

  testWidgets('a saved title that reached the library can still be removed', (
    tester,
  ) async {
    final scope = _Scope([
      const SavedTitle(
        serviceId: 'i1',
        mediaType: DiscoveryMediaType.movie,
        tmdbId: 155,
        title: 'x',
      ),
    ]);
    await openSeerr(tester, _server(held: true), at: _movie, saved: scope);

    expect(_unsave(), findsOneWidget);
  });

  testWidgets('without a place to keep it there is no button', (tester) async {
    await openSeerr(tester, _server(), at: _movie);

    expect(_save(), findsNothing);
    expect(find.text(_note), findsNothing);
  });

  testWidgets('a list that cannot be written says so and stays as it was', (
    tester,
  ) async {
    final scope = _Scope()..failing = true;
    await openSeerr(tester, _server(), at: _movie, saved: scope);

    await tapOn(tester, _save());

    expect(scope.saved, isEmpty);
    expect(_save(), findsOneWidget);
    expect(
      find.text('Could not keep this on the device. Try again.'),
      findsOne,
    );
  });

  testWidgets('a change made elsewhere shows at once', (tester) async {
    final scope = _Scope();
    await openSeerr(tester, _server(), at: _movie, saved: scope);
    expect(_save(), findsOneWidget);

    await scope.add(
      const SavedTitle(
        serviceId: 'i1',
        mediaType: DiscoveryMediaType.movie,
        tmdbId: 155,
        title: 'x',
      ),
    );
    await tester.pump();

    expect(_unsave(), findsOneWidget);
  });

  testWidgets('the button is 48 dp and its tap target pads to it', (
    tester,
  ) async {
    await openSeerr(tester, _server(), at: _movie, saved: _Scope());

    expect(tester.getSize(_save()).height, greaterThanOrEqualTo(48));
    expect(tester.getSize(_save()).width, greaterThanOrEqualTo(48));
    final style = tester.widget<OutlinedButton>(_save()).style!;
    expect(style.minimumSize?.resolve({}), const Size(48, 48));
    expect(style.tapTargetSize, MaterialTapTargetSize.padded);
  });

  for (final (name, brightness, black) in [
    ('light', Brightness.light, false),
    ('dark', Brightness.dark, false),
    ('true black', Brightness.dark, true),
  ]) {
    for (final scale in [1.0, 1.5, 2.0, 3.0]) {
      testWidgets('the Save button and its lines fit 320 dp at '
          '${scale * 100}% text, $name', (tester) async {
        await openSeerr(
          tester,
          _server(),
          at: _movie,
          size: const Size(320, 9000),
          textScale: scale,
          brightness: brightness,
          trueBlack: black,
          saved: _Scope(),
        );

        expect(tester.takeException(), isNull);
        expect(tester.getSize(_save()).height, greaterThanOrEqualTo(48));
        _expectWhole(
          find.descendant(of: _save(), matching: find.text('Save for later')),
        );
        _expectWhole(find.text(_note));
        await tapOn(tester, _save());
        _expectWhole(find.textContaining('is saved for later'));
        _expectWhole(
          find.descendant(
            of: _unsave(),
            matching: find.text('Remove from saved'),
          ),
        );
      });
    }
  }
}
