library;

import 'package:arr_client/features/artwork/row_thumbnail.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../../text_fits.dart';
import '../activity/queue/support.dart' show entry;
import 'support.dart';

final _noon = DateTime(2026, 11, 26, 12);

const _filmName = 'Dune: A Very Long Film Title That Must Wrap (2021)';

List<MediaImage> _art(String name, [MediaImageType? type]) => [
  MediaImage(
    type: type ?? MediaImageType.poster,
    remoteUrl: Uri.parse('https://images.invalid/$name.jpg'),
  ),
];

Uri _url(String name) => Uri.parse('https://images.invalid/$name.jpg');

Finder _row(String title) => find.widgetWithText(ListTile, title);

Finder _in(String title, Type type) =>
    find.descendant(of: _row(title), matching: find.byType(type));

void _seed(HomeHarness home) {
  home.server('Films').queue.items = [
    entry(
      1,
      'Dune.2021.1080p',
      movie: QueueMovie(
        title: 'Dune: A Very Long Film Title That Must Wrap',
        year: 2021,
        images: _art('dune'),
      ),
    ),
    entry(
      2,
      'Other.2020.1080p',
      movie: QueueMovie(title: 'Other', year: 2020, images: _art('other')),
    ),
    entry(
      3,
      'Artist.Album',
      album: QueueAlbum(
        title: 'Album',
        artist: 'Artist',
        images: _art('album', MediaImageType.cover),
      ),
    ),
    entry(
      4,
      'Writer.Book',
      book: QueueBook(
        title: 'Book',
        author: 'Writer',
        images: _art('book', MediaImageType.cover),
      ),
    ),
    entry(
      5,
      'Show.S01E01',
      episode: QueueEpisode(
        seasonNumber: 1,
        episodeNumber: 1,
        images: _art('episode', MediaImageType.screenshot),
      ),
    ),
  ];
  home.server('Shows').queue.items = [entry(6, 'Bare.Release.2019')];
}

Future<HomeHarness> _open(
  WidgetTester tester, {
  Size size = const Size(400, 4000),
  double textScale = 1,
  ArtworkSpy? spy,
  bool artwork = true,
  bool trueBlack = false,
}) async {
  final home = await HomeHarness.start(tester, now: _noon, size: size);
  _seed(home);
  if (!artwork) {
    await home.app.services.preferences.setLoadThirdPartyArtwork(false);
  }
  await home.pump(
    tester,
    textScale: textScale,
    trueBlack: trueBlack,
    overrides: [?spy?.override],
  );
  await tester.pump(const Duration(milliseconds: 100));
  return home;
}

Future<void> _finish(WidgetTester tester, HomeHarness home) async {
  await tester.pump(const Duration(seconds: 11));
  await home.stop(tester);
}

String _asked(WidgetTester tester, Type type, String title) {
  final thumbnail = tester.widget(_in(title, type));
  final images = switch (thumbnail) {
    EpisodeThumbnail(:final images) => images,
    CoverThumbnail(:final images) => images,
    PosterThumbnail(:final images) => images,
    _ => throw StateError('$thumbnail is no thumbnail'),
  };
  return images.map((image) => '${image.remoteUrl}').join(' ');
}

void main() {
  testWidgets('each active download shows its own cover, by kind', (
    tester,
  ) async {
    final home = await _open(tester);

    expect(_asked(tester, EpisodeThumbnail, _filmName), '${_url('dune')}');
    expect(
      _asked(tester, EpisodeThumbnail, 'Other (2020)'),
      '${_url('other')}',
    );
    expect(
      _asked(tester, CoverThumbnail, 'Artist - Album'),
      '${_url('album')}',
    );
    expect(_asked(tester, PosterThumbnail, 'Writer - Book'), '${_url('book')}');
    expect(
      _asked(tester, EpisodeThumbnail, 'Show.S01E01'),
      '${_url('episode')}',
    );
    expect(_asked(tester, EpisodeThumbnail, 'Bare.Release.2019'), isEmpty);
    expect(_in('Other (2020)', StateBadge), findsOneWidget);
    await _finish(tester, home);
  });

  testWidgets('with third-party artwork on, the covers are asked for', (
    tester,
  ) async {
    final spy = ArtworkSpy();
    final home = await _open(tester, spy: spy);

    expect(spy.served, contains(_url('other')));
    expect(find.byType(Image), findsWidgets);
    await _finish(tester, home);
  });

  testWidgets('with third-party artwork off, a placeholder shows and no image '
      'is asked for', (tester) async {
    final spy = ArtworkSpy();
    final home = await _open(tester, spy: spy, artwork: false);

    expect(spy.asked, isNotEmpty);
    expect(spy.served, isEmpty);
    expect(find.byType(Image), findsNothing);
    expect(_in('Other (2020)', EpisodeThumbnail), findsOneWidget);
    expect(_in('Other (2020)', StateBadge), findsOneWidget);
    await _finish(tester, home);
  });

  for (final scale in [2.0, 3.0]) {
    testWidgets('fits 320 dp at ${(scale * 100).round()}% text, spoken with '
        'title and state', (tester) async {
      final semantics = tester.ensureSemantics();
      final home = await _open(
        tester,
        size: const Size(320, 4000),
        textScale: scale,
      );

      expect(tester.takeException(), isNull);
      expectTextFits(
        find.textContaining('Dune: A Very Long', skipOffstage: false),
      );
      final label = tester.getSemantics(_row(_filmName)).label;
      expect(label, contains(_filmName));
      expect(label, contains('Downloading'));
      expect(tester.getSize(_row(_filmName)).height, greaterThanOrEqualTo(48));
      await expectAccessibleThroughout(tester, pages: 90);
      semantics.dispose();
      await _finish(tester, home);
    });
  }

  testWidgets('are accessible in true black at 320 dp and 300% text', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    final home = await _open(
      tester,
      size: const Size(320, 4000),
      textScale: 3,
      trueBlack: true,
    );

    expect(
      Theme.of(tester.element(find.byType(Scaffold).first)).colorScheme.surface,
      const Color(0xFF000000),
    );
    expect(_in(_filmName, StateBadge), findsOneWidget);
    await expectAccessibleThroughout(tester, bothThemes: false, pages: 90);
    semantics.dispose();
    await _finish(tester, home);
  });
}
