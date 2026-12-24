import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lidarr/src/screens/album_row.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/testing/text_fits.dart' show expectChipLabelsFit;
import 'package:ui/ui.dart';

import '../contract/support.dart';
import 'artist_screens_test.dart' show named;
import 'support.dart';

const _route = ModuleRoute(instanceId: instanceId, path: 'lidarr/artists/1');

const _other = ModuleRoute(instanceId: instanceId, path: 'lidarr/artists/2');

void _screen(WidgetTester tester, double width, [double height = 4000]) {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Finder _chip(String name) => find.byKey(ValueKey('album-filter-$name'));

Finder _row(int id) => find.byKey(ValueKey('album-monitor-$id'));

Finder _cover(int id) => find.byKey(ValueKey('album-cover-$id'));

Finder get _toggle => find.byKey(const ValueKey('albums-layout-toggle'));

Finder _inner(String name) =>
    find.descendant(of: _chip(name), matching: find.byType(FilterChip));

FilterChip _filter(WidgetTester tester, String name) =>
    tester.widget<FilterChip>(
      find.descendant(of: _chip(name), matching: find.byType(FilterChip)),
    );

Future<void> _choose(WidgetTester tester, String name) async {
  await scrollTo(tester, _chip(name));
  await tester.tap(
    find.descendant(of: _chip(name), matching: find.byType(FilterChip)),
  );
  await tester.pumpAndSettle();
}

void main() {
  late FakeLidarr server;
  late Screens screens;

  setUp(() {
    server = named();
    keepQueue(server, const {});
    byId(server.albums, 2)['monitored'] = false;
    screens = Screens(server: server);
  });

  void complete() {
    for (final album in server.albums) {
      final statistics = album['statistics']! as Map<String, Object?>;
      statistics['trackFileCount'] = statistics['trackCount'];
    }
  }

  group('the chips', () {
    testWidgets('are All, Missing, Monitored and Unmonitored with counts', (
      tester,
    ) async {
      _screen(tester, 400);
      await screens.open(tester, _route);

      expect(find.text('All 3'), findsOneWidget);
      expect(find.text('Missing 2'), findsOneWidget);
      expect(find.text('Monitored 2'), findsOneWidget);
      expect(find.text('Unmonitored 1'), findsOneWidget);
      expect(_filter(tester, 'all').selected, isTrue);
      expect(_filter(tester, 'missing').selected, isFalse);
      expect(find.textContaining(' of 3 albums'), findsNothing);
      for (final id in [1, 2, 3]) {
        expect(_row(id), findsOneWidget);
      }
    });

    testWidgets('are 48 dp high and say their count and selected state', (
      tester,
    ) async {
      _screen(tester, 400);
      final handle = tester.ensureSemantics();
      await screens.open(tester, _route);
      await _choose(tester, 'missing');

      for (final name in ['all', 'missing', 'monitored', 'unmonitored']) {
        expect(
          tester.getSize(_chip(name)).height,
          greaterThanOrEqualTo(48),
          reason: name,
        );
      }
      expect(
        tester.getSemantics(_inner('missing')),
        isSemantics(
          label: 'Missing, 2 albums',
          hasSelectedState: true,
          isSelected: true,
          hasTapAction: true,
          isButton: true,
          hasEnabledState: true,
          isEnabled: true,
          isFocusable: true,
        ),
      );
      expect(
        tester.getSemantics(_inner('all')),
        isSemantics(
          label: 'All, 3 albums',
          hasSelectedState: true,
          isSelected: false,
          hasTapAction: true,
          isButton: true,
          hasEnabledState: true,
          isEnabled: true,
          isFocusable: true,
        ),
      );
      handle.dispose();
    });

    testWidgets('say Missing in its colour, with an icon and the word', (
      tester,
    ) async {
      _screen(tester, 400);
      await screens.open(tester, _route);
      await _choose(tester, 'missing');

      final tone = ItemStateColors.ofContext(tester.element(_chip('missing')))
          .missing;
      final icon = tester.widget<Icon>(
        find.descendant(
          of: _chip('missing'),
          matching: find.byIcon(Icons.error_outline),
        ),
      );
      expect(icon.color, tone.accent);
      expect(find.text('Missing 2'), findsOneWidget);
      final chip = _filter(tester, 'missing');
      expect(chip.selected, isTrue);
      final data = ChipTheme.of(tester.element(find.text('Missing 2')));
      expect(data.selectedColor, tone.container);
      expect(data.side?.color, tone.accent);
    });
  });

  group('choosing a filter', () {
    testWidgets('Missing keeps the released, monitored albums lacking tracks '
        'and counts what it hides', (tester) async {
      _screen(tester, 400);
      await screens.open(tester, _route);
      await _choose(tester, 'missing');

      expect(_row(1), findsOneWidget);
      expect(_row(3), findsOneWidget);
      expect(_row(2), findsNothing);
      expect(find.text('2 of 3 albums'), findsOneWidget);
    });

    testWidgets('Monitored and Unmonitored split the albums', (tester) async {
      _screen(tester, 400);
      await screens.open(tester, _route);

      await _choose(tester, 'unmonitored');
      expect(_row(2), findsOneWidget);
      expect(_row(1), findsNothing);
      expect(find.text('1 of 3 albums'), findsOneWidget);

      await _choose(tester, 'monitored');
      expect(_row(2), findsNothing);
      expect(_row(1), findsOneWidget);
      expect(_row(3), findsOneWidget);
      expect(find.text('2 of 3 albums'), findsOneWidget);

      await _choose(tester, 'all');
      expect(find.textContaining(' of 3 albums'), findsNothing);
      expect(_row(2), findsOneWidget);
    });

    testWidgets('a group with no matching album is left out', (tester) async {
      _screen(tester, 400);
      byId(server.albums, 3)['albumType'] = 'Single';
      byId(server.albums, 2)['albumType'] = 'EP';
      await screens.open(tester, _route);

      expect(find.text('Singles'), findsOneWidget);
      expect(find.text('EPs'), findsOneWidget);
      await _choose(tester, 'unmonitored');

      expect(find.text('Singles'), findsNothing);
      expect(find.text('Albums'), findsNothing);
      expect(find.text('EPs'), findsOneWidget);
    });

    testWidgets('keeps the wall of covers and the filter together', (
      tester,
    ) async {
      _screen(tester, 400);
      await screens.open(tester, _route);
      await _choose(tester, 'missing');
      await tester.ensureVisible(_toggle);
      await tester.tap(_toggle);
      await tester.pumpAndSettle();

      expect(_cover(1), findsOneWidget);
      expect(_cover(3), findsOneWidget);
      expect(_cover(2), findsNothing);
      expect(find.text('2 of 3 albums'), findsOneWidget);

      await _choose(tester, 'unmonitored');
      expect(_cover(2), findsOneWidget);
      expect(_cover(1), findsNothing);
    });

    testWidgets('is kept when the page is rebuilt and not on another artist', (
      tester,
    ) async {
      _screen(tester, 400);
      await screens.open(tester, _route);
      await _choose(tester, 'missing');

      _screen(tester, 500);
      await tester.pumpAndSettle();
      expect(_filter(tester, 'missing').selected, isTrue);
      expect(_row(2), findsNothing);

      await screens.open(tester, _other);
      expect(_filter(tester, 'all').selected, isTrue);
      expect(_filter(tester, 'missing').selected, isFalse);
      expect(find.textContaining(RegExp(r'\d+ of \d+ albums')), findsNothing);

      await screens.back(tester);
      expect(_filter(tester, 'missing').selected, isTrue);
    });
  });

  group('when nothing matches', () {
    testWidgets('it says what is filtered and Show all turns it off', (
      tester,
    ) async {
      _screen(tester, 400);
      complete();
      await screens.open(tester, _route);
      await _choose(tester, 'missing');

      expect(find.text('No missing albums'), findsOneWidget);
      expect(find.text('Missing 0'), findsOneWidget);
      expect(find.text('0 of 3 albums'), findsOneWidget);
      expect(_row(1), findsNothing);
      expect(
        tester.getSize(find.widgetWithText(TextButton, 'Show all')).height,
        greaterThanOrEqualTo(48),
      );

      await tester.tap(find.text('Show all'));
      await tester.pumpAndSettle();

      expect(find.text('No missing albums'), findsNothing);
      expect(_row(1), findsOneWidget);
      expect(_filter(tester, 'all').selected, isTrue);
    });

    testWidgets('it never says No missing albums for albums that are stale', (
      tester,
    ) async {
      _screen(tester, 400);
      complete();
      await screens.open(tester, _route);
      server.goOffline();
      await tester.drag(find.byType(Scrollable).last, const Offset(0, 300));
      await tester.pump();
      await tester.tap(find.byTooltip('Refresh'));
      await tester.pumpAndSettle();
      await _choose(tester, 'missing');

      expect(find.text('No missing albums'), findsNothing);
      expect(
        find.textContaining('may be out of date'),
        findsAtLeastNWidgets(1),
      );
      expect(
        find.textContaining('None of the saved albums matches Missing'),
        findsOneWidget,
      );
      expect(find.text('Show all'), findsOneWidget);
    });

    testWidgets('no chips are offered when the albums could not be read', (
      tester,
    ) async {
      _screen(tester, 400);
      server.overrides['album'] = FakeLidarr.body('{}', status: 500);
      await screens.open(tester, _route);

      expect(find.text('Retry albums'), findsOneWidget);
      expect(_chip('missing'), findsNothing);
      expect(find.text('No missing albums'), findsNothing);
    });
  });

  group('a long discography', () {
    testWidgets('builds only the rows near the screen', (tester) async {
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
      await screens.open(tester, _route);
      await _choose(tester, 'missing');

      expect(find.text('Missing 302'), findsOneWidget);
      expect(
        find.text('302 of 303 albums', skipOffstage: false),
        findsOneWidget,
      );
      final built = find
          .byType(AlbumRow, skipOffstage: false)
          .evaluate()
          .length;
      expect(built, greaterThan(0));
      expect(built, lessThan(30));
    });
  });

  group('a long discography as covers', () {
    testWidgets('builds only the covers near the screen', (tester) async {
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
      await screens.open(tester, _route);
      await _choose(tester, 'missing');
      await tester.ensureVisible(_toggle);
      await tester.tap(_toggle);
      await tester.pumpAndSettle();

      expect(
        find.text('302 of 303 albums', skipOffstage: false),
        findsOneWidget,
      );
      final tiles = find.byWidgetPredicate((widget) {
        final key = widget.key;
        return key is ValueKey<String> && key.value.startsWith('album-cover-');
      }, skipOffstage: false);
      final built = tiles.evaluate().length;
      expect(built, greaterThan(0));
      expect(built, lessThan(30));
      expect(_cover(2), findsNothing);
    });
  });

  group('at 320 dp and large text', () {
    for (final scale in [1.0, 1.5, 2.0, 2.5, 3.0]) {
      testWidgets('the chips wrap, are 48 dp and show every word at '
          '${scale * 100}%', (tester) async {
        _screen(tester, 320);
        useTextScale(tester, scale);
        await screens.open(tester, _route, textScale: scale);
        await _choose(tester, 'missing');

        expect(tester.takeException(), isNull);
        expectChipLabelsFit([
          'All 3',
          'Missing 2',
          'Monitored 2',
          'Unmonitored 1',
        ]);
        for (final name in ['all', 'missing', 'monitored', 'unmonitored']) {
          expect(
            tester.getSize(_chip(name)).height,
            greaterThanOrEqualTo(48),
            reason: '$name at $scale',
          );
          if (scale >= 1.3) {
            expect(
              tester.getRect(_chip(name)).right,
              lessThanOrEqualTo(320),
              reason: '$name at $scale',
            );
          }
        }
        expectTextFits(find.text('2 of 3 albums'));
      });
    }

    for (final (label, trueBlack) in [
      ('light and dark', false),
      ('true black', true),
    ]) {
      testWidgets('are readable and reachable in $label', (tester) async {
        _screen(tester, 320, 640);
        useTextScale(tester, 3);
        final handle = tester.ensureSemantics();
        if (trueBlack) {
          screens.darkTheme = ArrTheme.dark(trueBlack: true);
          tester.platformDispatcher.platformBrightnessTestValue =
              Brightness.dark;
          addTearDown(
            tester.platformDispatcher.clearPlatformBrightnessTestValue,
          );
        }
        await screens.open(tester, _route, textScale: 3);
        await _choose(tester, 'missing');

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
      await screens.open(tester, _route);
      await _choose(tester, 'missing');

      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).last);
      final background =
          scaffold.backgroundColor ??
          Theme.of(tester.element(_chip('missing'))).scaffoldBackgroundColor;
      expect(background.computeLuminance(), lessThan(0.01));
      final tone = ItemStateColors.ofContext(tester.element(_chip('missing')))
          .missing;
      expect(tone.container.computeLuminance(), lessThan(0.2));
    });
  });
}
