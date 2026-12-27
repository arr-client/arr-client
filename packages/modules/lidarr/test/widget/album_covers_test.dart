import 'package:core/core.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lidarr/src/screens/album_covers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';
import 'artist_screens_test.dart' show named;
import 'support.dart';

const _route = ModuleRoute(instanceId: instanceId, path: 'lidarr/artists/1');

class SavedLayout implements CoversLayoutScope {
  CoversLayout saved = CoversLayout.list;

  final writes = <CoversLayout>[];

  @override
  Future<CoversLayout> read() async => saved;

  @override
  Future<void> save(CoversLayout layout) async {
    writes.add(layout);
    saved = layout;
  }
}

class _Pictures implements ArtworkLoader {
  _Pictures({required this.allowed});

  final bool allowed;

  final asked = <MediaImage>[];

  final given = <String>[];

  @override
  ImageProvider<Object>? image(MediaImage image) {
    asked.add(image);
    if (!allowed) return null;
    final name = 'picture:${image.instancePath}';
    given.add(name);
    return AssetImage(name);
  }
}

void _screen(WidgetTester tester, double width, [double height = 4000]) {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Finder _cover(int id) => find.byKey(ValueKey('album-cover-$id'));

Finder _menu(int id) => find.byKey(ValueKey('album-menu-$id'));

Finder _inCover(int id, Finder what) =>
    find.descendant(of: _cover(id), matching: what);

Finder get _tiles => find.byWidgetPredicate((widget) {
  final key = widget.key;
  return key is ValueKey<String> && key.value.startsWith('album-cover-');
}, skipOffstage: false);

Finder get _toggle => find.byKey(const ValueKey('albums-layout-toggle'));

void main() {
  late FakeLidarr server;
  late SavedLayout layout;
  late Screens screens;

  setUp(() {
    server = named();
    keepQueue(server, const {});
    layout = SavedLayout();
    screens = Screens(server: server, albumsLayout: layout);
  });

  Future<void> covers(WidgetTester tester, {double textScale = 1}) async {
    await screens.open(tester, _route, textScale: textScale);
    await scrollTo(tester, _toggle);
    await tester.tap(_toggle);
    await tester.pumpAndSettle();
  }

  group('the toggle', () {
    testWidgets('starts on the wall for a first-time artist page and labels '
        'what it switches to', (tester) async {
      _screen(tester, 400);
      layout.saved = CoversLayout.covers;
      final handle = tester.ensureSemantics();
      await screens.open(tester, _route);

      expect(_cover(1), findsOneWidget);
      expect(find.byKey(const ValueKey('album-search-1')), findsNothing);
      expect(find.text('List'), findsOneWidget);
      expect(find.byIcon(Icons.view_list_outlined), findsOneWidget);
      expect(find.byTooltip('Show the albums as a list'), findsOneWidget);
      expect(tester.getSize(_toggle).height, greaterThanOrEqualTo(48));
      expect(
        find.bySemanticsLabel('Show the albums as a list'),
        findsOneWidget,
      );
      expect(layout.writes, isEmpty);
      handle.dispose();
    });

    testWidgets('honours a saved choice of the list', (tester) async {
      _screen(tester, 400);
      layout.saved = CoversLayout.list;
      await screens.open(tester, _route);

      expect(find.byKey(const ValueKey('album-search-1')), findsOneWidget);
      expect(_cover(1), findsNothing);
      expect(find.text('Covers'), findsOneWidget);
      expect(find.byIcon(Icons.grid_view), findsOneWidget);
      expect(find.byTooltip('Show the albums as covers'), findsOneWidget);
    });

    testWidgets('switches to covers and back, keeping the groups', (
      tester,
    ) async {
      _screen(tester, 400);
      byId(server.albums, 2)['albumType'] = 'Single';
      byId(server.albums, 3)['albumType'] = 'EP';
      await covers(tester);

      for (final id in [1, 2, 3]) {
        expect(_cover(id), findsOneWidget, reason: 'album $id');
        expect(find.byKey(ValueKey('album-search-$id')), findsNothing);
      }
      expect(find.text('List'), findsOneWidget);
      expect(find.byIcon(Icons.view_list_outlined), findsOneWidget);
      double top(String text) => tester.getTopLeft(find.text(text)).dy;
      expect(top('Albums'), lessThan(top('First')));
      expect(top('First'), lessThan(top('EPs')));
      expect(top('EPs'), lessThan(top('Third')));
      expect(top('Third'), lessThan(top('Singles')));
      expect(top('Singles'), lessThan(top('Second')));

      await tester.tap(_toggle);
      await tester.pumpAndSettle();

      expect(_cover(1), findsNothing);
      expect(find.byKey(const ValueKey('album-search-1')), findsOneWidget);
      expect(find.text('Covers'), findsOneWidget);
    });

    testWidgets('is remembered, and opens the covers when it was saved', (
      tester,
    ) async {
      _screen(tester, 400);
      await covers(tester);

      expect(layout.writes, [CoversLayout.covers]);
      await tester.tap(_toggle);
      await tester.pumpAndSettle();
      expect(layout.writes, [CoversLayout.covers, CoversLayout.list]);

      layout.saved = CoversLayout.covers;
      screens = Screens(server: server, albumsLayout: layout);
      await screens.open(tester, _route);

      expect(_cover(1), findsOneWidget);
      expect(find.text('List'), findsOneWidget);
    });
  });

  group('a cover', () {
    testWidgets('shows only the title and the year under the cover, and the '
        'tracks bar for the partly downloaded album alone', (tester) async {
      _screen(tester, 400);
      await covers(tester);

      for (final (id, title, year, state, files, tracks) in [
        (1, 'First', '1997', 'Partly downloaded', 3, 11),
        (2, 'Second', '1994', 'Downloaded', 12, 12),
        (3, 'Third', '2008', 'Missing', 0, 23),
      ]) {
        expect(_inCover(id, find.text(title)), findsOneWidget, reason: title);
        expect(_inCover(id, find.text(year)), findsOneWidget, reason: title);
        expect(_inCover(id, find.text(state)), findsNothing, reason: title);
        expect(
          _inCover(id, find.byType(Text)).evaluate(),
          hasLength(2),
          reason: title,
        );
        final bars = _inCover(id, find.byType(LinearProgressIndicator));
        if (id == 1) {
          final bar = tester.widget<LinearProgressIndicator>(bars);
          expect(bar.value, closeTo(files / tracks, 0.001), reason: title);
          expect(bar.minHeight, lessThanOrEqualTo(8));
        } else {
          expect(bars, findsNothing, reason: title);
        }
      }
    });

    testWidgets('names its state in a round corner badge with its colour, '
        'an icon and the word as tooltip', (tester) async {
      _screen(tester, 400);
      await covers(tester);
      const colors = ItemStateColors.dark;

      for (final (id, state, icon, word) in [
        (1, ItemState.partial, Icons.incomplete_circle, 'Partly downloaded'),
        (2, ItemState.downloaded, Icons.check_circle, 'Downloaded'),
        (3, ItemState.missing, Icons.error_outline, 'Missing'),
      ]) {
        final badge = tester.widget<CoverStateChip>(
          _inCover(id, find.byType(CoverStateChip)),
        );
        expect(badge.state, state, reason: word);
        expect(badge.word, word, reason: word);
        final glyph = tester.widget<Icon>(
          find.descendant(
            of: find.byWidget(badge),
            matching: find.byType(Icon),
          ),
        );
        expect(glyph.icon, icon, reason: word);
        expect(glyph.color, colors.of(state).accent, reason: word);
        expect(find.byTooltip(word), findsWidgets, reason: word);
        expect(
          find.descendant(
            of: find.byWidget(badge),
            matching: find.byTooltip(word),
          ),
          findsWidgets,
          reason: word,
        );
        final shape = tester.widget<DecoratedBox>(
          find
              .descendant(
                of: find.byWidget(badge),
                matching: find.byType(DecoratedBox),
              )
              .first,
        );
        expect(
          (shape.decoration as BoxDecoration).shape,
          BoxShape.circle,
          reason: word,
        );
      }
    });

    testWidgets('leaves the saying of the state to the tile', (tester) async {
      _screen(tester, 400);
      await covers(tester);

      for (final id in [1, 2, 3]) {
        final chip = tester.widget<CoverStateChip>(
          _inCover(id, find.byType(CoverStateChip)),
        );
        expect(chip.speaks, isFalse, reason: 'album $id');
        expect(chip.circle, isTrue, reason: 'album $id');
      }
    });

    testWidgets('keeps the badge small beside the cover', (tester) async {
      _screen(tester, 320);
      await covers(tester);

      for (final id in [1, 2, 3]) {
        final cover = tester.getSize(_inCover(id, find.byType(ArtworkPoster)));
        final badge = tester.getSize(_inCover(id, find.byType(CoverStateChip)));
        expect(badge.width, badge.height, reason: 'album $id');
        expect(
          badge.width * badge.height / (cover.width * cover.height),
          lessThan(0.06),
          reason: 'album $id',
        );
      }
    });

    testWidgets('says the album, its type, year, state and tracks as one '
        'button', (tester) async {
      _screen(tester, 400);
      final handle = tester.ensureSemantics();
      await covers(tester);

      for (final label in [
        'First, Album, 1997, Partly downloaded, 3 of 11 tracks',
        'Second, Album, 1994, Downloaded, 12 of 12 tracks',
        'Third, Album, 2008, Missing, 0 of 23 tracks',
      ]) {
        final found = find.bySemanticsLabel(label);
        expect(found, findsOneWidget, reason: label);
        expect(
          tester.getSemantics(found),
          matchesSemantics(
            label: label,
            isButton: true,
            hasTapAction: true,
            hasLongPressAction: true,
          ),
          reason: label,
        );
      }
      handle.dispose();
    });

    testWidgets('opens the page of its own album', (tester) async {
      _screen(tester, 400);
      await covers(tester);
      screens.slots.clear();

      await tester.tap(_cover(2));
      await tester.pumpAndSettle();

      expect(find.textContaining(RegExp('^Album · ')), findsOneWidget);
      expect(find.text('Second'), findsWidgets);
      expect(
        {
          for (final slot in screens.slots)
            if (slot.item.kind == MediaKind.album)
              (slot.name, slot.item, slot.parent),
        },
        {(DetailSlotName.downloadProgress, albumRef(2), artistRef(1))},
      );
    });

    testWidgets('opens the page of the third album when that cover is tapped', (
      tester,
    ) async {
      _screen(tester, 400);
      await covers(tester);
      screens.slots.clear();

      await tester.tap(_cover(3));
      await tester.pumpAndSettle();

      expect(
        {
          for (final slot in screens.slots)
            if (slot.item.kind == MediaKind.album) slot.item,
        },
        {albumRef(3)},
      );
    });

    testWidgets('keeps the menu at 48 dp with the name of the album', (
      tester,
    ) async {
      _screen(tester, 400);
      final handle = tester.ensureSemantics();
      await covers(tester);

      for (final (id, title) in [(1, 'First'), (2, 'Second'), (3, 'Third')]) {
        expect(_menu(id), findsOneWidget);
        final size = tester.getSize(_menu(id));
        expect(size.width, greaterThanOrEqualTo(48), reason: title);
        expect(size.height, greaterThanOrEqualTo(48), reason: title);
        expect(find.byTooltip('Options for $title'), findsOneWidget);
      }
      handle.dispose();
    });

    testWidgets('keeps the menu button as small as the badge to the eye', (
      tester,
    ) async {
      _screen(tester, 320);
      await covers(tester);

      for (final id in [1, 2, 3]) {
        final cover = tester.getSize(_inCover(id, find.byType(ArtworkPoster)));
        final icon = tester.getSize(
          find
              .descendant(of: _menu(id), matching: find.byType(DecoratedBox))
              .first,
        );
        expect(icon.width, albumBadgeSize, reason: 'album $id');
        expect(
          icon.width * icon.height / (cover.width * cover.height),
          lessThan(0.06),
          reason: 'album $id',
        );
      }
    });

    testWidgets('opens the same menu on a long press', (tester) async {
      _screen(tester, 400);
      await covers(tester);

      await tester.longPress(_cover(2));
      await tester.pumpAndSettle();

      expect(find.text('Monitor Second'), findsOneWidget);
      expect(find.text('Search for Second'), findsOneWidget);
      await tester.tap(find.text('Search for Second'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Search'));
      await tester.pumpAndSettle();

      final commands = [
        for (final request in server.writes)
          if (request.path == 'api/v1/command') sentBody(request),
      ];
      expect(commands, [
        {
          'name': 'AlbumSearch',
          'albumIds': [2],
        },
      ]);
    });

    testWidgets('offers neither menu nor long press while the artist is a '
        'saved copy, and says so', (tester) async {
      _screen(tester, 400, 9000);
      final handle = tester.ensureSemantics();
      await covers(tester);
      server.goOffline();
      await tester.drag(find.byType(Scrollable).last, const Offset(0, 300));
      await tester.pump();
      await tester.tap(find.byTooltip('Refresh'));
      await tester.pumpAndSettle();

      expect(find.byType(ReadStamp), findsOneWidget);
      for (final (id, title) in [(1, 'First'), (2, 'Second'), (3, 'Third')]) {
        final cover = find.byKey(
          ValueKey('album-cover-$id'),
          skipOffstage: false,
        );
        expect(cover, findsOneWidget, reason: title);
        expect(
          tester
              .widget<PopupMenuButton<Object?>>(
                find.descendant(
                  of: find.byKey(
                    ValueKey('album-menu-$id'),
                    skipOffstage: false,
                  ),
                  matching: find.byWidgetPredicate(
                    (w) => w is PopupMenuButton,
                    skipOffstage: false,
                  ),
                  skipOffstage: false,
                ),
              )
              .enabled,
          isFalse,
          reason: title,
        );
        expect(
          tester.widget<InkWell>(cover).onLongPress,
          isNull,
          reason: title,
        );
        expect(
          tester
              .getSemantics(cover)
              .getSemanticsData()
              .hasAction(SemanticsAction.longPress),
          isFalse,
          reason: title,
        );
        expect(
          tester
              .getSemantics(cover)
              .getSemanticsData()
              .hasAction(SemanticsAction.tap),
          isTrue,
          reason: title,
        );
        await tester.longPress(cover, warnIfMissed: false);
        await tester.pumpAndSettle();
        expect(find.text('Monitor $title'), findsNothing, reason: title);
      }
      handle.dispose();
    });

    testWidgets('gives a long press action to each cover of a live artist', (
      tester,
    ) async {
      _screen(tester, 400);
      final handle = tester.ensureSemantics();
      await covers(tester);

      for (final id in [1, 2, 3]) {
        expect(
          tester.widget<InkWell>(_cover(id)).onLongPress,
          isNotNull,
          reason: 'album $id',
        );
        expect(
          tester
              .getSemantics(_cover(id))
              .getSemanticsData()
              .hasAction(SemanticsAction.longPress),
          isTrue,
          reason: 'album $id',
        );
      }
      tester
          .getSemantics(_cover(3))
          .owner!
          .performAction(
            tester.getSemantics(_cover(3)).id,
            SemanticsAction.longPress,
          );
      await tester.pumpAndSettle();
      expect(find.text('Monitor Third'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('reads each cover as one node with the state word once', (
      tester,
    ) async {
      _screen(tester, 400);
      final handle = tester.ensureSemantics();
      await covers(tester);

      for (final (word, id) in [
        ('Missing', 3),
        ('Partly downloaded', 1),
        ('Downloaded', 2),
      ]) {
        final node = tester.getSemantics(_cover(id));
        expect(node.label, contains(word), reason: word);
        expect(RegExp(word).allMatches(node.label), hasLength(1), reason: word);
        final childLabels = <String>[];
        node.visitChildren((child) {
          childLabels.add(child.label);
          return true;
        });
        expect(
          childLabels.where((label) => label.contains(word)),
          isEmpty,
          reason: word,
        );
        expect(
          find.descendant(
            of: _cover(id),
            matching: find.bySemanticsLabel(RegExp('^$word\$')),
          ),
          findsNothing,
          reason: word,
        );
      }
      handle.dispose();
    });

    testWidgets('keeps the wall off the screen and asks to retry when the '
        'albums could not be read', (tester) async {
      _screen(tester, 400);
      layout.saved = CoversLayout.covers;
      server.overrides['album'] = FakeLidarr.body('{}', status: 500);
      await screens.open(tester, _route);

      expect(_tiles, findsNothing);
      expect(find.text('Retry albums'), findsOneWidget);
      expect(_toggle, findsNothing);
      server.overrides.clear();
      await tester.tap(find.text('Retry albums'));
      await tester.pumpAndSettle();
      expect(_cover(1), findsOneWidget);
    });

    testWidgets('keeps Missing and unmonitored albums on the wall', (
      tester,
    ) async {
      _screen(tester, 400);
      byId(server.albums, 2)['monitored'] = false;
      await covers(tester);

      expect(_cover(3), findsOneWidget);
      expect(_cover(2), findsOneWidget);
      expect(
        tester
            .widget<CoverStateChip>(_inCover(3, find.byType(CoverStateChip)))
            .state,
        ItemState.missing,
      );
    });

    for (final (scale, below) in [
      (1.0, false),
      (1.29, false),
      (1.3, true),
      (2.0, true),
      (3.0, true),
    ]) {
      testWidgets('writes the word under the cover at ${scale * 100}% text '
          'only from 130%', (tester) async {
        _screen(tester, 320);
        useTextScale(tester, scale);
        await covers(tester, textScale: scale);
        for (final (id, word) in [
          (3, 'Missing'),
          (1, 'Partly downloaded'),
          (2, 'Downloaded'),
        ]) {
          await scrollTo(tester, _cover(id));
          expect(
            _inCover(id, find.text(word)),
            below ? findsOneWidget : findsNothing,
            reason: '$word at $scale',
          );
          expect(tester.takeException(), isNull);
        }
      });
    }

    testWidgets('monitors and searches only the album whose menu it is', (
      tester,
    ) async {
      _screen(tester, 400);
      await covers(tester);

      await tester.tap(_menu(2));
      await tester.pumpAndSettle();
      expect(find.text('Monitor Second'), findsOneWidget);
      expect(find.text('Search for Second'), findsOneWidget);
      await tester.tap(find.text('Monitor Second'));
      await tester.pumpAndSettle();

      final puts = [
        for (final request in server.writes)
          if (request.path == 'api/v1/album/monitor') sentBody(request),
      ];
      expect(puts, [
        {
          'albumIds': [2],
          'monitored': false,
        },
      ]);

      await tester.tap(_menu(3));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Search for Third'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Search'));
      await tester.pumpAndSettle();

      final commands = [
        for (final request in server.writes)
          if (request.path == 'api/v1/command') sentBody(request),
      ];
      expect(commands, [
        {
          'name': 'AlbumSearch',
          'albumIds': [3],
        },
      ]);
    });
  });

  group('the artwork of a cover', () {
    testWidgets('asks for the cover of its own album', (tester) async {
      _screen(tester, 400);
      final pictures = _Pictures(allowed: true);
      screens = Screens(
        server: server,
        artwork: pictures,
        albumsLayout: layout,
      );
      await covers(tester);

      for (final id in [1, 2, 3]) {
        final images = tester
            .widgetList<Image>(_inCover(id, find.byType(Image)))
            .toList();
        expect(images, isNotEmpty, reason: 'album $id');
        for (final image in images) {
          final provider = image.image;
          final inner = provider is ResizeImage
              ? provider.imageProvider
              : provider;
          expect(
            inner,
            isA<AssetImage>().having(
              (asset) => asset.assetName,
              'name',
              contains('album/$id/'),
            ),
            reason: 'album $id',
          );
        }
      }
    });

    testWidgets('shows the placeholder and asks for no picture when third '
        'party artwork is off', (tester) async {
      _screen(tester, 400);
      final pictures = _Pictures(allowed: false);
      screens = Screens(
        server: server,
        artwork: pictures,
        albumsLayout: layout,
      );
      await covers(tester);

      expect(pictures.given, isEmpty);
      for (final id in [1, 2, 3]) {
        expect(_inCover(id, find.byType(Image)), findsNothing);
        expect(_inCover(id, find.byIcon(Icons.album_outlined)), findsOneWidget);
      }
    });
  });

  group('the wall of covers', () {
    List<double> lefts(WidgetTester tester) => {
      for (final id in [1, 2, 3]) tester.getTopLeft(_cover(id)).dx,
    }.toList()..sort();

    testWidgets('has square covers that fill their tile', (tester) async {
      _screen(tester, 400);
      await covers(tester);

      for (final id in [1, 2, 3]) {
        final size = tester.getSize(_inCover(id, find.byType(ArtworkPoster)));
        expect(size.width, size.height, reason: 'album $id');
        expect(size.width, tester.getSize(_cover(id)).width, reason: 'id $id');
      }
    });

    testWidgets('has two columns at 320 dp', (tester) async {
      _screen(tester, 320);
      await covers(tester);

      expect(lefts(tester).toSet(), hasLength(2));
    });

    testWidgets('has more columns when it is wider', (tester) async {
      _screen(tester, 900);
      await covers(tester);

      expect(lefts(tester).toSet(), hasLength(3));
      expect(
        tester.getSize(_cover(1)).width,
        lessThan(tester.getSize(find.byType(Scrollable).last).width / 3),
      );
    });

    for (final scale in [2.0, 3.0]) {
      testWidgets('has one column at 320 dp and ${scale * 100}% text', (
        tester,
      ) async {
        _screen(tester, 320);
        useTextScale(tester, scale);
        await covers(tester, textScale: scale);

        final columns = <double>{};
        for (final id in [3, 1, 2]) {
          await scrollTo(tester, _cover(id));
          columns.add(tester.getTopLeft(_cover(id)).dx);
        }
        expect(columns, hasLength(1));
      });
    }

    testWidgets('builds only the covers that are near the screen', (
      tester,
    ) async {
      _screen(tester, 400, 800);
      final template = byId(server.albums, 1);
      for (var id = 100; id < 400; id++) {
        server.albums.add({
          ...template,
          'id': id,
          'title': 'Album $id',
          'foreignAlbumId': 'f$id',
        });
      }
      await covers(tester);

      expect(_tiles.evaluate().length, lessThan(30));
      expect(_tiles, findsWidgets);
    });

    testWidgets('keeps the steps to the artists before and after', (
      tester,
    ) async {
      _screen(tester, 400);
      await screens.harness.library.list();
      await covers(tester);

      expect(
        find.text('Next artist').evaluate().length +
            find.text('Previous artist').evaluate().length,
        greaterThan(0),
      );
    });
  });

  group('the covers at 320 dp and large text', () {
    void longTitles() {
      byId(server.albums, 1)['title'] =
          'An album whose title is long enough to wrap onto many lines';
      byId(server.albums, 2)['secondaryTypes'] = ['Live', 'Compilation'];
      byId(server.albums, 3)['title'] = 'Supercalifragilisticexpialidocious';
    }

    for (final (theme, dark, trueBlack) in [
      ('light', false, false),
      ('dark', true, false),
      ('true black', true, true),
    ]) {
      for (final scale in [1.0, 1.3, 1.5, 2.0, 2.5, 3.0]) {
        testWidgets(
          'show every title and state in full at ${scale * 100}% in $theme',
          (tester) async {
            _screen(tester, 320);
            useTextScale(tester, scale);
            longTitles();
            if (dark) {
              screens.darkTheme = ArrTheme.dark(trueBlack: trueBlack);
              tester.platformDispatcher.platformBrightnessTestValue =
                  Brightness.dark;
              addTearDown(
                tester.platformDispatcher.clearPlatformBrightnessTestValue,
              );
            }
            await covers(tester, textScale: scale);

            expect(tester.takeException(), isNull);
            final badge = tester.getSize(
              _inCover(3, find.byType(CoverStateChip)),
            );
            final cover = tester.getSize(
              _inCover(3, find.byType(ArtworkPoster)),
            );
            expect(
              badge.width * badge.height / (cover.width * cover.height),
              lessThan(0.06),
            );
            expectTextFits(
              find.descendant(of: _tiles, matching: find.byType(Text)),
            );
            for (final id in [3, 1, 2]) {
              await scrollTo(tester, _cover(id));
              final tile = tester.getRect(_cover(id));
              for (final element in _inCover(
                id,
                find.byType(Text),
              ).evaluate()) {
                final box = element.renderObject! as RenderBox;
                final rect = box.localToGlobal(Offset.zero) & box.size;
                expect(rect.bottom, lessThanOrEqualTo(tile.bottom + 0.5));
              }
            }
          },
        );
      }
    }

    for (final scale in [1.0, 2.0, 3.0]) {
      testWidgets('show the long title in full at ${scale * 100}%', (
        tester,
      ) async {
        _screen(tester, 320);
        useTextScale(tester, scale);
        longTitles();
        await covers(tester, textScale: scale);

        expect(tester.takeException(), isNull);
        expectTextFits(
          find.descendant(of: _tiles, matching: find.byType(Text)),
        );
        for (final id in [3, 1, 2]) {
          await scrollTo(tester, _cover(id));
          final tile = tester.getRect(_cover(id));
          if (id == 1) {
            expect(
              _inCover(
                1,
                find.text(
                  'An album whose title is long enough to wrap onto many lines',
                ),
              ),
              findsOneWidget,
            );
          }
          for (final element in _inCover(id, find.byType(Text)).evaluate()) {
            final box = element.renderObject! as RenderBox;
            final rect = box.localToGlobal(Offset.zero) & box.size;
            expect(rect.bottom, lessThanOrEqualTo(tile.bottom + 0.5));
          }
        }
      });
    }

    for (final (label, trueBlack) in [
      ('light and dark', false),
      ('true black', true),
    ]) {
      testWidgets('are readable and reachable in $label', (tester) async {
        _screen(tester, 320, 640);
        useTextScale(tester, 3);
        longTitles();
        final handle = tester.ensureSemantics();
        if (trueBlack) {
          screens.darkTheme = ArrTheme.dark(trueBlack: true);
          tester.platformDispatcher.platformBrightnessTestValue =
              Brightness.dark;
          addTearDown(
            tester.platformDispatcher.clearPlatformBrightnessTestValue,
          );
        }
        await covers(tester, textScale: 3);

        expect(tester.takeException(), isNull);
        await expectAccessibleThroughout(
          tester,
          bothThemes: !trueBlack,
          pages: 150,
        );
        handle.dispose();
      });
    }

    testWidgets('are truly dark in true black', (tester) async {
      _screen(tester, 400);
      screens.darkTheme = ArrTheme.dark(trueBlack: true);
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      await covers(tester);

      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).last);
      final background =
          scaffold.backgroundColor ??
          Theme.of(tester.element(_cover(1))).scaffoldBackgroundColor;
      expect(background.computeLuminance(), lessThan(0.01));
    });
  });
}
