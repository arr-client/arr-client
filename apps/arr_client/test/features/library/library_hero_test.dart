library;

import 'dart:async';
import 'dart:convert';

import 'package:arr_client/app/localization.dart';
import 'package:arr_client/features/library/library_entry.dart';
import 'package:arr_client/features/library/library_tiles.dart';
import 'package:arr_client/src/l10n/generated/app_localizations.dart';
import 'package:core/core.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

class _Pictures implements ArtworkLoader {
  _Pictures({this.shown = true});

  final bool shown;

  @override
  ImageProvider<Object>? image(MediaImage image) =>
      shown ? MemoryImage(_pixel) : null;
}

final _pixel = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
);

const _arrived = Key('arrived');

const _poster = MediaImage(type: MediaImageType.poster);

const _ref = ItemRef(instanceId: 'radarr', kind: MediaKind.movie, remoteId: 7);

const _tag = ('title-poster', _ref);

LibraryEntry _entry({List<MediaImage> images = const [_poster]}) =>
    LibraryEntry(
      Movie(
        ref: _ref,
        title: 'The Matrix',
        sortTitle: 'the matrix',
        year: 1999,
        monitored: true,
        state: ItemState.downloaded,
        images: images,
      ),
    );

Widget _app(Widget body, {bool reduced = false, double scale = 1}) =>
    MaterialApp(
      theme: ArrTheme.light(),
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          disableAnimations: reduced,
          textScaler: TextScaler.linear(scale),
        ),
        child: child!,
      ),
      home: Scaffold(body: body),
    );

class _Tile extends StatelessWidget {
  const _Tile({
    this.tag = _tag,
    this.selected,
    this.artwork,
    this.images = const [_poster],
    this.onLongPress,
    this.toggle,
  });

  final Object? tag;

  final bool? selected;

  final ArtworkLoader? artwork;

  final List<MediaImage> images;

  final VoidCallback? onLongPress;

  final VoidCallback? toggle;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 160,
    height: 600,
    child: LibraryGridTile(
      entry: _entry(images: images),
      artwork: artwork ?? _Pictures(),
      width: 160,
      fact: null,
      heroTag: tag,
      selected: selected,
      onLongPress: onLongPress,
      onTap:
          toggle ??
          () => unawaited(
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const Scaffold(
                  body: Hero(
                    tag: _tag,
                    child: SizedBox(key: _arrived, width: 200, height: 300),
                  ),
                ),
              ),
            ),
          ),
    ),
  );
}

Future<void> _tap(WidgetTester tester) async {
  await tester.tap(find.byType(LibraryGridTile));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
}

void main() {
  testWidgets('no library poster is a Hero until it is tapped', (tester) async {
    await tester.pumpWidget(_app(const _Tile()));
    expect(find.byType(Hero), findsNothing);
  });

  testWidgets('a tapped library poster flies to the page and back', (
    tester,
  ) async {
    await tester.pumpWidget(_app(const _Tile()));

    await _tap(tester);
    expect(tester.takeException(), isNull);
    expect(find.byType(Hero), findsNWidgets(2));

    await tester.pumpAndSettle();
    expect(find.byKey(_arrived), findsOneWidget);

    Navigator.of(tester.element(find.byKey(_arrived))).pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull);

    await tester.pumpAndSettle();
    expect(find.byType(Hero), findsNothing);
    expect(find.text('The Matrix'), findsOneWidget);
  });

  testWidgets('a long press never arms the library poster', (tester) async {
    var pressed = 0;
    await tester.pumpWidget(_app(_Tile(onLongPress: () => pressed++)));

    await tester.longPress(find.byType(LibraryGridTile));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(pressed, 1);
    expect(find.byType(Hero), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('keyboard focus never arms the library poster', (tester) async {
    await tester.pumpWidget(_app(const _Tile()));

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byType(Hero), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a tap that only marks the poster never arms it', (tester) async {
    var toggled = 0;
    await tester.pumpWidget(
      _app(_Tile(selected: false, toggle: () => toggled++)),
    );

    await _tap(tester);

    expect(toggled, 1);
    expect(find.byType(Hero), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a tile given no tag never flies', (tester) async {
    await tester.pumpWidget(_app(const _Tile(tag: null)));

    await _tap(tester);

    expect(find.byType(Hero), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a poster armed by a tap lets go when its tag is taken away', (
    tester,
  ) async {
    final tag = ValueNotifier<Object?>(_tag);
    addTearDown(tag.dispose);
    await tester.pumpWidget(
      _app(
        ValueListenableBuilder<Object?>(
          valueListenable: tag,
          builder: (context, value, _) => _Tile(tag: value),
        ),
      ),
    );

    await _tap(tester);
    await tester.pumpAndSettle();
    tag.value = null;
    await tester.pump();

    expect(tester.takeException(), isNull);
    Navigator.of(tester.element(find.byKey(_arrived))).pop();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('a tap on an untagged poster leaves a tagged one armed', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        Row(
          children: [
            _Tile(toggle: () {}),
            _Tile(tag: null, toggle: () {}),
          ],
        ),
      ),
    );

    await tester.tap(find.byType(LibraryGridTile).at(0));
    await tester.pump();
    expect(find.byType(Hero), findsOneWidget);
    await tester.tap(find.byType(LibraryGridTile).at(1));
    await tester.pump();

    expect(find.byType(Hero), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Remove animations keeps the library poster out of any flight', (
    tester,
  ) async {
    await tester.pumpWidget(_app(const _Tile(), reduced: true));

    await _tap(tester);

    expect(find.byType(Hero), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('with artwork off there is no picture to fly', (tester) async {
    await tester.pumpWidget(_app(_Tile(artwork: _Pictures(shown: false))));

    await _tap(tester);

    expect(find.byType(Hero), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a title with no picture of its own is still', (tester) async {
    await tester.pumpWidget(_app(const _Tile(images: [])));

    await _tap(tester);

    expect(find.byType(Hero), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final scale in [1.0, 3.0]) {
    testWidgets('flies at 320 dp and $scale times text', (tester) async {
      useScreenSize(tester, narrowWidth);
      await tester.pumpWidget(_app(const _Tile(), scale: scale));

      await _tap(tester);
      expect(find.byType(Hero), findsNWidgets(2));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });
  }

  test('only titles whose page carries the matching tag are tagged', () {
    ItemRef of(MediaKind kind) =>
        ItemRef(instanceId: 'a', kind: kind, remoteId: 1);
    for (final kind in [MediaKind.movie, MediaKind.series, MediaKind.author]) {
      expect(libraryHeroTag(of(kind)), ('title-poster', of(kind)));
    }
    for (final kind in [
      MediaKind.artist,
      MediaKind.album,
      MediaKind.book,
      MediaKind.episode,
      MediaKind.track,
    ]) {
      expect(libraryHeroTag(of(kind)), isNull, reason: kind.name);
    }
  });
}
