import 'package:arr_client/app/localization.dart';
import 'package:arr_client/features/library/library_entry.dart';
import 'package:arr_client/features/library/library_tiles.dart';
import 'package:arr_client/features/library/state_appearance.dart';
import 'package:arr_client/src/l10n/generated/app_localizations.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

class _NoArtwork implements ArtworkLoader {
  @override
  ImageProvider<Object>? image(MediaImage image) => null;
}

LibraryEntry _entry(ItemState state, {int? id}) => LibraryEntry(
  Movie(
    ref: ItemRef(
      instanceId: 'radarr',
      kind: MediaKind.movie,
      remoteId: id ?? state.index,
    ),
    title: 'Film ${state.name}',
    sortTitle: 'film ${state.name}',
    year: 2020,
    monitored: true,
    state: state,
  ),
);

Widget _app(Widget body) => MaterialApp(
  theme: ArrTheme.light(),
  darkTheme: ArrTheme.dark(),
  localizationsDelegates: appLocalizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(body: body),
);

double _contrast(Color a, Color b) {
  final x = a.computeLuminance();
  final y = b.computeLuminance();
  final light = x > y ? x : y;
  final dark = x > y ? y : x;
  return (light + 0.05) / (dark + 0.05);
}

Color _over(Color top, Color below) => Color.alphaBlend(top, below);

Widget _grid(double width) {
  return Builder(
    builder: (context) => GridView.builder(
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 16,
        crossAxisSpacing: 8,
        mainAxisExtent: LibraryGridTile.height(
          context,
          width,
          showsInstance: false,
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      itemCount: ItemState.values.length,
      itemBuilder: (context, index) => LibraryGridTile(
        entry: _entry(ItemState.values[index]),
        artwork: _NoArtwork(),
        width: width,
        fact: null,
        onTap: () {},
      ),
    ),
  );
}

void main() {
  testWidgets('a tile with no file is not tinted or barred in red', (
    tester,
  ) async {
    useScreenSize(tester, 400, 1600);
    await tester.pumpWidget(
      _app(
        ListView(
          children: [
            for (final state in ItemState.values)
              SizedBox(
                height: 120,
                child: LibraryListTile(
                  entry: _entry(state),
                  artwork: _NoArtwork(),
                  fact: null,
                  onTap: () {},
                ),
              ),
            SizedBox(
              height: 400,
              child: Row(
                children: [
                  for (final state in ItemState.values)
                    SizedBox(
                      width: 56,
                      child: LibraryGridTile(
                        entry: _entry(state),
                        artwork: _NoArtwork(),
                        width: 56,
                        fact: null,
                        onTap: () {},
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    expect(find.byType(StateAccent), findsNothing);
    const colours = ItemStateColors.light;
    for (final state in ItemState.values) {
      final tone = colours.of(state);
      final tinted = find.byWidgetPredicate(
        (widget) =>
            widget is Ink &&
            (widget.decoration as BoxDecoration?)?.color == tone.container,
      );
      expect(tinted, findsNothing, reason: 'tint of $state');
      final bar = find.byWidgetPredicate(
        (widget) => widget is ColoredBox && widget.color == tone.accent,
      );
      expect(bar, findsNothing, reason: 'bar of $state');
    }
  });

  testWidgets('the missing state is a small chip with icon and word', (
    tester,
  ) async {
    useScreenSize(tester, 400, 800);
    await tester.pumpWidget(
      _app(
        Center(
          child: SizedBox(
            width: 140,
            height: 360,
            child: LibraryGridTile(
              entry: _entry(ItemState.missing),
              artwork: _NoArtwork(),
              width: 140,
              fact: null,
              onTap: () {},
            ),
          ),
        ),
      ),
    );

    final chip = find.byType(CoverStateChip);
    expect(chip, findsOneWidget);
    expect(
      find.descendant(of: chip, matching: find.text('Missing')),
      findsOneWidget,
    );
    final icon = tester.widget<Icon>(
      find.descendant(of: chip, matching: find.byType(Icon)),
    );
    expect(icon.icon, ItemState.missing.icon);
    expect(icon.color, ItemStateColors.dark.missing.accent);
    final box = tester.widget<DecoratedBox>(
      find.descendant(of: chip, matching: find.byType(DecoratedBox)).first,
    );
    expect((box.decoration as BoxDecoration).color, CinemaColors.dark.scrim);
    expect(tester.getSize(chip).width, lessThan(140));
    expect(tester.getSize(chip).height, lessThan(32));
  });

  testWidgets('the tile chip stays silent, adds no tooltip and leaves the '
      'tile its long press', (tester) async {
    useScreenSize(tester, 400, 800);
    var longPresses = 0;
    await tester.pumpWidget(
      _app(
        Center(
          child: SizedBox(
            width: 140,
            height: 360,
            child: LibraryGridTile(
              entry: _entry(ItemState.missing),
              artwork: _NoArtwork(),
              width: 140,
              fact: null,
              onTap: () {},
              onLongPress: () => longPresses++,
            ),
          ),
        ),
      ),
    );

    final chip = find.byType(CoverStateChip);
    final widget = tester.widget<CoverStateChip>(chip);
    expect(widget.speaks, isFalse);
    expect(widget.tooltip, isFalse);
    expect(
      find.descendant(of: chip, matching: find.byType(Tooltip)),
      findsNothing,
    );
    await tester.longPress(
      find.descendant(of: chip, matching: find.text('Missing')),
    );
    await tester.pump(const Duration(seconds: 1));
    expect(longPresses, 1);
  });

  for (final width in [88.0, 112.0, 144.0]) {
    testWidgets('the chip keeps its whole word at 10 sp or more on a '
        '${width.round()} dp tile, for every state', (tester) async {
      useScreenSize(tester, 400, 800);
      await tester.pumpWidget(
        _app(
          Align(
            alignment: Alignment.topLeft,
            child: Column(
              children: [
                for (final state in ItemState.values)
                  SizedBox(
                    width: width,
                    child: Align(
                      alignment: AlignmentDirectional.topEnd,
                      child: Builder(
                        builder: (context) => CoverStateChip(
                          state: state,
                          word: state.label(AppLocalizations.of(context)),
                          limit: width - 8,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      for (final state in ItemState.values) {
        final chip = find.ancestor(
          of: find.byIcon(state.icon),
          matching: find.byType(CoverStateChip),
        );
        expect(chip, findsOneWidget, reason: '$state');
        expect(tester.getSize(chip).width, lessThanOrEqualTo(width - 8));
        final word = find.descendant(of: chip, matching: find.byType(Text));
        final text = tester.widget<Text>(word);
        expect(
          text.style!.fontSize!,
          greaterThanOrEqualTo(10),
          reason: '$state',
        );
        expect(text.textScaler, TextScaler.noScaling);
        expect(text.maxLines, 2);
        expect(
          find.descendant(of: chip, matching: find.byType(FittedBox)),
          findsNothing,
          reason: '$state is never shrunk to fit',
        );
        expect(
          find.descendant(of: chip, matching: find.byType(Column)),
          width < CoverStateChip.stackBelow ? findsOneWidget : findsNothing,
          reason: '$state stacks only on the narrow tile',
        );
      }
    });
  }

  testWidgets('the grid tile drops the state line under the poster', (
    tester,
  ) async {
    useScreenSize(tester, 400, 800);
    await tester.pumpWidget(
      _app(
        Center(
          child: SizedBox(
            width: 140,
            height: 360,
            child: LibraryGridTile(
              entry: _entry(ItemState.downloaded),
              artwork: _NoArtwork(),
              width: 140,
              fact: null,
              onTap: () {},
            ),
          ),
        ),
      ),
    );

    expect(find.byType(TileStateLine), findsNothing);
    expect(find.text('Downloaded'), findsOneWidget);
  });

  testWidgets('every state is spoken in words, chip or no chip', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    useScreenSize(tester, 400, 1200);
    await tester.pumpWidget(
      _app(
        ListView(
          children: [
            for (final state in ItemState.values)
              SizedBox(
                height: 120,
                child: LibraryListTile(
                  entry: _entry(state),
                  artwork: _NoArtwork(),
                  fact: null,
                  onTap: () {},
                ),
              ),
          ],
        ),
      ),
    );
    final strings = AppLocalizations.of(
      tester.element(find.byType(Scaffold).first),
    );
    for (final state in ItemState.values) {
      expect(
        find.bySemanticsLabel(RegExp(state.label(strings))),
        findsWidgets,
        reason: '$state',
      );
    }
    handle.dispose();
  });

  testWidgets('the grid tile label says the state and hides the chip', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    useScreenSize(tester, 400, 800);
    await tester.pumpWidget(
      _app(
        Center(
          child: SizedBox(
            width: 140,
            height: 360,
            child: LibraryGridTile(
              entry: _entry(ItemState.missing),
              artwork: _NoArtwork(),
              width: 140,
              fact: null,
              onTap: () {},
            ),
          ),
        ),
      ),
    );
    expect(
      find.bySemanticsLabel('Film missing, 2020, Missing'),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel('Missing'), findsNothing);
    handle.dispose();
  });

  testWidgets('artwork off keeps the title once under the poster', (
    tester,
  ) async {
    useScreenSize(tester, 400, 800);
    await tester.pumpWidget(
      _app(
        Center(
          child: SizedBox(
            width: 140,
            height: 360,
            child: LibraryGridTile(
              entry: _entry(ItemState.missing),
              artwork: _NoArtwork(),
              width: 140,
              fact: null,
              onTap: () {},
            ),
          ),
        ),
      ),
    );
    expect(find.text('Film missing'), findsOneWidget);
  });

  testWidgets('artwork off with the title hidden shows the title in type', (
    tester,
  ) async {
    useScreenSize(tester, 400, 800);
    await tester.pumpWidget(
      _app(
        Center(
          child: SizedBox(
            width: 140,
            height: 360,
            child: LibraryGridTile(
              entry: _entry(ItemState.missing),
              artwork: _NoArtwork(),
              width: 140,
              fact: null,
              display: const LibraryDisplay(shown: {LibraryDetail.progress}),
              onTap: () {},
            ),
          ),
        ),
      ),
    );
    final placeholder = tester.widget<ArtworkPlaceholder>(
      find.byType(ArtworkPlaceholder),
    );
    expect(placeholder.typographic, isTrue);
    expect(
      find.descendant(
        of: find.byType(ArtworkPlaceholder),
        matching: find.text('Film missing'),
      ),
      findsOneWidget,
    );
  });

  test('the chip icon and word stay at 4.5 to 1 on the dark scrim', () {
    final white = _over(CinemaColors.dark.scrim, const Color(0xFFFFFFFF));
    for (final state in ItemState.values) {
      expect(
        _contrast(ItemStateColors.dark.of(state).accent, white),
        greaterThanOrEqualTo(4.5),
        reason: '$state icon on a white poster',
      );
    }
    expect(_contrast(CinemaColors.dark.text, white), greaterThanOrEqualTo(4.5));
  });

  testWidgets('a long library builds only the rows near the screen', (
    tester,
  ) async {
    useScreenSize(tester, 400, 800);
    await tester.pumpWidget(
      _app(
        ListView.builder(
          itemExtent: 120,
          itemCount: 500,
          itemBuilder: (context, index) => LibraryListTile(
            entry: _entry(ItemState.missing, id: index),
            artwork: _NoArtwork(),
            fact: null,
            onTap: () {},
          ),
        ),
      ),
    );
    expect(
      find.byType(LibraryListTile, skipOffstage: false).evaluate().length,
      lessThan(30),
    );
  });

  testWidgets('a long grid builds only the tiles near the screen', (
    tester,
  ) async {
    useScreenSize(tester, 400, 800);
    await tester.pumpWidget(
      _app(
        GridView.builder(
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisExtent: 300,
          ),
          itemCount: 500,
          itemBuilder: (context, index) => LibraryGridTile(
            entry: _entry(ItemState.missing, id: index),
            artwork: _NoArtwork(),
            width: 150,
            fact: null,
            onTap: () {},
          ),
        ),
      ),
    );
    expect(
      find.byType(LibraryGridTile, skipOffstage: false).evaluate().length,
      lessThan(30),
    );
  });

  for (var step = 4; step <= 12; step++) {
    final scale = step * 0.25;
    testWidgets(
      'grid tiles fit at 320 dp and text ${scale}x in light, dark and black',
      (tester) async {
        useScreenSize(tester, narrowWidth, 4000);
        useTextScale(tester, scale);
        await tester.pumpWidget(_app(_grid(140)));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        final sizes = {
          for (final element in find.byType(LibraryGridTile).evaluate())
            tester.getSize(find.byWidget(element.widget)),
        };
        expect(sizes, hasLength(1), reason: 'every tile has the same height');
        await expectAccessible(tester);
      },
    );
  }
}
