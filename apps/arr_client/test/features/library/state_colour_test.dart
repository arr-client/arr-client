import 'package:arr_client/app/localization.dart';
import 'package:arr_client/features/library/library_entry.dart';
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
  testWidgets('cards carry the colour key as a small chip with icon and word', (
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
                        artwork: artwork,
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

    for (final state in ItemState.values) {
      final tone = ItemStateColors.dark.of(state);
      final chip = find.ancestor(
        of: find.byIcon(state.stateIcon),
        matching: find.byType(StateCornerChip),
      );
      expect(chip, findsOneWidget, reason: 'chip of $state');
      final icon = tester.widget<Icon>(
        find.descendant(of: chip, matching: find.byType(Icon)),
      );
      expect(icon.color, tone.accent, reason: 'chip icon of $state');
      expect(find.byIcon(state.stateIcon), findsWidgets, reason: '$state');
    }
    expect(find.byType(StateAccent), findsNothing);
  });
}
