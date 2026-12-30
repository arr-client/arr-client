import 'dart:convert';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:radarr/radarr_module.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../contract/library_support.dart';

class _Sharer implements TextSharer {
  final shared = <String>[];

  @override
  Future<void> share(String text) async => shared.add(text);
}

class _Pictures implements ArtworkLoader {
  final asked = <MediaImage>[];

  @override
  ImageProvider<Object>? image(MediaImage image) {
    asked.add(image);
    return MemoryImage(
      base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAACklEQVR4nGMAAQAABQABDQottAAAAABJRU5ErkJggg==',
      ),
    );
  }
}

class _NoArtwork implements ArtworkLoader {
  final asked = <MediaImage>[];

  @override
  ImageProvider<Object>? image(MediaImage image) {
    asked.add(image);
    return null;
  }
}

const _hostileName = 'Home Server; apikey=SECRET-KEY';
const _hostilePath = '/mnt/secret-share/Films/Dune';

Map<String, Object?> _movie([Map<String, Object?> changes = const {}]) => {
  ...fixture('movie_1')! as Map<String, Object?>,
  'title': 'The Long Voyage Home',
  'year': 2024,
  'tmdbId': 693134,
  'path': _hostilePath,
  ...changes,
};

Map<String, Object?> _bare() => {
  'id': 1,
  'title': 'The Long Voyage Home',
  'sortTitle': 'long voyage home',
  'monitored': true,
  'hasFile': true,
};

Future<void> _show(
  WidgetTester tester,
  Map<String, Object?> movie,
  _Sharer sharer, {
  ArtworkLoader? artwork,
  double width = 412,
  double scale = 1,
  TextDirection direction = TextDirection.ltr,
  bool gone = false,
}) async {
  useScreenSize(tester, width, 800);
  final harness = Harness(
    FakeRadarr()
      ..answers['api/v3/movie/1'] = jsonAnswer(movie)
      ..answers['api/v3/credit'] = jsonAnswer(<Object>[])
      ..answers['api/v3/extrafile'] = jsonAnswer(<Object>[]),
  );
  if (gone) {
    await succeed(harness.library.item(movieRef(1)));
    harness.server.answers['api/v3/movie/1'] = failedAnswer(
      const NotFound(),
      status: 404,
    );
  }
  final context = harness.context;
  final instance = InstanceContext(
    instance: Instance(
      id: context.instance.id,
      profileId: 'p1',
      name: _hostileName,
      serviceType: 'radarr',
      url: Uri.parse('http://192.168.7.7:7878/radarr'),
      authKind: AuthKind.apiKey,
      createdAt: DateTime.utc(2026),
      updatedAt: DateTime.utc(2026),
    ),
    http: context.http,
    artwork: artwork ?? _NoArtwork(),
    navigator: context.navigator,
    cache: context.cache,
    logger: context.logger,
  );
  final screen = RadarrModule().routes().first;
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      child: MaterialApp(
        theme: ArrTheme.light(),
        localizationsDelegates: const [
          RadarrLocalizations.delegate,
          ...uiLocalizationsDelegates,
        ],
        builder: (context, child) => Directionality(
          textDirection: direction,
          child: MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(scale)),
            child: TextSharerScope(sharer: sharer, child: child!),
          ),
        ),
        home: Builder(
          builder: (context) =>
              screen.builder(context, instance, {'movieId': '1'}),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Share sends the title, year, kind and the TMDB page', (
    tester,
  ) async {
    final sharer = _Sharer();
    await _show(tester, _movie(), sharer);

    await tester.tap(find.byTooltip('Share title'));
    await tester.pump();

    expect(sharer.shared, [
      'The Long Voyage Home (2024) - a film\n'
          'https://www.themoviedb.org/movie/693134',
    ]);
    for (final secret in [
      _hostileName,
      'SECRET',
      _hostilePath,
      'secret-share',
      '192.168.7.7',
      '7878',
    ]) {
      expect(sharer.shared.single, isNot(contains(secret)));
    }
  });

  testWidgets('a movie with no year and no public id shares its name alone', (
    tester,
  ) async {
    final sharer = _Sharer();
    await _show(tester, _bare(), sharer);

    await tester.tap(find.byTooltip('Share title'));
    await tester.pump();

    expect(sharer.shared, ['The Long Voyage Home']);
  });

  testWidgets('the button is a labelled 48 dp target next to the menu', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _show(tester, _movie(), _Sharer());

    final size = tester.getSize(find.byType(ShareTitleButton));
    expect(size.width, greaterThanOrEqualTo(48));
    expect(size.height, greaterThanOrEqualTo(48));
    expect(
      tester.getSemantics(find.byTooltip('Share title')).tooltip,
      'Share title',
    );
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    handle.dispose();
  });

  for (final scale in [1.0, 2.0, 3.0]) {
    for (final direction in TextDirection.values) {
      testWidgets('the app bar fits at 320 dp, text $scale, $direction', (
        tester,
      ) async {
        await _show(
          tester,
          _movie(),
          _Sharer(),
          width: 320,
          scale: scale,
          direction: direction,
        );

        final rect = tester.getRect(find.byType(ShareTitleButton));
        expect(rect.left, greaterThanOrEqualTo(0));
        expect(rect.right, lessThanOrEqualTo(320));
        expect(rect.height, greaterThanOrEqualTo(48));
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('sharing asks for no picture, with artwork on or off', (
    tester,
  ) async {
    final pictures = _Pictures();
    await _show(tester, _movie(), _Sharer(), artwork: pictures);
    expect(pictures.asked, isNotEmpty);
    final before = pictures.asked.length;
    await tester.tap(find.byTooltip('Share title'));
    await tester.pumpAndSettle();
    expect(pictures.asked.length, before);

    final none = _NoArtwork();
    final sharer = _Sharer();
    await _show(tester, _movie(), sharer, artwork: none);
    expect(none.asked, isNotEmpty);
    final asked = none.asked.length;
    await tester.tap(find.byTooltip('Share title'));
    await tester.pumpAndSettle();
    expect(none.asked.length, asked);
    expect(sharer.shared, hasLength(1));
  });

  testWidgets('a movie deleted on the server has no Share button', (
    tester,
  ) async {
    await _show(tester, _movie(), _Sharer(), gone: true);

    expect(
      find.text('This item no longer exists on the server.'),
      findsOneWidget,
    );
    expect(find.byTooltip('Share title'), findsNothing);
  });
}
