import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';

import '../../../app/support.dart';
import 'releases_screen_test.dart';

class FakeSonarrReleases extends FakeReleases implements ReleaseControls {
  final matches = <(Release, ReleaseMatch)>[];

  @override
  ServiceResult<void> grabAs(Release release, ReleaseMatch match) async {
    matches.add((release, match));
    return const Ok(null);
  }
}

class _Episodes implements LibraryProvider {
  _Episodes(this.module);

  final SonarrModule module;

  String get instance => module.instanceId;

  ItemRef get seriesRef =>
      ItemRef(instanceId: instance, kind: MediaKind.series, remoteId: 1);

  Episode episode(int id, int season, int number) => Episode(
    ref: ItemRef(instanceId: instance, kind: MediaKind.episode, remoteId: id),
    title: 'Part $number',
    sortTitle: 'part $number',
    monitored: true,
    state: ItemState.missing,
    seasonNumber: season,
    episodeNumber: number,
    hasFile: false,
    parent: seriesRef,
    parentTitle: 'The Show',
  );

  @override
  MediaKind get itemKind => MediaKind.series;

  @override
  ServiceResult<LibraryItem> item(ItemRef ref) async => Ok(episode(31, 1, 1));

  @override
  ServiceResult<List<LibraryItem>> children(ItemRef parent) async => Ok([
    episode(31, 1, 1),
    episode(32, 1, 2),
    episode(33, 1, 3),
    episode(41, 2, 1),
  ]);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class SonarrModule extends FakeModule {
  SonarrModule({this.controls = true})
    : super('shows', offers: {CapabilityKind.release, CapabilityKind.library});

  final bool controls;

  var instanceId = '';

  final fake = FakeSonarrReleases();

  @override
  T? capability<T extends Capability>(InstanceContext context) {
    final Capability? found = switch (T) {
      const (ReleaseProvider) => controls ? fake : PlainReleases(fake),
      const (LibraryProvider) => _Episodes(this),
      _ => null,
    };
    return found as T?;
  }
}

class PlainReleases implements ReleaseProvider {
  PlainReleases(this.inner);

  final FakeReleases inner;

  @override
  ServiceResult<List<Release>> releases(MediaTarget target) =>
      inner.releases(target);

  @override
  ServiceResult<void> grab(Release release) => inner.grab(release);
}

void main() {
  late TestApp app;
  late SonarrModule module;
  late String instance;

  MediaTarget target() => MediaTarget(
    ItemRef(instanceId: instance, kind: MediaKind.episode, remoteId: 31),
  );

  Future<void> open(
    WidgetTester tester, {
    required List<Release> found,
    bool controls = true,
    Size size = const Size(400, 2400),
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    module = SonarrModule(controls: controls);
    module.fake.found = found;
    app = await TestApp.start(tester, modules: [module]);
    instance = await app.add(module, 'Cellar');
    module.instanceId = instance;
    await app.pump(tester);
    app.services.registry.scope!
        .instance(instance)!
        .context
        .navigator
        .openReleases(target())
        .ignore();
    await step(tester);
  }

  Finder overrideButton(String title) => find.ancestor(
    of: find.bySemanticsLabel('Override and download: $title'),
    matching: find.byType(TextButton),
  );

  Future<void> choose(WidgetTester tester, String item) async {
    await tester.tap(find.byTooltip('Sort'));
    await step(tester);
    await tester.tap(
      find.ancestor(
        of: find.text(item),
        matching: find.byWidgetPredicate(
          (widget) => widget is CheckedPopupMenuItem,
        ),
      ),
    );
    await step(tester);
  }

  List<String> order(WidgetTester tester, List<String> titles) =>
      [
        for (final title in titles)
          if (find.text(title).evaluate().isNotEmpty) title,
      ]..sort(
        (a, b) => tester
            .getTopLeft(find.text(a))
            .dy
            .compareTo(tester.getTopLeft(find.text(b)).dy),
      );

  testWidgets('shows peers, score, flags and the season pack', (tester) async {
    await open(
      tester,
      found: [
        release(
          1,
          seeders: 12,
          leechers: 3,
          score: 25,
          flags: {ReleaseFlag.freeleech, ReleaseFlag.internal},
          fullSeason: true,
        ),
        release(2, protocol: DownloadProtocol.usenet),
      ],
    );

    expect(find.text('Seeders: 12'), findsOneWidget);
    expect(find.text('Leechers: 3'), findsOneWidget);
    expect(find.text('Score: 25'), findsOneWidget);
    expect(find.text('Flags: Freeleech, Internal'), findsOneWidget);
    expect(find.text('Season pack'), findsOneWidget);
    expect(find.textContaining('Flags:'), findsOneWidget);
    await app.stop(tester);
  });

  testWidgets('offers quality, rejections and indexer to sort by', (
    tester,
  ) async {
    const titles = ['Bravo', 'Charlie', 'Alpha'];
    await open(
      tester,
      found: [
        release(1, title: 'Bravo', qualityWeight: 5, indexer: 'Zed'),
        release(
          2,
          title: 'Charlie',
          qualityWeight: 9,
          rejections: ['Too small', 'Wrong language'],
          indexer: 'Mid',
        ),
        release(
          3,
          title: 'Alpha',
          qualityWeight: 1,
          rejections: ['Too small'],
          indexer: 'Abe',
        ),
      ],
    );

    await choose(tester, 'Quality');
    expect(order(tester, titles), ['Charlie', 'Bravo', 'Alpha']);
    await choose(tester, 'Rejections');
    expect(order(tester, titles), ['Bravo', 'Alpha', 'Charlie']);
    await choose(tester, 'Indexer');
    expect(order(tester, titles), ['Alpha', 'Charlie', 'Bravo']);
    await app.stop(tester);
  });

  testWidgets('keeps the order chosen for the next search', (tester) async {
    await open(
      tester,
      found: [
        release(1, title: 'Bravo', qualityWeight: 1),
        release(2, title: 'Charlie', qualityWeight: 9),
      ],
    );
    await choose(tester, 'Quality');
    await tester.pageBack();
    await step(tester);

    app.services.registry.scope!
        .instance(instance)!
        .context
        .navigator
        .openReleases(target())
        .ignore();
    await step(tester);

    expect(order(tester, ['Bravo', 'Charlie']), ['Charlie', 'Bravo']);
    await app.stop(tester);
  });

  testWidgets('a service without release controls has no extra sorts', (
    tester,
  ) async {
    await open(
      tester,
      controls: false,
      found: [
        release(1, downloadAllowed: false, flags: {ReleaseFlag.freeleech}),
      ],
    );

    await tester.tap(find.byTooltip('Sort'));
    await step(tester);

    expect(find.text('Score'), findsOneWidget);
    expect(find.text('Quality'), findsNothing);
    expect(find.text('Rejections'), findsNothing);
    expect(find.textContaining('Override and download'), findsNothing);
    await app.stop(tester);
  });

  testWidgets('offers the override only for an unmatched release', (
    tester,
  ) async {
    await open(
      tester,
      found: [
        release(1, downloadAllowed: false),
        release(2),
        release(3, rejections: ['Too small']),
      ],
    );

    expect(overrideButton('Release 1'), findsOneWidget);
    expect(overrideButton('Release 2'), findsNothing);
    expect(overrideButton('Release 3'), findsNothing);
    await app.stop(tester);
  });

  testWidgets('overrides with the series, season and episodes chosen', (
    tester,
  ) async {
    final unmatched = release(
      1,
      downloadAllowed: false,
      rejections: ['Unknown series'],
    );
    await open(tester, found: [unmatched]);

    await tester.tap(overrideButton('Release 1'));
    await step(tester);

    expect(find.text('Series: The Show'), findsOneWidget);
    expect(find.text('Episode 1: Part 1'), findsOneWidget);
    expect(
      tester
          .widget<CheckboxListTile>(
            find.widgetWithText(CheckboxListTile, 'Episode 1: Part 1'),
          )
          .value,
      isTrue,
    );
    await tester.tap(
      find.widgetWithText(CheckboxListTile, 'Episode 2: Part 2'),
    );
    await step(tester);
    await tester.tap(find.text('Continue'));
    await step(tester);

    expect(find.text('Download as the chosen episodes?'), findsOneWidget);
    expect(find.textContaining('Season 1, episodes: 1, 2'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.textContaining('Unknown series'),
      ),
      findsOneWidget,
    );
    expect(module.fake.matches, isEmpty);
    expect(module.fake.grabs, isEmpty);

    await tester.tap(find.text('Download'));
    await step(tester);

    final (sent, match) = module.fake.matches.single;
    expect(sent, same(unmatched));
    expect(match.seriesId, 1);
    expect(match.episodeIds, [31, 32]);
    expect(module.fake.grabs, isEmpty);
    await app.stop(tester);
  });

  testWidgets('sends nothing when the override is cancelled or empty', (
    tester,
  ) async {
    await open(tester, found: [release(1, downloadAllowed: false)]);

    await tester.tap(overrideButton('Release 1'));
    await step(tester);
    await tester.tap(
      find.widgetWithText(CheckboxListTile, 'Episode 1: Part 1'),
    );
    await step(tester);
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Continue'))
          .onPressed,
      isNull,
    );
    await tester.tap(
      find.widgetWithText(CheckboxListTile, 'Episode 3: Part 3'),
    );
    await step(tester);
    await tester.tap(find.text('Continue'));
    await step(tester);
    await tester.tap(find.text('Cancel'));
    await step(tester);

    expect(module.fake.matches, isEmpty);
    expect(module.fake.grabs, isEmpty);
    await app.stop(tester);
  });

  testWidgets('holds the new controls at 320 dp and 200% text', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final semantics = tester.ensureSemantics();
    await open(
      tester,
      size: const Size(320, 2400),
      found: [
        release(
          1,
          title: 'A.Very.Long.Release.Name.2026.2160p.WEB-DL.DDP5.1.H.265-GRP',
          seeders: 4,
          leechers: 2,
          flags: {ReleaseFlag.freeleech, ReleaseFlag.internal},
          fullSeason: true,
          rejections: ['A reason that is long enough to need several lines'],
          downloadAllowed: false,
        ),
      ],
    );
    await expectAccessibleThroughout(tester);

    final button = overrideButton(
      'A.Very.Long.Release.Name.2026.2160p.WEB-DL.DDP5.1.H.265-GRP',
    );
    await tester.ensureVisible(button);
    await step(tester);
    expect(tester.getSize(button).height, greaterThanOrEqualTo(48));
    await tester.tap(button);
    await step(tester);
    expect(find.text('Override and download'), findsWidgets);
    await expectAccessibleThroughout(tester);
    await tester.tap(find.text('Continue'));
    await step(tester);
    await expectAccessibleThroughout(tester);
    semantics.dispose();
    await app.stop(tester);
  });
}
