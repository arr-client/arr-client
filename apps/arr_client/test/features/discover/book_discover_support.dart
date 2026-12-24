library;

import 'dart:async';

import 'package:arr_client/app/navigation/locations.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/fake_library.dart';
import '../home/services_strip_test.dart' show noon, tapTile;
import '../home/support.dart';

const offers = {
  CapabilityKind.calendar,
  CapabilityKind.health,
  CapabilityKind.queue,
  CapabilityKind.wanted,
  CapabilityKind.command,
  CapabilityKind.library,
  CapabilityKind.lookup,
  CapabilityKind.history,
};

Future<void> finish(WidgetTester tester, HomeHarness home) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 300)),
  );
  await tester.pump();
  await tester.pump(const Duration(seconds: 11));
  await home.stop(tester);
}

GoRouter routerOf(WidgetTester tester) =>
    tester.widget<MaterialApp>(find.byType(MaterialApp)).routerConfig!
        as GoRouter;

Future<HomeHarness> openDiscover(
  WidgetTester tester, {
  required BookShelfLibrary Function(String instanceId) library,
  Size size = const Size(400, 3600),
  double textScale = 1,
  bool trueBlack = false,
  bool artwork = true,
  ArtworkSpy? spy,
  bool throughServicePage = false,
}) async {
  final home = await HomeHarness.start(
    tester,
    now: noon,
    names: const ['Books'],
    size: size,
    category: ModuleCategory.books,
    itemKind: MediaKind.book,
    offers: offers,
  );
  final id = home.ids['Books']!;
  final shelf = library(id)
    ..route = (ref) => ModuleRoute(
      instanceId: ref.instanceId,
      path: 'home/items/${ref.remoteId}',
    );
  home.server('Books').library = shelf;
  if (!artwork) {
    await home.app.services.preferences.setLoadThirdPartyArtwork(false);
  }
  await home.pump(
    tester,
    textScale: textScale,
    trueBlack: trueBlack,
    overrides: [?spy?.override],
  );
  if (throughServicePage) {
    await tapTile(tester, 'Books');
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Discover books'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Discover books'));
  } else {
    unawaited(routerOf(tester).push<void>(serviceDiscoverLocation(id)));
  }
  await tester.pumpAndSettle();
  await tester.pump(const Duration(milliseconds: 100));
  return home;
}

Finder cardOf(String title) => find.byWidgetPredicate(
  (widget) => widget is PosterCard && widget.title == title,
  skipOffstage: false,
);

Finder buttonOf(String title, String label) => find.descendant(
  of: find.ancestor(of: cardOf(title), matching: find.byType(Column)).first,
  matching: find.widgetWithText(TextButton, label),
);

Finder get allCards => find.byType(PosterCard, skipOffstage: false);

ItemRef authorOf(String instanceId, int id) =>
    ItemRef(instanceId: instanceId, kind: MediaKind.author, remoteId: id);

Book bookOf(
  int id, {
  String instanceId = 'x',
  int author = 1,
  String? title,
  ItemState state = ItemState.missing,
  bool monitored = true,
  bool hasFile = false,
  DateTime? released,
  String? series,
  List<String> genres = const [],
  DateTime? added,
  List<MediaImage> images = const [],
}) => Book(
  ref: ItemRef(instanceId: instanceId, kind: MediaKind.book, remoteId: id),
  title: title ?? 'Book $id',
  sortTitle: (title ?? 'Book $id').toLowerCase(),
  monitored: monitored,
  state: hasFile ? ItemState.downloaded : state,
  hasFile: hasFile,
  releaseDate: released,
  seriesTitle: series,
  genres: genres,
  addedAt: added,
  images: images,
  parent: authorOf(instanceId, author),
  parentTitle: 'Author $author',
);

BookSeries seriesOf(
  int id,
  String title,
  List<(int bookId, int order, String? position)> entries,
) => BookSeries(
  id: id,
  title: title,
  entries: [
    for (final (bookId, order, position) in entries)
      BookSeriesEntry(bookId: bookId, order: order, position: position),
  ],
);

class BookShelfLibrary extends FakeLibrary
    implements LibraryShelves, AuthorSeriesEntry {
  BookShelfLibrary({super.items}) : super(itemKind: MediaKind.author);

  final series = <int, List<BookSeries>>{};
  final seriesFailures = <int>{};
  final seriesReads = <int>[];
  final monitored = <ItemRef>[];
  void Function(ItemRef ref)? onMonitor;
  ServiceFailure? monitorFailure;

  @override
  LibraryProvider get shelf => this;

  @override
  ServiceResult<List<BookSeries>> seriesOfAuthor(ItemRef author) async {
    seriesReads.add(author.remoteId);
    if (seriesFailures.contains(author.remoteId)) {
      return const Err(Unreachable());
    }
    return Ok(series[author.remoteId] ?? const []);
  }

  @override
  ServiceResult<void> setMonitored(MediaTarget target, bool monitored) async {
    this.monitored.add(target.item);
    if (monitorFailure case final failure?) return Err(failure);
    onMonitor?.call(target.item);
    return const Ok(null);
  }
}
