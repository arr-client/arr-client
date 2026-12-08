library;

import 'package:arr_client/app/localization.dart';
import 'package:arr_client/features/library/library_display_data.dart';
import 'package:arr_client/features/library/library_display_sheet.dart';
import 'package:arr_client/features/library/library_entry.dart';
import 'package:arr_client/features/library/library_fast_scroll.dart';
import 'package:arr_client/features/library/library_fast_scroll_index.dart';
import 'package:arr_client/features/library/library_fast_scroll_labels.dart';
import 'package:arr_client/src/l10n/generated/app_localizations.dart';
import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../text_fits.dart';

class _Displays extends LibraryDisplayNotifier {
  _Displays() : super(MediaKind.series);

  @override
  LibraryDisplays build() => const LibraryDisplays();
}

Future<void> _pump(WidgetTester tester, Widget sheet) async {
  tester.view
    ..physicalSize = const Size(320, 640)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        libraryDisplayProvider(MediaKind.series).overrideWith(_Displays.new),
      ],
      child: MaterialApp(
        theme: ArrTheme.light(),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(3)),
          child: child!,
        ),
        home: Scaffold(body: sheet),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('the poster size chips show whole labels at large text', (
    tester,
  ) async {
    await _pump(
      tester,
      const LibraryDisplaySheet(
        kind: MediaKind.series,
        layout: LibraryLayout.grid,
      ),
    );

    expectChipLabelsFit(['Small', 'Medium', 'Large']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the jump list chips show whole labels at large text', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    const labels = ['television · A', 'September 2025'];
    final index = FastScrollIndex.build([
      for (final label in labels)
        LibraryEntry(
          Movie(
            ref: ItemRef(
              instanceId: 'one',
              kind: MediaKind.movie,
              remoteId: label.length,
            ),
            title: label,
            sortTitle: label,
            monitored: true,
            state: ItemState.downloaded,
          ),
        ),
    ], (entry) => (shown: entry.item.title, spoken: 'Spoken ${entry.sortKey}'));
    await _pump(
      tester,
      FastScrollSheet(index: index, group: FastScrollGroup.letter, current: 0),
    );

    expectChipLabelsFit(labels);
    expect(
      find.bySemanticsLabel(RegExp('^Spoken ')),
      findsNWidgets(labels.length),
    );
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });
}
