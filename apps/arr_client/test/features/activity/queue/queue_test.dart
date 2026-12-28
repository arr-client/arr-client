library;

import 'dart:async';
import 'dart:ui';

import 'package:arr_client/app/app.dart';
import 'package:arr_client/features/artwork/row_thumbnail.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../../../app/back_support.dart';
import '../../../app/support.dart';
import '../../../text_fits.dart';
import 'support.dart';

const interval = Duration(seconds: 4);

void main() {
  late QueueModule module;
  late TestApp app;
  late FakeQueue films;

  Future<void> start(
    WidgetTester tester, {
    List<String> others = const [],
    Size size = const Size(400, 800),
  }) async {
    useScreen(tester, size);
    module = QueueModule();
    films = module.of('Films');
    app = await TestApp.start(tester, modules: [module]);
    for (final name in ['Films', ...others]) {
      await app.add(module, name);
    }
  }

  Future<void> open(WidgetTester tester) async {
    await app.pump(tester);
    await go(tester, 'Activity');
  }

  Finder button(String label) => find.ancestor(
    of: find.text(label),
    matching: find.bySubtype<ButtonStyleButton>(),
  );

  bool enabled(WidgetTester tester, String label) =>
      tester.widget<ButtonStyleButton>(button(label)).enabled;

  Future<void> askToRemove(WidgetTester tester, String title) async {
    await tester.tap(find.text(title));
    await step(tester);
    await tester.ensureVisible(button('Remove from queue'));
    await step(tester);
    await tester.tap(button('Remove from queue'));
    await step(tester);
  }

  Future<void> tick(WidgetTester tester, String choice) async {
    await tester.ensureVisible(find.text(choice));
    await step(tester);
    await tester.tap(find.text(choice));
    await step(tester);
  }

  Future<void> confirm(WidgetTester tester, String label) async {
    await tester.tap(
      find.descendant(of: find.byType(AlertDialog), matching: find.text(label)),
    );
    await step(tester);
  }

  testWidgets('lists the entries of every instance with what is known', (
    tester,
  ) async {
    await start(tester, others: ['Shows']);
    films.items = [entry(1, 'A film')];
    module.of('Shows').items = [
      entry(
        1,
        'An episode',
        trackedState: TrackedState.importBlocked,
        status: QueueStatus.completed,
        severity: QueueSeverity.warning,
        messages: ['No files found are eligible for import'],
      ),
    ];

    await open(tester);

    expect(find.text('A film'), findsOneWidget);
    expect(find.text('Ready in 5 min'), findsOneWidget);
    expect(find.text('An episode'), findsOneWidget);
    expect(
      find.text('Needs a look: No files found are eligible for import'),
      findsOneWidget,
    );
    for (final text in [
      'Downloading',
      '50% · 1.5 GiB left · 5 min remaining',
      'WEBDL-1080p · Torrents · Films',
      'WEBDL-1080p · Torrents · Shows',
      'Warning · Import blocked',
      'No files found are eligible for import',
    ]) {
      expect(find.text(text), findsNothing, reason: text);
    }
    await app.stop(tester);
  });

  testWidgets('the details of an entry hold what the row leaves out', (
    tester,
  ) async {
    await start(tester, others: ['Shows']);
    films.items = [entry(1, 'A film')];
    module.of('Shows').items = [
      entry(
        1,
        'An episode',
        trackedState: TrackedState.importBlocked,
        status: QueueStatus.completed,
        severity: QueueSeverity.warning,
        messages: ['No files found are eligible for import'],
      ),
    ];
    await open(tester);

    await tester.tap(find.text('A film'));
    await step(tester);

    expect(find.text('Downloading'), findsOneWidget);
    expect(find.text('50% · 1.5 GiB left'), findsOneWidget);
    expect(find.text('5 min remaining'), findsOneWidget);
    expect(find.text('WEBDL-1080p'), findsOneWidget);
    expect(find.text('Torrents'), findsOneWidget);
    expect(find.text('Films'), findsOneWidget);
    await app.stop(tester);
  });

  testWidgets('the details of a flagged entry give every reason and the '
      'state in words', (tester) async {
    await start(tester, others: ['Shows']);
    films.items = [entry(1, 'A film')];
    module.of('Shows').items = [
      entry(
        1,
        'An episode',
        trackedState: TrackedState.importBlocked,
        status: QueueStatus.completed,
        severity: QueueSeverity.warning,
        messages: ['No files found are eligible for import'],
      ),
    ];
    await open(tester);

    await tester.tap(find.text('An episode'));
    await step(tester);

    expect(find.text('Warning · Import blocked'), findsOneWidget);
    expect(find.text('No files found are eligible for import'), findsOneWidget);
    expect(find.text('WEBDL-1080p'), findsOneWidget);
    expect(find.text('Shows'), findsOneWidget);
    await app.stop(tester);
  });

  testWidgets('a stalled download reads as a warning, a healthy one does not', (
    tester,
  ) async {
    await start(tester);
    films.items = [
      entry(1, 'Healthy'),
      entry(
        2,
        'Stalled',
        status: QueueStatus.warning,
        messages: ['The download is stalled with no connections'],
      ),
    ];

    await open(tester);

    expect(
      find.text('Needs a look: The download is stalled with no connections'),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.warning_amber_outlined), findsOneWidget);
    expect(find.text('Ready in 5 min'), findsOneWidget);
    expect(find.text('Warning · Download client warning'), findsNothing);
    expect(find.text('Downloading'), findsNothing);
    await app.stop(tester);
  });

  testWidgets('names an anime episode by its absolute number and a daily one '
      'by its day, in the row of its entry', (tester) async {
    await start(tester, others: ['Shows']);
    films.items = [entry(1, 'A film')];
    module.of('Shows').items = [
      entry(
        1,
        '[Group] Anime - 01',
        episode: const QueueEpisode(
          seasonNumber: 1,
          episodeNumber: 13,
          seriesType: SeriesType.anime,
          absoluteEpisodeNumber: 1,
        ),
      ),
      entry(
        2,
        'Daily.2026.12.01',
        episode: QueueEpisode(
          seasonNumber: 31,
          episodeNumber: 136,
          seriesType: SeriesType.daily,
          airDay: DateTime.utc(2026, 12, 1),
        ),
      ),
      entry(
        3,
        'Standard.Show.1x02',
        episode: const QueueEpisode(seasonNumber: 1, episodeNumber: 2),
      ),
    ];

    await open(tester);

    expect(find.text('S01E13 · absolute 1'), findsOneWidget);
    expect(find.text('Tuesday, December 1, 2026 · S31E136'), findsOneWidget);
    expect(find.text('S01E02'), findsOneWidget);
    expect(find.text('[Group] Anime - 01'), findsOneWidget);
    expect(module.of('Shows').askedWithEpisodes, everyElement(isTrue));
    await app.stop(tester);
  });

  testWidgets('a movie entry shows the movie, its poster and the release', (
    tester,
  ) async {
    await start(tester);
    films.items = [
      entry(
        1,
        'Dune.2021.1080p.WEB-DL',
        itemRef: const ItemRef(
          instanceId: 'films',
          kind: MediaKind.movie,
          remoteId: 7,
        ),
        movie: const QueueMovie(title: 'Dune', year: 2021),
      ),
      entry(2, 'Unmatched.Release.2020'),
      entry(
        3,
        'Placeholder.2022.1080p',
        movie: const QueueMovie(title: 'Placeholder', year: 2022),
      ),
    ];

    await open(tester);

    final row = find.widgetWithText(ListTile, 'Dune (2021)');
    expect(row, findsOneWidget);
    expect(
      find.descendant(of: row, matching: find.text('Dune.2021.1080p.WEB-DL')),
      findsNothing,
    );
    expect(
      find.descendant(of: row, matching: find.text('Ready in 5 min')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: row, matching: find.byType(ArtworkThumbnail)),
      findsOneWidget,
    );
    final placeholder = find.widgetWithText(ListTile, 'Placeholder (2022)');
    expect(
      find.descendant(of: placeholder, matching: find.byType(ArtworkThumbnail)),
      findsOneWidget,
    );
    final unknown = find.widgetWithText(ListTile, 'Unmatched.Release.2020');
    expect(
      find.descendant(of: unknown, matching: find.byType(ArtworkThumbnail)),
      findsNothing,
    );
    await app.stop(tester);
  });

  testWidgets('a movie row is spoken with the movie title', (tester) async {
    final semantics = tester.ensureSemantics();
    await start(tester);
    films.items = [
      entry(1, 'Dune.2021.1080p', movie: const QueueMovie(title: 'Dune')),
    ];

    await open(tester);

    final row = tester.getSemantics(find.text('Dune'));
    expect(row, isSemantics(isButton: true));
    expect(row.label, 'Dune, 50 percent, Ready in 5 min');
    semantics.dispose();
    await app.stop(tester);
  });

  testWidgets('the details of a movie entry name the movie, indexer, '
      'languages and score', (tester) async {
    await start(tester);
    films.items = [
      entry(
        1,
        'Dune.2021.1080p.WEB-DL',
        movie: const QueueMovie(title: 'Dune', year: 2021),
        details: const QueueDetails(
          seriesTitle: 'Dune',
          indexer: 'An Indexer',
          languages: ['English'],
          customFormatScore: 25,
        ),
        itemRef: const ItemRef(
          instanceId: 'films',
          kind: MediaKind.movie,
          remoteId: 7,
        ),
      ),
    ];
    await open(tester);

    await tester.tap(find.text('Dune (2021)'));
    await step(tester);

    expect(find.text('Dune (2021)'), findsWidgets);
    expect(find.text('Dune.2021.1080p.WEB-DL'), findsOneWidget);
    expect(find.text('Movie'), findsOneWidget);
    expect(find.text('Series'), findsNothing);
    expect(find.text('An Indexer'), findsOneWidget);
    expect(find.text('English'), findsOneWidget);
    expect(find.text('25'), findsOneWidget);
    await app.stop(tester);
  });

  testWidgets('a movie row and its details pass at 320 dp and 200% text', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final semantics = tester.ensureSemantics();
    await start(tester, size: const Size(320, 568));
    films.items = [
      entry(
        1,
        'A.Very.Long.Release.Name.Of.A.Film.2021.2160p.UHD.BluRay.x265-GROUP',
        movie: const QueueMovie(
          title: 'A very long title of a movie with a long second part',
          year: 2021,
        ),
        details: const QueueDetails(
          seriesTitle: 'A very long title of a movie with a long second part',
          indexer: 'An Indexer',
          languages: ['English'],
          customFormatScore: 25,
        ),
      ),
    ];

    await open(tester);

    expect(tester.takeException(), isNull);
    expectTextFits(find.textContaining('A very long title of a movie'));
    expect(find.textContaining('A.Very.Long.Release.Name'), findsNothing);
    await expectAccessibleThroughout(tester);

    await tester.tap(find.textContaining('A very long title of a movie'));
    await step(tester);

    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(
      find.textContaining('A.Very.Long.Release.Name'),
      100,
      scrollable: find.byType(Scrollable).last,
    );
    expectTextFits(find.textContaining('A.Very.Long.Release.Name'));
    await expectAccessibleThroughout(tester);
    semantics.dispose();
    await app.stop(tester);
  });

  testWidgets('an album entry shows artist and album, its cover and the '
      'release', (tester) async {
    await start(tester);
    films.items = [
      entry(
        1,
        'Artist.Name-Album.Title-2020-FLAC',
        itemRef: const ItemRef(
          instanceId: 'films',
          kind: MediaKind.album,
          remoteId: 7,
        ),
        album: const QueueAlbum(title: 'Album Title', artist: 'Artist Name'),
      ),
      entry(2, 'Unmatched.Release-FLAC'),
    ];

    await open(tester);

    final row = find.widgetWithText(ListTile, 'Artist Name - Album Title');
    expect(row, findsOneWidget);
    expect(
      find.descendant(
        of: row,
        matching: find.text('Artist.Name-Album.Title-2020-FLAC'),
      ),
      findsNothing,
    );
    expect(
      find.descendant(of: row, matching: find.byType(CoverThumbnail)),
      findsOneWidget,
    );
    expect(tester.getSize(find.byType(CoverThumbnail)).aspectRatio, 1);
    final unknown = find.widgetWithText(ListTile, 'Unmatched.Release-FLAC');
    expect(unknown, findsOneWidget);
    expect(
      find.descendant(of: unknown, matching: find.byType(CoverThumbnail)),
      findsNothing,
    );
    await app.stop(tester);
  });

  testWidgets('an album row is spoken with artist and album', (tester) async {
    final semantics = tester.ensureSemantics();
    await start(tester);
    films.items = [
      entry(
        1,
        'Artist.Name-Album.Title-2020-FLAC',
        album: const QueueAlbum(title: 'Album Title', artist: 'Artist Name'),
      ),
    ];

    await open(tester);

    final row = tester.getSemantics(find.text('Artist Name - Album Title'));
    expect(row, isSemantics(isButton: true));
    expect(row.label, 'Artist Name - Album Title, 50 percent, Ready in 5 min');
    semantics.dispose();
    await app.stop(tester);
  });

  testWidgets('the details of an album entry name the artist, indexer and '
      'score', (tester) async {
    await start(tester);
    films.items = [
      entry(
        1,
        'Artist.Name-Album.Title-2020-FLAC',
        parent: const ItemRef(
          instanceId: 'films',
          kind: MediaKind.artist,
          remoteId: 3,
        ),
        album: const QueueAlbum(title: 'Album Title', artist: 'Artist Name'),
        details: const QueueDetails(
          seriesTitle: 'Artist Name',
          indexer: 'An Indexer',
          customFormatScore: 25,
        ),
      ),
    ];
    await open(tester);

    await tester.tap(find.text('Artist Name - Album Title'));
    await step(tester);

    expect(find.text('Artist Name - Album Title'), findsWidgets);
    expect(find.text('Artist.Name-Album.Title-2020-FLAC'), findsOneWidget);
    expect(find.text('Artist'), findsOneWidget);
    expect(find.text('Artist Name'), findsOneWidget);
    expect(find.text('Series'), findsNothing);
    expect(find.text('An Indexer'), findsOneWidget);
    expect(find.text('25'), findsOneWidget);
    await app.stop(tester);
  });

  testWidgets('an album row and its details pass at 320 dp and 200% text', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final semantics = tester.ensureSemantics();
    await start(tester, size: const Size(320, 568));
    films.items = [
      entry(
        1,
        'A.Very.Long.Artist-A.Very.Long.Album.Title-2021-FLAC-GROUP',
        album: const QueueAlbum(
          title: 'Large Album With Long Title Parts',
          artist: 'Four Long Name Bands',
        ),
        details: const QueueDetails(
          seriesTitle: 'Four Long Name Bands',
          indexer: 'An Indexer',
          customFormatScore: 25,
        ),
      ),
    ];

    await open(tester);

    expect(tester.takeException(), isNull);
    expectTextFits(find.textContaining('Four Long Name'));
    expect(find.textContaining('A.Very.Long.Artist'), findsNothing);
    await expectAccessibleThroughout(tester);

    await tester.tap(find.textContaining('Four Long Name'));
    await step(tester);

    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(
      find.textContaining('A.Very.Long.Artist'),
      100,
      scrollable: find.byType(Scrollable).last,
    );
    expectTextFits(find.textContaining('A.Very.Long.Artist'));
    await expectAccessibleThroughout(tester);
    semantics.dispose();
    await app.stop(tester);
  });

  final bookCover = [
    MediaImage(
      type: MediaImageType.cover,
      remoteUrl: Uri.parse('https://images.invalid/book.jpg'),
    ),
  ];

  testWidgets('a book entry shows author and book, its cover and the '
      'release', (tester) async {
    await start(tester);
    films.items = [
      entry(
        1,
        'Author.Name-Book.Title-EPUB',
        itemRef: const ItemRef(
          instanceId: 'films',
          kind: MediaKind.book,
          remoteId: 7,
        ),
        book: QueueBook(
          title: 'Book Title',
          author: 'Author Name',
          images: bookCover,
        ),
      ),
      entry(2, 'Unmatched.Release-EPUB'),
    ];

    await open(tester);

    final row = find.widgetWithText(ListTile, 'Author Name - Book Title');
    expect(
      find.descendant(
        of: row,
        matching: find.text('Author.Name-Book.Title-EPUB'),
      ),
      findsNothing,
    );
    final cover = find.descendant(
      of: row,
      matching: find.byType(PosterThumbnail),
    );
    expect(cover, findsOneWidget);
    expect(tester.getSize(cover).aspectRatio, lessThan(1));
    final unknown = find.widgetWithText(ListTile, 'Unmatched.Release-EPUB');
    expect(
      find.descendant(of: unknown, matching: find.byType(PosterThumbnail)),
      findsNothing,
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 11));
    await app.stop(tester);
  });

  testWidgets('a book row and its details name the author, show the cover '
      'and pass at 320 dp and 200% text', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final semantics = tester.ensureSemantics();
    await start(tester, size: const Size(320, 568));
    films.items = [
      entry(
        1,
        'A.Very.Long.Author-A.Very.Long.Book.Title-EPUB-GROUP',
        book: QueueBook(
          title: 'A Large Book With Long Title Parts',
          author: 'An Author With Several Names',
          images: bookCover,
        ),
        parent: const ItemRef(
          instanceId: 'films',
          kind: MediaKind.author,
          remoteId: 3,
        ),
        details: const QueueDetails(
          seriesTitle: 'An Author With Several Names',
        ),
      ),
    ];

    await open(tester);

    expect(tester.takeException(), isNull);
    expectTextFits(find.textContaining('An Author With'));
    await expectAccessibleThroughout(tester);

    await tester.tap(find.textContaining('An Author With'));
    await step(tester);

    expect(find.byType(PosterThumbnail), findsOneWidget);
    expect(find.text('Series', skipOffstage: false), findsNothing);
    await tester.scrollUntilVisible(
      find.text('Author'),
      100,
      scrollable: find.byType(Scrollable).last,
    );
    expect(tester.takeException(), isNull);
    await expectAccessibleThroughout(tester);
    semantics.dispose();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 11));
    await app.stop(tester);
  });

  for (final (kind, label) in [
    (MediaKind.author, 'Author'),
    (MediaKind.artist, 'Artist'),
    (MediaKind.series, 'Series'),
  ]) {
    testWidgets('an entry of a ${kind.name} alone is labelled $label', (
      tester,
    ) async {
      await start(tester);
      films.items = [
        entry(
          1,
          'Some.Release',
          parent: ItemRef(instanceId: 'films', kind: kind, remoteId: 3),
          details: const QueueDetails(seriesTitle: 'Their Name'),
        ),
      ];
      await open(tester);

      await tester.tap(find.text('Some.Release'));
      await step(tester);

      expect(find.text(label), findsOneWidget);
      expect(find.text('Their Name'), findsOneWidget);
      for (final other in ['Author', 'Artist', 'Series']) {
        if (other != label) expect(find.text(other), findsNothing);
      }
      await app.stop(tester);
    });
  }

  testWidgets('a row is a button to a screen reader, not a progress bar', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await start(tester);
    films.items = [entry(1, 'A film')];

    await open(tester);

    final row = tester.getSemantics(find.text('A film'));
    expect(row, isSemantics(isButton: true));
    expect(row.getSemanticsData().role, isNot(SemanticsRole.progressBar));
    expect(row.label, 'A film, 50 percent, Ready in 5 min');
    semantics.dispose();
    await app.stop(tester);
  });

  testWidgets('says when nothing is queued', (tester) async {
    await start(tester);

    await open(tester);

    expect(find.text('Nothing is downloading.'), findsOneWidget);
    await app.stop(tester);
  });

  testWidgets('reads again every few seconds, on every screen, for the badge', (
    tester,
  ) async {
    await start(tester);
    films.items = [entry(1, 'A film')];
    await app.pump(tester);
    await go(tester, 'More');
    var before = films.reads;
    await tester.pump(interval);
    expect(films.reads, before + 1, reason: 'the badge needs it on More');
    await tester.pump(interval);
    expect(films.reads, before + 2);

    await go(tester, 'Activity');
    before = films.reads;
    await tester.pump(interval);
    expect(films.reads, before + 1);

    await tester.tap(find.text('History'));
    await step(tester);
    before = films.reads;
    await tester.pump(interval);
    expect(films.reads, before + 1, reason: 'the badge needs it on History');

    await tester.tap(find.text('Queue'));
    await step(tester);
    await app.stop(tester);
    final stopped = films.reads;
    await tester.pump(interval * 3);
    expect(films.reads, stopped);
  });

  testWidgets('stops under another page, not under a dialog', (tester) async {
    await start(tester);
    films.items = [entry(1, 'A film')];
    await open(tester);

    await chooseFromMore(tester, 'Select');
    await tester.tap(find.text('A film'));
    await step(tester);
    await tester.tap(button('Remove selected'));
    await step(tester);
    var reads = films.reads;
    await tester.pump(interval);
    expect(films.reads, reads + 1, reason: 'a dialog covers nothing');
    await confirm(tester, 'Cancel');

    unawaited(app.services.navigator.router!.push<void>('/search'));
    await step(tester);
    reads = films.reads;
    await tester.pump(interval * 3);
    expect(films.reads, reads);

    app.services.navigator.router!.pop();
    await step(tester);
    expect(films.reads, reads + 1);
    await app.stop(tester);
  });

  testWidgets('stops in the background and catches up on return', (
    tester,
  ) async {
    await start(tester);
    films.items = [entry(1, 'A film', status: QueueStatus.delayed)];
    await open(tester);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    var reads = films.reads;
    await tester.pump(interval);
    expect(films.reads, reads + 1, reason: 'inactive is still on screen');

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await step(tester);
    reads = films.reads;
    await tester.pump(interval * 5);
    expect(films.reads, reads);

    films.readGate = Completer();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await step(tester);
    expect(films.reads, reads + 1);
    expect(find.textContaining('Saved data from'), findsOneWidget);
    expect(enabled(tester, 'Grab now'), isFalse);

    films.readGate!.complete();
    await step(tester);
    expect(find.textContaining('Saved data from'), findsNothing);
    expect(enabled(tester, 'Grab now'), isTrue);
    await app.stop(tester);
  });

  testWidgets('a failing instance hides nothing and its entries go stale', (
    tester,
  ) async {
    await start(tester, others: ['Shows']);
    films.items = [entry(1, 'A film', status: QueueStatus.delayed)];
    final shows = module.of('Shows')..failure = const Unreachable();

    await open(tester);

    expect(find.text('A film'), findsOneWidget);
    expect(find.text('Shows'), findsOneWidget);
    expect(find.textContaining('did not answer'), findsOneWidget);
    expect(enabled(tester, 'Grab now'), isTrue);

    shows
      ..failure = null
      ..items = [entry(2, 'An episode')];
    await tester.tap(button('Retry'));
    await step(tester);
    expect(find.text('An episode'), findsOneWidget);
    expect(find.textContaining('did not answer'), findsNothing);

    films.failure = const ServerError(statusCode: 500);
    await tester.pump(interval);
    await step(tester);
    expect(find.text('A film'), findsOneWidget, reason: 'kept');
    expect(find.textContaining('Saved data from'), findsOneWidget);
    expect(find.textContaining('error 500'), findsOneWidget);
    expect(enabled(tester, 'Grab now'), isFalse);

    await chooseFromMore(tester, 'Select');
    await tester.tap(find.text('A film'));
    await step(tester);
    expect(enabled(tester, 'Remove selected'), isFalse);
    await app.stop(tester);
  });

  testWidgets('a failing instance is asked less often', (tester) async {
    await start(tester);
    films.failure = const Unreachable();
    await open(tester);
    expect(films.reads, 1);

    await tester.pump(interval);
    expect(films.reads, 1);
    await tester.pump(interval);
    expect(films.reads, 2);
    await app.stop(tester);
  });

  testWidgets('a slow instance holds up nobody and is not asked twice', (
    tester,
  ) async {
    await start(tester, others: ['Shows']);
    films.items = [entry(1, 'A film')];
    final shows = module.of('Shows')..readGate = Completer();

    await tester.pumpWidget(ArrClientApp(services: app.services));
    await step(tester);
    await go(tester, 'Activity');
    await tester.pump(interval);
    await tester.pump(interval);

    expect(find.text('A film'), findsOneWidget);
    expect(films.reads, 3);
    expect(shows.reads, 1);
    shows.readGate!.complete();
    await step(tester);
    await app.stop(tester);
  });

  testWidgets('an instance whose sign-in was rejected is not read', (
    tester,
  ) async {
    await start(tester);
    final id = app.services.registry.scope!.instances.single.instance.id;
    await app.services.profiles.markAuthFailed(id);
    await app.services.registry.refresh();

    await open(tester);
    await tester.pump(interval * 10);

    expect(films.reads, 0);
    expect(find.textContaining('The API key was rejected'), findsOneWidget);
    expect(find.textContaining('token or login'), findsNothing);

    await app.services.profiles.retryAuth(id);
    await app.services.registry.refresh();
    await step(tester);
    expect(films.reads, 1);
    await app.stop(tester);
  });

  testWidgets('a download that will not import, or the client refused, is '
      'named by what it is', (tester) async {
    await start(tester);
    films.items = [
      entry(
        1,
        'Unparsed',
        severity: QueueSeverity.warning,
        messages: ['Unable to parse episodes from title'],
      ),
      entry(2, 'Refused', status: QueueStatus.failed),
      entry(3, 'Waiting', status: QueueStatus.downloadClientUnavailable),
      entry(4, 'Spare', status: QueueStatus.fallback),
    ];

    await open(tester);

    expect(
      find.text('Needs a look: Unable to parse episodes from title'),
      findsOneWidget,
    );
    expect(find.text('Needs a look: Failed'), findsOneWidget);
    expect(
      find.text('Needs a look: Download client unavailable'),
      findsOneWidget,
    );
    await tester.scrollUntilVisible(
      find.text('Waiting as a fallback'),
      100,
      scrollable: find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(find.text('Waiting as a fallback'), findsOneWidget);
    await app.stop(tester);
  });

  testWidgets('a stalled row and its details say the same, at 320 dp and 200% '
      'text', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final semantics = tester.ensureSemantics();
    await start(tester, size: const Size(320, 568));
    films.items = [
      entry(
        2,
        'Stalled',
        status: QueueStatus.warning,
        messages: ['The download is stalled with no connections'],
      ),
      entry(1, 'Healthy'),
    ];

    await open(tester);

    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(
      find.text('Stalled'),
      100,
      scrollable: find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(
      find.text('Needs a look: The download is stalled with no connections'),
      findsOneWidget,
    );
    await expectAccessibleThroughout(tester);

    await tester.tap(find.text('Stalled'));
    await step(tester);

    expect(tester.takeException(), isNull);
    expect(find.text('Warning · Download client warning'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('The download is stalled with no connections'),
      100,
    );
    await expectAccessibleThroughout(tester);
    semantics.dispose();
    await app.stop(tester);
  });

  testWidgets('details give every reason in full', (tester) async {
    await start(tester);
    films.items = [
      entry(
        1,
        'A film',
        status: QueueStatus.completed,
        trackedState: TrackedState.importPending,
        severity: QueueSeverity.warning,
        needsManualImport: true,
        messages: ['The first reason', 'The second reason'],
      ),
    ];
    await open(tester);

    await tester.tap(find.text('A film'));
    await step(tester);

    expect(find.text('Queue entry'), findsOneWidget);
    expect(find.text('The first reason'), findsOneWidget);
    expect(find.text('The second reason'), findsOneWidget);
    expect(find.textContaining('waiting for a manual import'), findsOneWidget);
    expect(find.textContaining('web interface of'), findsOneWidget);
    expect(find.text('Import files'), findsNothing);
    expect(find.text('Torrent'), findsOneWidget);
    final reads = films.reads;
    await tester.pump(interval);
    expect(films.reads, reads + 1, reason: 'details are read too');

    films.items = [];
    await tester.pump(interval);
    await step(tester);
    expect(find.text('This entry is no longer in the queue.'), findsOneWidget);
    await app.stop(tester);
  });

  testWidgets('a removal is confirmed with what it does, then sent once', (
    tester,
  ) async {
    await start(tester);
    films
      ..items = [entry(1, 'A film', status: QueueStatus.failed)]
      ..writeGate = Completer();
    await open(tester);

    await askToRemove(tester, 'A film');

    expect(find.text('Remove from the queue?'), findsOneWidget);
    expect(find.textContaining('cannot be undone'), findsOneWidget);
    expect(
      find.text(
        'The download and its files are deleted from the download client.',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('may be grabbed again'), findsOneWidget);
    expect(find.text('Search for a replacement'), findsNothing);
    await tick(tester, 'Block this release');
    expect(find.textContaining('added to the blocklist'), findsOneWidget);
    expect(
      find.textContaining('settings may still prevent that'),
      findsOneWidget,
    );

    await confirm(tester, 'Remove from queue');

    expect(films.writes, ['remove 1 client=true blocklist=true search=true']);
    expect(find.byType(SnackBar), findsNothing, reason: 'not yet accepted');
    expect(
      tester.widget<OutlinedButton>(find.byType(OutlinedButton)).enabled,
      isFalse,
    );

    films.items = [];
    films.writeGate!.complete();
    await step(tester);

    expect(find.text('Films accepted the removal.'), findsOneWidget);
    expect(find.text('This entry is no longer in the queue.'), findsOneWidget);
    expect(films.writes, hasLength(1));
    await app.stop(tester);
  });

  testWidgets('cancelling a removal sends nothing', (tester) async {
    await start(tester);
    films.items = [entry(1, 'A film')];
    await open(tester);

    await askToRemove(tester, 'A film');
    await confirm(tester, 'Cancel');

    expect(films.writes, isEmpty);
    await app.stop(tester);
  });

  testWidgets('the choices not taken are sent and described', (tester) async {
    await start(tester);
    films.items = [entry(1, 'A film')];
    await open(tester);
    await askToRemove(tester, 'A film');

    await tick(tester, 'Remove from the download client');
    expect(find.textContaining('stays in the download client'), findsOneWidget);
    await tick(tester, 'Block this release');
    await tick(tester, 'Search for a replacement');
    expect(find.text('No replacement search is asked for.'), findsOneWidget);
    await confirm(tester, 'Remove from queue');

    expect(films.writes, ['remove 1 client=false blocklist=true search=false']);
    await app.stop(tester);
  });

  testWidgets('an unknown outcome is reported, read again and not resent', (
    tester,
  ) async {
    await start(tester);
    films
      ..items = [entry(1, 'A film')]
      ..answer = const Err(OutcomeUnknown());
    await open(tester);
    await askToRemove(tester, 'A film');
    final reads = films.reads;

    await confirm(tester, 'Remove from queue');
    await tester.pump(const Duration(minutes: 1));

    expect(
      find.textContaining('Films: The change may or may not have reached'),
      findsOneWidget,
    );
    expect(films.reads, greaterThan(reads));
    expect(films.writes, hasLength(1));
    await app.stop(tester);
  });

  testWidgets('a refused removal says why and is not sent again', (
    tester,
  ) async {
    await start(tester);
    films
      ..items = [entry(1, 'A film')]
      ..answer = const Err(Forbidden());
    await open(tester);
    await askToRemove(tester, 'A film');

    await confirm(tester, 'Remove from queue');
    await tester.pump(const Duration(minutes: 1));

    expect(find.textContaining('Films: The server does not allow'), findsOne);
    expect(find.textContaining('accepted'), findsNothing);
    expect(films.writes, hasLength(1));
    await app.stop(tester);
  });

  testWidgets('several instances are removed from in one confirmation', (
    tester,
  ) async {
    await start(tester, others: ['Shows']);
    films.items = [entry(1, 'A film')];
    final shows = module.of('Shows')
      ..items = [
        entry(1, 'Season pack', downloadId: 'pack'),
        entry(2, 'Season pack', downloadId: 'pack'),
        entry(3, 'Season pack', downloadId: 'pack'),
      ]
      ..answer = const Err(Unreachable());
    await open(tester);

    await chooseFromMore(tester, 'Select');
    await tester.tap(find.text('A film'));
    await tester.tap(find.text('Season pack').at(0));
    await tester.tap(find.text('Season pack').at(1));
    await step(tester);
    expect(find.text('3 selected'), findsOneWidget);
    await tester.tap(button('Remove selected'));
    await step(tester);

    expect(find.text('Remove 3 entries from the queue?'), findsOneWidget);
    expect(
      find.text('A film (Films)\nSeason pack (Shows)\nSeason pack (Shows)'),
      findsOneWidget,
    );
    expect(
      find.textContaining('1 other queue entry shares a download'),
      findsOneWidget,
    );
    await confirm(tester, 'Remove 3 entries');

    expect(films.writes, ['remove 1 client=true blocklist=false search=false']);
    expect(shows.writes, [
      'removeMany [1, 2] client=true blocklist=false search=false',
    ]);
    expect(find.textContaining('Shows: The server did not answer'), findsOne);
    expect(moreButton, findsOneWidget, reason: 'no longer selecting');
    expect(find.text('Remove selected'), findsNothing);
    await app.stop(tester);
  });

  testWidgets('says what removing many does before naming them', (
    tester,
  ) async {
    await start(tester, size: const Size(360, 800));
    films.items = [
      for (var i = 1; i <= 12; i++)
        entry(i, 'A film with a long release name $i 1080p WEB-DL group'),
    ];
    await open(tester);
    await chooseFromMore(tester, 'Select');
    for (var i = 1; i <= 3; i++) {
      await tester.tap(find.textContaining('release name $i 1080p'));
    }
    await step(tester);
    await tester.tap(button('Remove selected'));
    await step(tester);

    final view = tester.getRect(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(SingleChildScrollView),
      ),
    );
    final consequence = tester.getRect(find.textContaining('cannot be undone'));
    expect(consequence.top, greaterThanOrEqualTo(view.top));
    expect(consequence.bottom, lessThanOrEqualTo(view.bottom));
    expect(find.text('3 entries, listed below'), findsOneWidget);
    await app.stop(tester);
  });

  testWidgets('long press selects and back stops selecting', (tester) async {
    await start(tester);
    films.items = [entry(1, 'A film')];
    await open(tester);

    await tester.longPress(find.text('A film'));
    await step(tester);
    expect(find.text('1 selected'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await step(tester);
    expect(find.text('1 selected'), findsNothing);
    expect(find.text('A film'), findsOneWidget);
    await app.stop(tester);
  });

  for (final cover in covers) {
    testWidgets('back is kept by the selection after ${cover.name} closes', (
      tester,
    ) async {
      final told = recordBackHandling(tester);
      await start(tester);
      films.items = [entry(1, 'A film'), entry(2, 'Another film')];
      await open(tester);
      await tester.longPress(find.text('A film'));
      await step(tester);
      expect(find.text('1 selected'), findsOneWidget);
      expect(told.last, isTrue);

      await coverAndClose(tester, find.text('Another film'), cover);

      expect(told.last, isTrue);
      await tester.binding.handlePopRoute();
      await step(tester);
      expect(find.text('1 selected'), findsNothing);
      expect(told.last, isFalse);
      await app.stop(tester);
    });
  }

  testWidgets('entries that leave while confirming are not sent', (
    tester,
  ) async {
    await start(tester);
    films.items = [entry(1, 'A film')];
    await open(tester);
    await askToRemove(tester, 'A film');

    films.items = [];
    await tester.pump(interval);
    await step(tester);
    await confirm(tester, 'Remove from queue');

    expect(films.writes, isEmpty);
    expect(find.textContaining('nothing was sent'), findsOneWidget);
    await app.stop(tester);
  });

  testWidgets('nothing is sent for a service removed while confirming', (
    tester,
  ) async {
    await start(tester, others: ['Shows']);
    films.items = [entry(1, 'A film')];
    await open(tester);
    await tester.longPress(find.text('A film'));
    await step(tester);
    await tester.tap(button('Remove selected'));
    await step(tester);

    final id = app.services.registry.scope!.instances.first.instance.id;
    await app.services.profiles.deleteInstance(id);
    await app.services.registry.refresh();
    await step(tester);
    await confirm(tester, 'Remove from queue');

    expect(films.writes, isEmpty);
    expect(
      find.text(
        'Films: nothing was sent, as the service was changed meanwhile.',
      ),
      findsOneWidget,
    );
    await app.stop(tester);
  });

  testWidgets('a waiting release has nothing to remove from a client', (
    tester,
  ) async {
    await start(tester);
    films.items = [entry(1, 'A film', status: QueueStatus.delayed)];
    await open(tester);
    expect(
      find.text('Waiting for a release, grabbed in 5 min'),
      findsOneWidget,
    );
    expect(find.byType(LinearProgressIndicator), findsNothing);

    await askToRemove(tester, 'A film');

    expect(find.textContaining('Nothing has been downloaded'), findsOneWidget);
    expect(find.text('Remove from the download client'), findsNothing);
    await tick(tester, 'Block this release');
    expect(find.text('Search for a replacement'), findsNothing);
    await confirm(tester, 'Remove from queue');
    expect(films.writes, ['remove 1 client=false blocklist=true search=false']);
    await app.stop(tester);
  });

  QueueItem waiting(int id, {String title = 'Delayed pack', int series = 1}) =>
      entry(
        id,
        title,
        status: QueueStatus.delayed,
        parent: ItemRef(
          instanceId: 'films',
          kind: MediaKind.series,
          remoteId: series,
        ),
      );

  testWidgets('removing one episode of a waiting pack says all go', (
    tester,
  ) async {
    await start(tester);
    films
      ..items = [waiting(1), waiting(2)]
      ..writeGate = Completer();
    await open(tester);

    await tester.tap(find.text('Delayed pack').first);
    await step(tester);
    expect(
      find.text('1 other queue entry waits for the same release.'),
      findsOneWidget,
    );
    expect(find.textContaining('shares'), findsNothing);
    await tester.ensureVisible(button('Remove from queue'));
    await step(tester);
    await tester.tap(button('Remove from queue'));
    await step(tester);
    expect(
      find.textContaining(
        '1 other queue entry waits for the same release as this selection',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('shares a download'), findsNothing);
    await confirm(tester, 'Remove from queue');
    expect(films.writes, [
      'remove 1 client=false blocklist=false search=false',
    ]);

    app.services.navigator.router!.pop();
    await step(tester);
    for (final grab in tester.widgetList<TextButton>(button('Grab now'))) {
      expect(grab.enabled, isFalse);
    }
    films.writeGate!.complete();
    await step(tester);
    await app.stop(tester);
  });

  testWidgets('a waiting pack is named once among several removals', (
    tester,
  ) async {
    await start(tester);
    films.items = [
      waiting(1),
      waiting(2),
      waiting(3, series: 2),
      entry(4, 'A film'),
    ];
    await open(tester);

    await chooseFromMore(tester, 'Select');
    for (var i = 0; i < 3; i++) {
      final row = find.text('Delayed pack').at(i);
      await tester.ensureVisible(row);
      await step(tester);
      await tester.tap(row);
    }
    await tester.ensureVisible(find.text('A film'));
    await step(tester);
    await tester.tap(find.text('A film'));
    await step(tester);
    await tester.ensureVisible(button('Remove selected'));
    await step(tester);
    await tester.tap(button('Remove selected'));
    await step(tester);

    expect(find.textContaining('removed with it'), findsNothing);
    expect(
      find.text('Waiting releases get no replacement search.'),
      findsNothing,
    );
    await tick(tester, 'Block this release');
    expect(
      find.text('Waiting releases get no replacement search.'),
      findsOneWidget,
    );
    expect(find.textContaining('only if the server grabbed it'), findsOne);
    await confirm(tester, 'Remove 4 entries');

    expect(films.writes, [
      'removeMany [1, 3, 4] client=true blocklist=true search=true',
    ]);
    await app.stop(tester);
  });

  testWidgets('a waiting pack cannot be grabbed twice', (tester) async {
    await start(tester);
    films
      ..items = [waiting(1), waiting(2)]
      ..writeGate = Completer();
    await open(tester);

    await tester.tap(button('Grab now').first);
    await step(tester);

    for (final grab in tester.widgetList<TextButton>(button('Grab now'))) {
      expect(grab.enabled, isFalse);
    }
    films.writeGate!.complete();
    await step(tester);
    expect(films.writes, ['grab 1']);
    await app.stop(tester);
  });

  for (final latched in [true, false]) {
    testWidgets('Retry after a rejected sign-in tries once ($latched)', (
      tester,
    ) async {
      await start(tester);
      films.failure = const AuthFailed();
      final id = app.services.registry.scope!.instances.single.instance.id;
      if (latched) {
        await app.services.profiles.markAuthFailed(id);
        await app.services.registry.refresh();
      }
      await open(tester);
      final reads = films.reads;
      expect(reads, latched ? 0 : 1);

      films
        ..failure = null
        ..items = [entry(1, 'A film')];
      await tester.tap(button('Retry'));
      await step(tester);

      expect(films.reads, reads + 1);
      expect(find.text('A film'), findsOneWidget);
      final saved = await tester.runAsync(
        () => app.services.profiles.instance(id),
      );
      expect(saved!.authFailed, isFalse);
      await app.stop(tester);
    });
  }

  testWidgets('grabs a delayed entry once', (tester) async {
    await start(tester);
    films
      ..items = [
        entry(1, 'A film', status: QueueStatus.delayed),
        entry(2, 'Another'),
      ]
      ..writeGate = Completer();
    await open(tester);
    expect(find.text('Grab now'), findsOneWidget);

    await tester.tap(button('Grab now'));
    await step(tester);
    expect(enabled(tester, 'Grab now'), isFalse);
    await tester.tap(button('Grab now'));
    expect(find.byType(SnackBar), findsNothing);
    films.writeGate!.complete();
    await step(tester);

    expect(films.writes, ['grab 1']);
    expect(find.text('Films accepted the grab.'), findsOneWidget);
    await app.stop(tester);
  });

  testWidgets('an answer from before a change is not shown after it', (
    tester,
  ) async {
    await start(tester);
    films.items = [entry(1, 'A film', status: QueueStatus.delayed)];
    await open(tester);

    final old = films.readGate = Completer();
    await tester.pump(interval);
    final reads = films.reads;
    await tester.tap(button('Grab now'));
    await step(tester);
    expect(enabled(tester, 'Grab now'), isFalse, reason: 'not read since');
    films.readGate = null;
    old.complete();
    await step(tester);

    expect(films.reads, reads + 1);
    expect(enabled(tester, 'Grab now'), isTrue);
    await app.stop(tester);
  });

  testWidgets('pulling down reads again', (tester) async {
    await start(tester);
    films.items = [entry(1, 'A film')];
    await open(tester);
    final reads = films.reads;

    await tester.fling(find.text('A film'), const Offset(0, 400), 1000);
    await step(tester);
    await step(tester);

    expect(films.reads, reads + 1);
    await app.stop(tester);
  });

  testWidgets('another profile does not see the entries', (tester) async {
    await start(tester);
    films.items = [entry(1, 'A film')];
    final away = await app.addProfile('Away');
    await app.add(module, 'Elsewhere', profileId: away);
    module.of('Elsewhere').items = [entry(1, 'Another film')];
    await open(tester);

    await app.services.registry.switchTo(away);
    await step(tester);
    await go(tester, 'Activity');

    expect(find.text('A film'), findsNothing);
    expect(find.text('Another film'), findsOneWidget);
    await app.stop(tester);
  });

  for (final size in [const Size(320, 568), const Size(800, 400)]) {
    testWidgets('is usable at 200% text on $size', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final semantics = tester.ensureSemantics();
      await start(tester, others: ['Shows'], size: size);
      films.items = [
        entry(
          1,
          'A film with a very long release name 2026 1080p WEB-DL group',
          status: QueueStatus.delayed,
          severity: QueueSeverity.error,
          messages: ['A long reason that has to wrap over several lines'],
        ),
      ];
      module.of('Shows').failure = const Unreachable();
      await app.pump(tester);
      app.services.navigator.router!.go('/activity');
      await step(tester);

      expect(tester.takeException(), isNull);
      await expectAccessibleThroughout(tester);

      final title = find.textContaining('A film with');
      await tester.scrollUntilVisible(
        title,
        100,
        scrollable: find
            .descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await step(tester);
      await tester.tap(title);
      await step(tester);
      expect(tester.takeException(), isNull);
      await tester.scrollUntilVisible(
        button('Remove from queue'),
        100,
        scrollable: find.byType(Scrollable).last,
      );
      await step(tester);
      await expectAccessibleThroughout(tester);
      await tester.tap(button('Remove from queue'));
      await step(tester);
      expect(tester.takeException(), isNull);
      await tick(tester, 'Block this release');
      expect(tester.takeException(), isNull);
      semantics.dispose();
      await app.stop(tester);
    });
  }
}
