library;

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'services_strip_test.dart' show noon;
import 'support.dart';

const _offers = {
  CapabilityKind.calendar,
  CapabilityKind.health,
  CapabilityKind.queue,
  CapabilityKind.library,
};

Movie _movie(String instance, int id, String title, int year) => Movie(
  ref: ItemRef(instanceId: instance, kind: MediaKind.movie, remoteId: id),
  title: title,
  sortTitle: title,
  monitored: true,
  state: ItemState.downloaded,
  year: year,
);

Series _series(String instance, int id, String title, int seasons) => Series(
  ref: ItemRef(instanceId: instance, kind: MediaKind.series, remoteId: id),
  title: title,
  sortTitle: title,
  monitored: true,
  state: ItemState.downloaded,
  seasonCount: seasons,
);

Artist _artist(String instance, int id, String title, int albums) => Artist(
  ref: ItemRef(instanceId: instance, kind: MediaKind.artist, remoteId: id),
  title: title,
  sortTitle: title,
  monitored: true,
  state: ItemState.downloaded,
  albumCount: albums,
);

Author _author(String instance, int id, String title, int books) => Author(
  ref: ItemRef(instanceId: instance, kind: MediaKind.author, remoteId: id),
  title: title,
  sortTitle: title,
  monitored: true,
  state: ItemState.downloaded,
  totalBookCount: books,
);

void _hold(HomeHarness home, String name, List<LibraryItem> items) {
  final library = home.server(name).library..items.addAll(items);
  library.cached = Cached(items, fetchedAt: noon);
}

Future<String> _factOn(WidgetTester tester, DateTime now) async {
  final home = await HomeHarness.start(
    tester,
    now: now,
    names: const ['Films', 'Shows', 'Music', 'Books'],
    size: const Size(400, 3600),
    offers: _offers,
  );
  _hold(home, 'Films', [_movie(home.ids['Films']!, 1, 'Metropolis', 1927)]);
  _hold(home, 'Shows', [_series(home.ids['Shows']!, 1, 'Long Show', 14)]);
  _hold(home, 'Music', [_artist(home.ids['Music']!, 1, 'Band', 9)]);
  _hold(home, 'Books', [_author(home.ids['Books']!, 1, 'Writer', 12)]);
  await home.pump(tester);
  await tester.pumpAndSettle();
  await tester.pump(const Duration(milliseconds: 100));
  final fact = find.byKey(const ValueKey('library-numbers-fact'));
  await tester.scrollUntilVisible(
    fact,
    200,
    scrollable: find.byType(Scrollable).first,
  );
  final text = tester.widget<Text>(fact).data!;
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 300)),
  );
  await tester.pump();
  await tester.pump(const Duration(seconds: 11));
  await home.stop(tester);
  return text;
}

void main() {
  testWidgets('the fun fact is the same all day and changes at midnight', (
    tester,
  ) async {
    final morning = await _factOn(tester, DateTime(2026, 11, 26, 0, 5));
    final night = await _factOn(tester, DateTime(2026, 11, 26, 23, 55));
    final next = await _factOn(tester, DateTime(2026, 11, 27, 0, 5));

    expect(night, morning);
    expect(next, isNot(morning));
  });

  testWidgets('four days show four different facts, and a week repeats', (
    tester,
  ) async {
    final days = <String>[];
    for (var day = 0; day < 8; day++) {
      days.add(await _factOn(tester, DateTime(2026, 11, 26 + day, 12)));
    }

    expect(days.take(4).toSet(), hasLength(4));
    expect(days.skip(4).toList(), days.take(4).toList());
    expect(
      days.toSet(),
      containsAll([
        'Longest series: Long Show, 14 seasons',
        'Oldest film: Metropolis, 1927',
        'Most albums: Band, 9',
        'Most books: Writer, 12',
      ]),
    );
  });
}
