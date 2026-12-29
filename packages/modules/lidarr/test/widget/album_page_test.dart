import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lidarr/src/screens/album_track_row.dart';
import 'package:lidarr/src/screens/track_file_card.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';
import 'artist_screens_test.dart' show named;
import 'support.dart';

const _longPath =
    '/music/An Artist With A Very Long Name Indeed/'
    'An_album_with_a_remarkably_long_title_without_spaces_at_all/'
    '01-An_equally_long_track_title_that_goes_on_and_on.flac';

const _path = '/redacted/175.mp3';

const _change = 'Change the quality of the file of Song 1';

const _longEdition =
    'An Anniversary Edition With A Remarkably Long Name '
    'And_one_very_long_word_without_any_spaces_in_it_at_all';

const _reason = 'redacted-153';

Future<Result<ServiceResponse, HttpError>?> _refusal(WidgetTester tester) =>
    tester.runAsync(() => refusedAsRecorded('trackfile_editor_refused'));

class _Server extends FakeLidarr {
  Completer<void>? hold;

  Completer<void>? holdReread;

  @override
  Future<Result<ServiceResponse, HttpError>> send(
    ServiceRequest request,
  ) async {
    if (request.method != HttpMethod.get) await hold?.future;
    if (request.method == HttpMethod.get && writes.isNotEmpty) {
      await holdReread?.future;
    }
    return super.send(request);
  }
}

void _fits(Finder text) {
  expect(text, findsWidgets);
  for (final element in text.evaluate()) {
    final paragraph = element.renderObject;
    if (paragraph is! RenderParagraph) continue;
    for (final word in RegExp(
      r'\S+',
    ).allMatches(paragraph.text.toPlainText())) {
      for (final box in paragraph.getBoxesForSelection(
        TextSelection(baseOffset: word.start, extentOffset: word.end),
      )) {
        expect(box.right, lessThanOrEqualTo(paragraph.size.width + 0.5));
      }
    }
  }
}

void main() {
  late _Server server;
  late Screens screens;

  setUp(() {
    server = named(_Server()) as _Server;
    byId(server.albums, 1)
      ..['genres'] = ['Trip hop', 'Electronic']
      ..['links'] = [
        {'name': 'musicbrainz', 'url': 'https://redacted.invalid/mb'},
      ];
    final releases = (byId(server.albums, 1)['releases']! as List<Object?>)
        .cast<Map<String, Object?>>();
    releases[0]
      ..['title'] = 'First'
      ..['format'] = 'CD';
    releases[1]
      ..['title'] = 'First'
      ..['disambiguation'] = 'remaster'
      ..['format'] = 'Vinyl';
    screens = Screens(server: server);
  });

  void size(WidgetTester tester, [Size size = const Size(400, 6000)]) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  final fileRows = find.byWidgetPredicate(
    (widget) => widget is AlbumTrackRow && widget.track.file != null,
  );

  Future<void> open(
    WidgetTester tester, {
    double textScale = 1,
    bool files = true,
  }) async {
    await screens.open(
      tester,
      screens.harness.library.detailRoute(albumRef(1)),
      textScale: textScale,
    );
    if (!files) return;
    final count = fileRows.evaluate().length;
    for (var index = 0; index < count; index++) {
      await tester.tap(fileRows.at(index));
      await tester.pumpAndSettle();
    }
  }

  List<String> written() => [
    for (final request in server.writes)
      '${request.method.name} ${request.path.replaceFirst('api/v1/', '')}',
  ];

  int reads(String path) => server.requests
      .where(
        (request) =>
            request.method == HttpMethod.get && request.path == 'api/v1/$path',
      )
      .length;

  Finder card() => find.byType(TrackFileCard).first;

  Finder changeButton() => find.descendant(
    of: card(),
    matching: find.widgetWithText(TextButton, 'Change quality'),
  );

  VoidCallback? press(WidgetTester tester) =>
      tester.widget<TextButton>(changeButton()).onPressed;

  Finder editionButton() =>
      find.widgetWithText(OutlinedButton, 'Change edition');

  Future<void> pickQuality(WidgetTester tester, String name) async {
    await tester.tap(find.byType(DropdownButtonFormField<int>));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text(name),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(name).last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.widgetWithText(FilledButton, 'Review change'),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Review change'));
    await tester.pumpAndSettle();
  }

  Future<void> confirmQuality(WidgetTester tester) async {
    await tester.tap(
      find.descendant(
        of: find.byType(Dialog),
        matching: find.text('Change quality'),
      ),
    );
    await tester.pump();
  }

  Future<void> toConfirmation(WidgetTester tester) async {
    await tester.tap(changeButton());
    await tester.pumpAndSettle();
    await pickQuality(tester, 'FLAC');
  }

  Future<void> toEditionConfirmation(
    WidgetTester tester, {
    bool switching = false,
  }) async {
    await tester.tap(editionButton());
    await tester.pumpAndSettle();
    if (switching) {
      await tester.tap(find.byType(SwitchListTile));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text('First (remaster)'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Review change'));
    await tester.pumpAndSettle();
  }

  Future<void> confirmEdition(WidgetTester tester) async {
    await tester.tap(
      find.descendant(
        of: find.byType(Dialog),
        matching: find.text('Change edition'),
      ),
    );
    await tester.pump();
  }

  testWidgets('shows the facts, the edition in use and the links', (
    tester,
  ) async {
    size(tester);
    final handle = tester.ensureSemantics();
    await open(tester);

    for (final text in [
      'Release date',
      'Trip hop, Electronic',
      '8.2 out of 10, 21 votes',
      '50:32',
      '3 of 11 tracks on disk',
      'Edition in use',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    expect(find.textContaining('First · CD'), findsOneWidget);
    expect(
      find.bySemanticsLabel('Open musicbrainz in the browser'),
      findsOneWidget,
    );
    expect(editionButton(), findsOneWidget);
    handle.dispose();
  });

  testWidgets('leaves out what the server omits', (tester) async {
    size(tester);
    byId(server.albums, 1)
      ..remove('genres')
      ..remove('ratings')
      ..remove('duration')
      ..remove('links')
      ..remove('releases');
    await open(tester);

    for (final text in [
      'Genres',
      'Rating',
      'Total length',
      'Edition in use',
      'Links',
      'Release group',
      'Scene name',
      'Bit depth',
    ]) {
      expect(find.text(text), findsNothing, reason: text);
    }
    expect(editionButton(), findsNothing);
  });

  testWidgets('a file card gives the cutoff in words and every fact', (
    tester,
  ) async {
    size(tester);
    server.trackFiles.first
      ..['releaseGroup'] = 'GRP'
      ..['sceneName'] = 'Artist-Album-GRP'
      ..['mediaInfo'] = {
        'audioCodec': 'FLAC',
        'audioBitRate': '900 kbps',
        'audioSampleRate': '96kHz',
        'audioBits': '24bit',
        'audioChannels': 2,
      };
    await open(tester);

    for (final text in [
      'Quality cutoff not met',
      'MP3-320',
      'FLAC',
      '900 kbps',
      '96kHz',
      '24bit',
      '2.0',
      'Date added',
      'GRP',
      'Artist-Album-GRP',
      _path,
    ]) {
      expect(
        find.descendant(of: card(), matching: find.text(text)),
        findsOneWidget,
        reason: text,
      );
    }
    expect(
      find.descendant(
        of: card(),
        matching: find.byIcon(ItemState.needsAttention.stateIcon),
      ),
      findsOneWidget,
    );
  });

  testWidgets('says when the cutoff is met', (tester) async {
    size(tester);
    for (final file in server.trackFiles) {
      file['qualityCutoffNotMet'] = false;
    }
    await open(tester);

    expect(find.text('Quality cutoff met'), findsNWidgets(3));
    expect(find.text('Quality cutoff not met'), findsNothing);
  });

  testWidgets('a quality is changed after a question naming the file, once, '
      'however often it is pressed', (tester) async {
    size(tester);
    final handle = tester.ensureSemantics();
    server.hold = Completer<void>();
    await open(tester);
    expect(find.bySemanticsLabel(_change), findsOneWidget);
    final first = press(tester)!;

    await tester.tap(changeButton());
    first();
    await tester.pumpAndSettle();
    expect(find.byType(DropdownButtonFormField<int>), findsOneWidget);
    await pickQuality(tester, 'FLAC');

    expect(
      find.descendant(of: find.byType(Dialog), matching: find.text(_path)),
      findsOneWidget,
    );
    expect(find.textContaining('as FLAC'), findsOneWidget);
    expect(written(), isEmpty);
    first();
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsOneWidget);

    final before = reads('trackfile');
    await confirmQuality(tester);
    await tester.pumpAndSettle();
    first();
    await tester.pumpAndSettle();
    expect(find.byType(DropdownButtonFormField<int>), findsNothing);
    expect(press(tester), isNull);
    server.hold!.complete();
    await tester.pumpAndSettle();

    expect(written(), ['put trackfile/editor']);
    expect(reads('trackfile'), greaterThan(before + 1));
    expect(find.text('The quality was changed'), findsOneWidget);
    expect(press(tester), isNotNull);
    handle.dispose();
  });

  testWidgets('leaving the question sends nothing and frees the button', (
    tester,
  ) async {
    size(tester);
    await open(tester);

    await toConfirmation(tester);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(written(), isEmpty);
    expect(press(tester), isNotNull);

    await tester.tap(changeButton());
    await tester.pumpAndSettle();
    await tester.tap(find.byType(CloseButton));
    await tester.pumpAndSettle();
    expect(press(tester), isNotNull);
    expect(written(), isEmpty);
  });

  testWidgets('the file is not offered again while it is still being read '
      'again', (tester) async {
    size(tester);
    server.holdReread = Completer<void>();
    await open(tester);
    await toConfirmation(tester);

    await confirmQuality(tester);
    await tester.pumpAndSettle();

    expect(written(), ['put trackfile/editor']);
    expect(press(tester), isNull);
    expect(tester.widget<OutlinedButton>(editionButton()).onPressed, isNull);

    server.holdReread!.complete();
    await tester.pumpAndSettle();

    expect(press(tester), isNotNull);
    expect(tester.widget<OutlinedButton>(editionButton()).onPressed, isNotNull);
  });

  testWidgets('a refused change keeps the quality and gives the reason', (
    tester,
  ) async {
    size(tester);
    server.writeAnswer = await _refusal(tester);
    await open(tester);

    await toConfirmation(tester);
    await confirmQuality(tester);
    await tester.pumpAndSettle();

    expect(find.textContaining(_reason), findsOneWidget);
    expect(
      find.descendant(of: card(), matching: find.text('MP3-320')),
      findsOneWidget,
    );
    expect(press(tester), isNotNull);
  });

  testWidgets('an unknown outcome reads the album again', (tester) async {
    size(tester);
    server.writeAnswer = const Err(HttpError(OutcomeUnknown()));
    await open(tester);
    await toConfirmation(tester);
    final before = reads('track');

    await confirmQuality(tester);
    await tester.pumpAndSettle();

    expect(reads('track'), greaterThan(before));
    expect(written(), ['put trackfile/editor']);
    expect(press(tester), isNotNull);
  });

  testWidgets('a file changed on the server meanwhile is not written', (
    tester,
  ) async {
    size(tester);
    await open(tester);
    await toConfirmation(tester);
    server.trackFiles.first['quality'] = {
      'quality': {'id': 1, 'name': 'MP3-192'},
    };

    await confirmQuality(tester);
    await tester.pumpAndSettle();

    expect(written(), isEmpty);
    expect(find.textContaining('Nothing was changed'), findsOneWidget);
    expect(
      find.descendant(of: card(), matching: find.text('MP3-192')),
      findsOneWidget,
    );
  });

  testWidgets('qualities that cannot be read can be asked for again', (
    tester,
  ) async {
    size(tester);
    server.overrides['qualitydefinition'] = FakeLidarr.body('', status: 500);
    await open(tester);
    await tester.tap(changeButton());
    await tester.pumpAndSettle();

    expect(find.textContaining('could not be loaded'), findsOneWidget);
    server.overrides.clear();
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.byType(DropdownButtonFormField<int>), findsOneWidget);
  });

  testWidgets('nothing can be changed while offline', (tester) async {
    size(tester);
    await open(tester);
    await screens.back(tester);
    server.goOffline();

    await open(tester);

    expect(press(tester), isNull);
    expect(tester.widget<OutlinedButton>(editionButton()).onPressed, isNull);
  });

  testWidgets(
    'an edition is changed after a question about re-matching, once',
    (tester) async {
      size(tester);
      server.hold = Completer<void>();
      await open(tester);
      final first = tester.widget<OutlinedButton>(editionButton()).onPressed!;

      await tester.tap(editionButton());
      first();
      await tester.pumpAndSettle();
      expect(find.text('In use'), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Review change'),
            )
            .onPressed,
        isNull,
      );
      await tester.tap(find.byType(CloseButton));
      await tester.pumpAndSettle();
      await toEditionConfirmation(tester);

      expect(find.textContaining('re-match the files'), findsOneWidget);
      expect(find.textContaining('by hand on a file is lost'), findsOneWidget);
      expect(find.textContaining('and keep it'), findsOneWidget);
      expect(written(), isEmpty);
      first();
      await tester.pumpAndSettle();
      expect(find.byType(Dialog), findsOneWidget);

      await confirmEdition(tester);
      await tester.pumpAndSettle();
      first();
      await tester.pumpAndSettle();
      expect(find.text('In use'), findsNothing);
      server.hold!.complete();
      await tester.pumpAndSettle();

      expect(written(), ['put album/1']);
      final sent = sentBody(server.writes.single)! as Map<String, Object?>;
      expect(sent['anyReleaseOk'], isFalse);
      expect(find.text('The edition was changed'), findsOneWidget);
    },
  );

  testWidgets('the question says when Lidarr may switch again', (tester) async {
    size(tester);
    await open(tester);

    await toEditionConfirmation(tester, switching: true);

    expect(find.textContaining('may switch again'), findsOneWidget);
    await confirmEdition(tester);
    await tester.pumpAndSettle();
    final sent = sentBody(server.writes.single)! as Map<String, Object?>;
    expect(sent['anyReleaseOk'], isTrue);
  });

  testWidgets('leaving the edition question sends nothing and frees the '
      'button', (tester) async {
    size(tester);
    await open(tester);

    await toEditionConfirmation(tester);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(written(), isEmpty);
    expect(tester.widget<OutlinedButton>(editionButton()).onPressed, isNotNull);
  });

  testWidgets('a refused edition gives the reason', (tester) async {
    size(tester);
    server.writeAnswer = await _refusal(tester);
    await open(tester);

    await toEditionConfirmation(tester);
    await confirmEdition(tester);
    await tester.pumpAndSettle();

    expect(written(), ['put album/1']);
    expect(find.textContaining(_reason), findsOneWidget);
    expect(find.textContaining('First · CD'), findsOneWidget);
    expect(tester.widget<OutlinedButton>(editionButton()).onPressed, isNotNull);
  });

  testWidgets('an unknown outcome of an edition change reads the album again', (
    tester,
  ) async {
    size(tester);
    server.writeAnswer = const Err(HttpError(OutcomeUnknown()));
    await open(tester);
    await toEditionConfirmation(tester);
    final before = reads('album/1');

    await confirmEdition(tester);
    await tester.pumpAndSettle();

    expect(reads('album/1'), greaterThan(before + 1));
    expect(tester.widget<OutlinedButton>(editionButton()).onPressed, isNotNull);
  });

  for (final trueBlack in [false, true]) {
    testWidgets(
      'the album page and its choices are accessible at 320 dp and twice the '
      'text${trueBlack ? ', in true black' : ''}',
      (tester) async {
        size(tester, const Size(narrowWidth, 640));
        final handle = tester.ensureSemantics();
        server.trackFiles.first
          ..['path'] = _longPath
          ..['sceneName'] = _longPath.split('/').last;
        final releases = byId(server.albums, 1)['releases']! as List<Object?>;
        (releases[1]! as Map<String, Object?>)['title'] = _longEdition;
        if (trueBlack) {
          screens
            ..theme = ArrTheme.dark(trueBlack: true)
            ..darkTheme = ArrTheme.dark(trueBlack: true);
        }
        await open(tester, textScale: largestTextScale, files: false);

        await scrollTo(tester, find.text('1. Song 1'));
        await tester.tap(find.text('1. Song 1'));
        await tester.pumpAndSettle();
        await expectAccessibleThroughout(
          tester,
          scrollable: find.byType(Scrollable).first,
          bothThemes: !trueBlack,
          pages: 100,
        );
        await scrollTo(tester, find.text(_longPath));
        _fits(find.text(_longPath));

        await scrollTo(tester, changeButton());
        await tester.tap(changeButton());
        await tester.pumpAndSettle();
        await expectAccessibleThroughout(tester, bothThemes: !trueBlack);
        await pickQuality(tester, 'FLAC');
        _fits(
          find.descendant(
            of: find.byType(Dialog),
            matching: find.text(_longPath),
          ),
        );
        await expectAccessibleThroughout(tester, bothThemes: !trueBlack);
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();

        await tester.scrollUntilVisible(
          editionButton(),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(editionButton());
        await tester.pumpAndSettle();
        await expectAccessibleThroughout(tester, bothThemes: !trueBlack);
        final other = find.textContaining(_longEdition);
        await tester.scrollUntilVisible(
          other,
          200,
          scrollable: find.byType(Scrollable).last,
        );
        await tester.pumpAndSettle();
        _fits(other);
        await tester.ensureVisible(other);
        await tester.pumpAndSettle();
        await tester.tapAt(tester.getTopLeft(other) + const Offset(8, 8));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilledButton, 'Review change'));
        await tester.pumpAndSettle();
        final question = find.descendant(
          of: find.byType(Dialog),
          matching: find.textContaining(_longEdition),
        );
        _fits(question);
        await expectAccessibleThroughout(tester, bothThemes: !trueBlack);
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        expect(written(), isEmpty);
        handle.dispose();
      },
    );
  }
}
