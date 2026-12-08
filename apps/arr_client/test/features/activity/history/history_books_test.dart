import 'package:arr_client/features/artwork/row_thumbnail.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';

import '../../../text_fits.dart';
import '../queue/support.dart';
import 'support.dart';

ItemRef _book(int id) =>
    ItemRef(instanceId: 'any', kind: MediaKind.book, remoteId: id);

final _cover = [
  MediaImage(
    type: MediaImageType.cover,
    remoteUrl: Uri.parse('https://images.invalid/book.jpg'),
  ),
];

const _long = 'An Author With Several Names - A Large Book With Long Parts';

HistoryEvent _event(
  int id, {
  String? name,
  List<MediaImage> images = const [],
}) => HistoryEvent(
  id: id,
  eventType: HistoryEventType.grabbed,
  date: DateTime.utc(2026, 3, 1, 12),
  sourceTitle: 'Release $id',
  itemRef: _book(id),
  seriesTitle: name,
  images: images,
);

void main() {
  late ActivityModule module;

  setUp(() => module = ActivityModule(controlled: {'Cellar'}));

  testWidgets('a history row names author and book and shows the cover', (
    tester,
  ) async {
    useScreen(tester, const Size(400, 1600));
    module.controlledOf('Cellar').pages = [
      [_event(1, name: 'Author - Book', images: _cover), _event(2)],
    ];
    final (app, _) = await startWith(tester, module, ['Cellar']);
    await openHistoryTab(tester);

    expect(find.text('Book: Author - Book'), findsOneWidget);
    expect(find.textContaining('Series:'), findsNothing);
    expect(find.byType(PosterThumbnail), findsOneWidget);

    await tester.tap(find.text('Release 1').first);
    await step(tester);

    expect(
      find.descendant(
        of: find.byType(BottomSheet),
        matching: find.text('Book: Author - Book'),
      ),
      findsOneWidget,
    );
    await app.stop(tester);
  });

  testWidgets('a blocklist entry names the book, or the author alone', (
    tester,
  ) async {
    useScreen(tester, const Size(400, 1600));
    module.of('Cellar').blocked = [
      [
        blocked(
          1,
          series: 'Author - Book',
          ref: _book(1),
          subjectKind: MediaKind.book,
          images: _cover,
        ),
        blocked(
          2,
          series: 'Other Author',
          ref: _book(2),
          subjectKind: MediaKind.author,
        ),
      ],
    ];
    final (app, _) = await startWith(tester, module, ['Cellar']);
    await openBlocklist(tester);

    expect(find.text('Book: Author - Book'), findsOneWidget);
    expect(find.text('Author: Other Author'), findsOneWidget);
    expect(find.byType(PosterThumbnail), findsOneWidget);
    expect(find.byIcon(Icons.block_outlined), findsOneWidget);
    await app.stop(tester);
  });

  for (final blocklist in [false, true]) {
    final where = blocklist ? 'blocklist' : 'history';
    testWidgets('a long name in the $where fits 320 dp at 200% text', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final semantics = tester.ensureSemantics();
      useScreen(tester, const Size(320, 640));
      module.of('Cellar').blocked = [
        [
          blocked(
            1,
            series: _long,
            ref: _book(1),
            subjectKind: MediaKind.book,
            images: _cover,
          ),
        ],
      ];
      module.controlledOf('Cellar').pages = [
        [_event(1, name: _long, images: _cover)],
      ];
      final (app, _) = await startWith(tester, module, ['Cellar']);
      if (blocklist) {
        await openBlocklist(tester);
      } else {
        await openHistoryTab(tester);
      }

      await tester.scrollUntilVisible(
        find.textContaining('An Author With'),
        100,
        scrollable: find
            .descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(tester.takeException(), isNull);
      expectTextFits(find.textContaining('An Author With'));
      await expectAccessibleThroughout(tester);
      semantics.dispose();
      await app.stop(tester);
    });
  }
}
