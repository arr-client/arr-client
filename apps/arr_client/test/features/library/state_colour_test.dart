import 'package:arr_client/app/localization.dart';
import 'package:arr_client/features/library/library_entry.dart';
import 'package:arr_client/features/library/library_query.dart';
import 'package:arr_client/features/library/library_tiles.dart';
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

LibraryEntry _entry(ItemState state) => LibraryEntry(
  Movie(
    ref: ItemRef(
      instanceId: 'radarr',
      kind: MediaKind.movie,
      remoteId: state.index,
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

void main() {
  testWidgets('rows and cards wear the colour, icon and word of their state', (
    tester,
  ) async {
    useScreenSize(tester, 400, 1600);
    final artwork = _NoArtwork();
    await tester.pumpWidget(
      _app(
        ListView(
          children: [
            for (final state in ItemState.values)
              SizedBox(
                height: 120,
                child: LibraryListTile(
                  entry: _entry(state),
                  artwork: artwork,
                  sortField: LibrarySortField.title,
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
                        artwork: artwork,
                        width: 56,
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

    const colours = ItemStateColors.light;
    for (final state in ItemState.values) {
      final tone = colours.of(state);
      for (final tile in [LibraryListTile, LibraryGridTile]) {
        final finder = find.ancestor(
          of: find.text('Film ${state.name}'),
          matching: find.byType(tile),
        );
        expect(finder, findsOneWidget, reason: '$tile $state');
        final accent = find.descendant(
          of: find.ancestor(
            of: find.text('Film ${state.name}'),
            matching: find.byType(StateAccent),
          ),
          matching: find.byWidgetPredicate(
            (widget) => widget is ColoredBox && widget.color == tone.accent,
          ),
        );
        expect(accent, findsWidgets, reason: 'bar of $tile $state');
        final tinted = find.descendant(
          of: finder,
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is Ink &&
                (widget.decoration as BoxDecoration?)?.color == tone.container,
          ),
        );
        expect(tinted, findsWidgets, reason: 'tint of $tile $state');
      }
      expect(find.byIcon(state.stateIcon), findsWidgets, reason: '$state');
    }
  });
}
