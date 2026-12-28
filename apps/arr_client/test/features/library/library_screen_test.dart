library;

import 'dart:async';

import 'package:arr_client/app/app.dart';
import 'package:arr_client/features/library/library_controller.dart';
import 'package:arr_client/features/library/library_filter_sheet.dart';
import 'package:arr_client/features/library/library_tiles.dart';
import 'package:arr_client/features/library/library_view_body.dart';
import 'package:core/core.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../../app/fake_library.dart';
import '../../app/navigation_test.dart' show open, usePhone;
import '../../app/support.dart';
import '../../text_fits.dart';

final servers = <String, FakeLibrary>{};

final films = FakeModule(
  'movies',
  offers: {CapabilityKind.library},
  library: (context) => servers[context.instance.name]!,
);

Movie movie(
  String title, {
  int id = 0,
  String instance = 'x',
  ItemState state = ItemState.downloaded,
  bool monitored = true,
  int? year,
  DateTime? added,
  int size = 0,
  int? profile,
  Set<int> tags = const {},
}) => Movie(
  ref: ItemRef(
    instanceId: instance,
    kind: MediaKind.movie,
    remoteId: id == 0 ? title.hashCode : id,
  ),
  title: title,
  sortTitle: title.toLowerCase(),
  monitored: monitored,
  state: state,
  year: year,
  addedAt: added,
  sizeOnDisk: size,
  qualityProfileId: profile,
  tagIds: tags,
);

Future<String> addServer(
  TestApp app,
  String name,
  FakeLibrary library, {
  String? profileId,
}) async {
  servers[name] = library;
  final id = await app.add(films, name, profileId: profileId);
  List<LibraryItem> owned(List<LibraryItem> items) => [
    for (final item in items.cast<Movie>())
      movie(
        item.title,
        id: item.ref.remoteId,
        instance: id,
        state: item.state,
        monitored: item.monitored,
        year: item.year,
        added: item.addedAt,
        size: item.sizeOnDisk,
        profile: item.qualityProfileId,
        tags: item.tagIds,
      ),
  ];
  library.items = owned(library.items);
  if (library.cached case final cached?) {
    library.cached = Cached(owned(cached.value), fetchedAt: cached.fetchedAt);
  }
  return id;
}

Future<TestApp> start(WidgetTester tester, [Size? size]) async {
  usePhone(tester, size ?? const Size(400, 800));
  servers.clear();
  return TestApp.start(tester, modules: [films]);
}

Future<void> openLibrary(WidgetTester tester, TestApp app) async {
  await app.pump(tester);
  await open(tester, 'Library');
}

Future<void> pumpSome(WidgetTester tester) async {
  await settle(tester);
  await tester.pump(const Duration(milliseconds: 500));
}

List<String> shown(WidgetTester tester, List<String> candidates) {
  final found =
      [
        for (final title in candidates)
          if (find.text(title).evaluate().isNotEmpty)
            (title, tester.getTopLeft(find.text(title))),
      ]..sort((a, b) {
        final rows = a.$2.dy.compareTo(b.$2.dy);
        return rows != 0 ? rows : a.$2.dx.compareTo(b.$2.dx);
      });
  return [for (final (title, _) in found) title];
}

Future<void> openFilters(WidgetTester tester) async {
  await tester.tap(find.byIcon(Icons.filter_list));
  await tester.pumpAndSettle();
}

Future<void> closeSheet(WidgetTester tester) async {
  final done = find.textContaining(RegExp(r'^Show \d'));
  await tester.ensureVisible(done);
  await tester.pumpAndSettle();
  await tester.tap(done);
  await tester.pumpAndSettle();
}

Future<void> chooseLayout(WidgetTester tester, String label) async {
  await tester.tap(find.byTooltip('Layout'));
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(CheckedPopupMenuItem<Object>, label));
  await tester.pumpAndSettle();
}

Future<void> chooseSort(WidgetTester tester, String label) async {
  await tester.tap(find.byTooltip('Sort'));
  await tester.pumpAndSettle();
  await tester.tap(
    find.widgetWithText(CheckedPopupMenuItem<LibrarySort>, label),
  );
  await tester.pumpAndSettle();
}

Future<void> backGesture(
  WidgetTester tester,
  String method, [
  double? progress,
]) async {
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    'flutter/backgesture',
    const StandardMethodCodec().encodeMethodCall(
      MethodCall(
        method,
        progress == null
            ? null
            : {
                'touchOffset': [5 + 300 * progress, 300.0],
                'progress': progress,
                'swipeEdge': 0,
              },
      ),
    ),
    (_) {},
  );
  await tester.pump();
}

void main() {
  testWidgets('switching third-party artwork off hides it behind Settings', (
    tester,
  ) async {
    final app = await start(tester);
    final library = FakeLibrary();
    final id = await addServer(app, 'Films', library);
    library.items = [
      Movie(
        ref: ItemRef(instanceId: id, kind: MediaKind.movie, remoteId: 1),
        title: 'Alpha',
        sortTitle: 'alpha',
        monitored: true,
        state: ItemState.downloaded,
        images: [
          MediaImage(
            type: MediaImageType.poster,
            remoteUrl: Uri.parse('https://images.invalid/alpha.jpg'),
          ),
        ],
      ),
    ];
    await openLibrary(tester, app);
    await pumpSome(tester);
    expect(find.byType(Image), findsOneWidget);

    await open(tester, 'More');
    await tester.tap(find.text('Settings'));
    await pumpSome(tester);
    await tester.scrollUntilVisible(
      find.text('Artwork from public sites'),
      100,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.text('Artwork from public sites'));
    await pumpSome(tester);
    await open(tester, 'Library');

    expect(find.text('Alpha'), findsOneWidget);
    expect(find.byType(Image), findsNothing);

    await app.services.preferences.setLoadThirdPartyArtwork(true);
    await pumpSome(tester);
    expect(find.byType(Image), findsOneWidget);
    await tester.pump(const Duration(seconds: 11));
    await app.stop(tester);
  });

  testWidgets('shows posters with their title and state', (tester) async {
    final app = await start(tester);
    await addServer(
      app,
      'Films',
      FakeLibrary(
        items: [
          movie('Alpha', year: 2001),
          movie('Beta', state: ItemState.missing),
          movie('Gamma', state: ItemState.unreleased),
          movie('Delta', state: ItemState.unmonitored),
          movie('Epsilon', state: ItemState.downloading),
        ],
      ),
    );
    final semantics = tester.ensureSemantics();

    await openLibrary(tester, app);

    expect(find.byType(SliverGrid), findsOneWidget);
    for (final state in [
      'Downloaded',
      'Missing',
      'Unreleased',
      'Unmonitored',
      'Downloading',
    ]) {
      expect(find.text(state), findsOneWidget);
    }
    expect(find.bySemanticsLabel('Alpha, 2001, Downloaded'), findsOneWidget);
    expect(find.text('Films'), findsNothing);
    semantics.dispose();
    await app.stop(tester);
  });

  testWidgets('shows saved items with their age while the server is asked', (
    tester,
  ) async {
    final app = await start(tester);
    final library = FakeLibrary(
      items: [movie('Fresh')],
      cached: Cached([
        movie('Saved'),
      ], fetchedAt: DateTime.now().subtract(const Duration(hours: 2))),
    )..gate = Completer();
    await addServer(app, 'Films', library);

    await app.pump(tester);
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Library'),
      ),
    );
    await pumpSome(tester);

    expect(find.text('Saved'), findsOneWidget);
    expect(find.byType(StaleNotice), findsNothing);
    expect(find.byType(LinearProgressIndicator), findsNothing);
    expect(find.byType(ReadStamp), findsOneWidget);
    expect(find.textContaining('Read at'), findsOneWidget);

    library.gate!.complete();
    await tester.pumpAndSettle();

    expect(find.text('Fresh'), findsOneWidget);
    expect(find.text('Saved'), findsNothing);
    expect(find.byType(ReadStamp), findsNothing);
    await app.stop(tester);
  });

  testWidgets('one failing instance does not hide the others', (tester) async {
    final app = await start(tester);
    final broken = FakeLibrary(items: [movie('Hidden')])
      ..failure = const Unreachable();
    await addServer(app, 'Attic', broken);
    await addServer(app, 'Lounge', FakeLibrary(items: [movie('Visible')]));

    await openLibrary(tester, app);

    expect(find.text('Visible'), findsOneWidget);
    expect(find.textContaining('did not answer'), findsOneWidget);
    expect(find.byIcon(Icons.error_outline), findsNothing);
    final semantics = tester.ensureSemantics();
    await tester.pump();
    expect(
      tester
          .getSemantics(find.textContaining('did not answer'))
          .flagsCollection
          .isLiveRegion,
      isTrue,
    );
    semantics.dispose();
    expect(
      tester.widget<Icon>(find.byIcon(Icons.cloud_off)).color,
      CinemaColors.of(tester.element(find.text('Attic').first)).textMuted,
    );
    expect(find.text('Attic'), findsNWidgets(2));

    broken.failure = null;
    await tester.tap(find.widgetWithText(TextButton, 'Retry'));
    await tester.pumpAndSettle();

    expect(find.text('Hidden'), findsOneWidget);
    expect(find.textContaining('did not answer'), findsNothing);
    await app.stop(tester);
  });

  testWidgets('a slow instance does not hold back the others', (tester) async {
    final app = await start(tester);
    final slow = FakeLibrary(items: [movie('Late')])..gate = Completer();
    await addServer(app, 'Attic', slow);
    await addServer(app, 'Lounge', FakeLibrary(items: [movie('Early')]));

    await app.pump(tester);
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Library'),
      ),
    );
    await pumpSome(tester);

    expect(find.text('Early'), findsOneWidget);
    expect(find.text('Loading Attic'), findsOneWidget);

    slow.gate!.complete();
    await tester.pumpAndSettle();

    expect(find.text('Late'), findsOneWidget);
    expect(find.text('Loading Attic'), findsNothing);
    await app.stop(tester);
  });

  testWidgets('choosing a service that is still loading keeps the way back', (
    tester,
  ) async {
    final app = await start(tester);
    final slow = FakeLibrary(items: [movie('Late')])..gate = Completer();
    final id = await addServer(app, 'Attic', slow);
    await addServer(app, 'Lounge', FakeLibrary(items: [movie('Early')]));
    await app.pump(tester);
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Library'),
      ),
    );
    await pumpSome(tester);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Attic'));
    await pumpSome(tester);

    void expectScopedAndLoading() {
      expect(find.byType(TextField), findsOneWidget);
      expect(find.widgetWithText(ChoiceChip, 'All'), findsOneWidget);
      expect(find.text('Loading Attic'), findsOneWidget);
      expect(find.text('Early'), findsNothing);
    }

    expectScopedAndLoading();

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(ArrClientApp(services: app.services));
    await pumpSome(tester);
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Library'),
      ),
    );
    await pumpSome(tester);
    expect(
      (await app.services.preferences.view(
        await app.activeProfile,
        MediaKind.movie,
      )).instanceScope,
      id,
    );
    expectScopedAndLoading();

    await tester.tap(find.widgetWithText(ChoiceChip, 'All'));
    await pumpSome(tester);
    expect(find.text('Early'), findsOneWidget);

    slow.gate!.complete();
    await tester.pumpAndSettle();
    expect(find.text('Late'), findsOneWidget);
    await app.stop(tester);
  });

  testWidgets('asks again on coming back to old data, not to fresh', (
    tester,
  ) async {
    final app = await start(tester);
    final library = FakeLibrary(items: [movie('Alpha')]);
    await addServer(app, 'Films', library);
    await openLibrary(tester, app);
    final controller = ProviderScope.containerOf(
      tester.element(find.byType(LibraryViewBody)),
    ).read(libraryProvider(MediaKind.movie).notifier);

    Future<void> leaveAndReturn() async {
      await open(tester, 'More');
      await open(tester, 'Library');
    }

    Future<void> resume() async {
      tester.binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
    }

    await leaveAndReturn();
    await resume();
    expect(library.listed, 1);

    var later = Duration.zero;
    controller.now = () => DateTime.now().add(later);
    later = LibraryController.maxAge;
    await leaveAndReturn();
    expect(library.listed, 2);

    later = LibraryController.maxAge * 2 + const Duration(minutes: 1);
    await resume();
    expect(library.listed, 3);

    await open(tester, 'More');
    later = LibraryController.maxAge * 4;
    await resume();
    expect(library.listed, 3);
    await app.stop(tester);
  });

  testWidgets('a cancelled back swipe does not make old data count as fresh', (
    tester,
  ) async {
    final app = await start(tester);
    final library =
        FakeLibrary(items: [movie('First', id: 1), movie('Second', id: 2)])
          ..route = (ref) => ModuleRoute(
            instanceId: ref.instanceId,
            path: 'movies/items/${ref.remoteId}',
          );
    await addServer(app, 'Films', library);
    await openLibrary(tester, app);
    final controller = ProviderScope.containerOf(
      tester.element(find.byType(LibraryViewBody)),
    ).read(libraryProvider(MediaKind.movie).notifier);
    var later = Duration.zero;
    controller.now = () => DateTime.now().add(later);

    await tester.tap(find.text('Second'));
    await tester.pumpAndSettle();
    expect(find.textContaining('item 2'), findsOneWidget);
    later = LibraryController.maxAge;

    await backGesture(tester, 'startBackGesture', 0);
    await backGesture(tester, 'updateBackGestureProgress', 0.5);
    await tester.pumpAndSettle();
    await backGesture(tester, 'cancelBackGesture');
    await tester.pumpAndSettle();
    expect(find.textContaining('item 2'), findsOneWidget);
    expect(library.listed, 1);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Second'), findsOneWidget);
    expect(library.listed, 2);
    await app.stop(tester);
  });

  testWidgets('keeps the saved items of an unreachable server', (tester) async {
    final app = await start(tester);
    final library = FakeLibrary(
      cached: Cached([
        movie('Saved'),
      ], fetchedAt: DateTime.now().subtract(const Duration(days: 3))),
    )..failure = const Unreachable();
    await addServer(app, 'Films', library);

    await openLibrary(tester, app);

    expect(find.text('Saved'), findsOneWidget);
    final handle = tester.ensureSemantics();
    expect(find.byType(StaleNotice), findsNothing);
    expect(find.byType(ReadStamp), findsOneWidget);
    expect(find.textContaining('Read at'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('^Last read at ')), findsOneWidget);
    expect(find.textContaining('did not answer'), findsOneWidget);
    expect(find.widgetWithText(TextButton, 'Retry'), findsOneWidget);
    expect(
      tester
          .getSemantics(find.textContaining('did not answer'))
          .flagsCollection
          .isLiveRegion,
      isTrue,
    );
    final cloud = tester.widget<Icon>(find.byIcon(Icons.cloud_off));
    expect(
      cloud.color,
      isNot(Theme.of(tester.element(find.byType(ReadStamp))).colorScheme.error),
    );
    expect(find.byIcon(Icons.history), findsNothing);
    handle.dispose();
    await app.stop(tester);
  });

  testWidgets('an item found gone leaves the list without a refresh', (
    tester,
  ) async {
    final app = await start(tester);
    final library = FakeLibrary(
      items: [movie('Stays', id: 1), movie('Goes', id: 2)],
    );
    final id = await addServer(app, 'Films', library);
    await openLibrary(tester, app);

    await app.services.cache.scope(id).remove(MediaKind.movie, 2);
    await tester.pumpAndSettle();

    expect(find.text('Stays'), findsOneWidget);
    expect(find.text('Goes'), findsNothing);
    expect(library.listed, 1);
    await app.stop(tester);
  });

  testWidgets('an item changed on its screen shows so in the list at once', (
    tester,
  ) async {
    final app = await start(tester);
    final library =
        FakeLibrary(items: [movie('First', id: 1), movie('Second', id: 2)])
          ..route = (ref) => ModuleRoute(
            instanceId: ref.instanceId,
            path: 'movies/items/${ref.remoteId}',
          );
    final id = await addServer(app, 'Films', library);
    await openLibrary(tester, app);
    expect(find.text('Missing'), findsNothing);

    await tester.tap(find.text('Second'));
    await tester.pumpAndSettle();
    expect(find.textContaining('item 2'), findsOneWidget);
    library.items = [
      movie('First', id: 1, instance: id),
      movie('Second', id: 2, instance: id, state: ItemState.missing),
    ];
    await app.services.cache
        .scope(id)
        .put(
          CacheEntry(
            instanceId: id,
            kind: MediaKind.movie,
            remoteId: 2,
            sortTitle: 'second',
            state: ItemState.missing,
            monitored: true,
            rawJson: '{}',
            fetchedAt: DateTime.now(),
          ),
        );
    await pumpSome(tester);
    Navigator.of(tester.element(find.textContaining('item 2'))).pop();
    await tester.pumpAndSettle();

    expect(find.text('Second'), findsOneWidget);
    expect(find.text('Missing'), findsOneWidget);
    expect(find.text('First'), findsOneWidget);
    expect(library.listed, 1);
    await app.stop(tester);
  });

  testWidgets(
    'a burst of changes to a library of 1500 is published once per change, '
    'without asking the server',
    (tester) async {
      final app = await start(tester);
      final library = FakeLibrary(
        items: [for (var i = 1; i <= 1500; i++) movie('Film $i', id: i)],
      );
      final id = await addServer(app, 'Films', library);
      await openLibrary(tester, app);

      final container = ProviderScope.containerOf(
        tester.element(find.byType(MaterialApp).first),
      );
      var publishes = 0;
      final subscription = container.listen(
        libraryProvider(MediaKind.movie),
        (_, _) => publishes++,
      );
      addTearDown(subscription.close);
      for (var i = 1; i <= 100; i++) {
        await app.services.cache
            .scope(id)
            .put(
              CacheEntry(
                instanceId: id,
                kind: MediaKind.movie,
                remoteId: i,
                sortTitle: 'film $i',
                state: ItemState.missing,
                monitored: true,
                rawJson: '{"n":$i}',
                fetchedAt: DateTime.now(),
              ),
            );
      }
      await pumpSome(tester);

      expect(publishes, 100);
      expect(library.listed, 1);
      await app.stop(tester);
    },
  );

  testWidgets('a list asked for before an item was found gone does not bring '
      'it back', (tester) async {
    final app = await start(tester);
    final library = FakeLibrary(
      items: [movie('Stays', id: 1), movie('Goes', id: 2)],
    );
    final id = await addServer(app, 'Films', library);
    await openLibrary(tester, app);
    final gate = library.gate = Completer<void>();
    await tester.tap(find.byTooltip('Refresh'));
    await pumpSome(tester);

    await app.services.cache.scope(id).remove(MediaKind.movie, 2);
    await pumpSome(tester);
    gate.complete();
    await tester.pumpAndSettle();

    expect(find.text('Stays'), findsOneWidget);
    expect(find.text('Goes'), findsNothing);
    await app.stop(tester);
  });

  testWidgets('offline, filters by the quality profiles and tags saved', (
    tester,
  ) async {
    final app = await start(tester);
    final library =
        FakeLibrary(cached: Cached([movie('Saved')], fetchedAt: DateTime.now()))
          ..savedOptions = Cached(const [
            ServerOption(
              kind: ServerOptionKind.qualityProfile,
              id: 4,
              label: 'Saved profile',
            ),
            ServerOption(kind: ServerOptionKind.tag, id: 1, label: 'Saved tag'),
          ], fetchedAt: DateTime.now())
          ..failure = const Unreachable()
          ..optionsFailure = const Unreachable();
    final id = await addServer(app, 'Films', library);
    final profile = await app.activeProfile;
    final view = LibraryView(
      filters: LibraryFilters(qualityProfiles: {InstanceOptionId(id, 7)}),
    );
    await app.services.preferences.saveView(profile, MediaKind.movie, view);

    await openLibrary(tester, app);
    await openFilters(tester);

    expect(find.text('Saved profile'), findsOneWidget);
    expect(find.text('Saved tag'), findsOneWidget);
    expect(find.text('Unavailable profile 7'), findsOneWidget);
    expect(await app.services.preferences.view(profile, MediaKind.movie), view);
    await app.stop(tester);
  });

  testWidgets('without saved items a failure takes the screen and can be '
      'retried', (tester) async {
    final app = await start(tester);
    final library = FakeLibrary(items: [movie('Back')])
      ..failure = const AuthFailed();
    await addServer(app, 'Films', library);

    await openLibrary(tester, app);
    expect(find.textContaining('sign-in was rejected'), findsOneWidget);

    library.failure = null;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.text('Back'), findsOneWidget);
    await app.stop(tester);
  });

  testWidgets('a refresh replaces the list, without a deleted item', (
    tester,
  ) async {
    final app = await start(tester);
    final library = FakeLibrary(items: [movie('Stays'), movie('Goes')]);
    await addServer(app, 'Films', library);
    await openLibrary(tester, app);

    library.items = [library.items.first];
    await tester.tap(find.byTooltip('Refresh'));
    await tester.pumpAndSettle();

    expect(find.text('Stays'), findsOneWidget);
    expect(find.text('Goes'), findsNothing);
    expect(library.listed, 2);

    await tester.fling(find.text('Stays'), const Offset(0, 400), 1000);
    await tester.pumpAndSettle();

    expect(library.listed, 3);
    await app.stop(tester);
  });

  testWidgets('says that the library is empty', (tester) async {
    final app = await start(tester);
    await addServer(app, 'Films', FakeLibrary());

    await openLibrary(tester, app);

    expect(find.text('Your movie library is empty.'), findsOneWidget);
    await app.stop(tester);
  });

  testWidgets('says that the one instance in view is empty', (tester) async {
    final app = await start(tester);
    await addServer(app, 'Full', FakeLibrary(items: [movie('Alpha')]));
    await addServer(app, 'Bare', FakeLibrary());
    await openLibrary(tester, app);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Bare'));
    await tester.pumpAndSettle();

    expect(find.text('Your movie library is empty.'), findsOneWidget);
    expect(find.text('Alpha'), findsNothing);
    await app.stop(tester);
  });

  testWidgets('the same title in two instances shows which is which', (
    tester,
  ) async {
    final app = await start(tester);
    await addServer(app, 'HD', FakeLibrary(items: [movie('Heat')]));
    final uhd = await addServer(app, '4K', FakeLibrary(items: [movie('Heat')]));

    await openLibrary(tester, app);

    expect(find.text('Heat'), findsNWidgets(2));
    expect(find.text('HD'), findsNWidgets(2));
    expect(find.text('4K'), findsNWidgets(2));

    await tester.tap(find.widgetWithText(ChoiceChip, '4K'));
    await tester.pumpAndSettle();

    expect(find.text('Heat'), findsOneWidget);
    expect(find.text('HD'), findsOneWidget);
    final view = await app.services.preferences.view(
      await app.activeProfile,
      MediaKind.movie,
    );
    expect(view.instanceScope, uhd);
    await app.stop(tester);
  });

  testWidgets('the filter box narrows the list and is remembered', (
    tester,
  ) async {
    final app = await start(tester);
    await addServer(
      app,
      'Films',
      FakeLibrary(items: [movie('Alien'), movie('Heat')]),
    );
    await openLibrary(tester, app);

    await tester.enterText(find.byType(TextField), 'hea');
    await tester.pumpAndSettle();

    expect(find.text('Heat'), findsOneWidget);
    expect(find.text('Alien'), findsNothing);

    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pumpAndSettle();
    expect(find.text('Nothing matches these filters.'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await openLibrary(tester, app);
    expect(find.widgetWithText(TextField, 'zzz'), findsOneWidget);

    await tester.tap(find.text('Clear filters'));
    await tester.pumpAndSettle();

    expect(find.text('Alien'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'zzz'), findsNothing);
    await app.stop(tester);
  });

  testWidgets('filters by state, monitoring, quality profile and tag', (
    tester,
  ) async {
    final app = await start(tester);
    await addServer(
      app,
      'Films',
      FakeLibrary(
        items: [
          movie('Alpha', profile: 1, tags: {1}),
          movie('Beta', state: ItemState.missing, monitored: false),
          movie('Gamma', state: ItemState.missing, profile: 2),
        ],
        serverOptions: const [
          ServerOption(
            kind: ServerOptionKind.qualityProfile,
            id: 1,
            label: 'HD',
          ),
          ServerOption(
            kind: ServerOptionKind.qualityProfile,
            id: 2,
            label: 'Ultra',
          ),
          ServerOption(kind: ServerOptionKind.tag, id: 1, label: 'kids'),
        ],
      ),
    );
    await openLibrary(tester, app);
    const all = ['Alpha', 'Beta', 'Gamma'];

    Future<List<String>> filtered(List<String> chips) async {
      await openFilters(tester);
      for (final chip in chips) {
        await tester.tap(
          find.descendant(
            of: find.byType(BottomSheet),
            matching: find.text(chip),
          ),
        );
        await tester.pumpAndSettle();
      }
      await closeSheet(tester);
      final result = shown(tester, all);
      await openFilters(tester);
      await tester.tap(find.text('Clear filters'));
      await tester.pumpAndSettle();
      await closeSheet(tester);
      return result;
    }

    expect(await filtered(['Missing']), ['Beta', 'Gamma']);
    expect(await filtered(['Not monitored']), ['Beta']);
    expect(await filtered(['Ultra']), ['Gamma']);
    expect(await filtered(['kids']), ['Alpha']);
    expect(await filtered(['Missing', 'Monitored']), ['Gamma']);
    expect(shown(tester, all), all);
    await app.stop(tester);
  });

  testWidgets('counts the filters that are on', (tester) async {
    final app = await start(tester);
    await addServer(app, 'Films', FakeLibrary(items: [movie('Alpha')]));
    await openLibrary(tester, app);

    await openFilters(tester);
    await tester.tap(find.widgetWithText(FilterChip, 'Downloaded'));
    await tester.pump();
    await tester.tap(find.text('Monitored'));
    await tester.pumpAndSettle();
    await closeSheet(tester);

    expect(find.byTooltip('Filters, 2 on'), findsOneWidget);
    final semantics = tester.ensureSemantics();
    final button = tester.getSemantics(find.byTooltip('Filters, 2 on'));
    expect(button.tooltip, 'Filters, 2 on');
    expect(button.label, isEmpty);
    semantics.dispose();
    await app.stop(tester);
  });

  testWidgets('drops a saved filter id the server no longer has', (
    tester,
  ) async {
    final app = await start(tester);
    final id = await addServer(
      app,
      'Films',
      FakeLibrary(
        items: [movie('Alpha', profile: 1)],
        serverOptions: const [
          ServerOption(
            kind: ServerOptionKind.qualityProfile,
            id: 1,
            label: 'HD',
          ),
        ],
      ),
    );
    final profile = await app.activeProfile;
    await app.services.preferences.saveView(
      profile,
      MediaKind.movie,
      LibraryView(
        filters: LibraryFilters(
          qualityProfiles: {InstanceOptionId(id, 99)},
          tags: {InstanceOptionId(id, 99)},
        ),
      ),
    );

    await openLibrary(tester, app);

    expect(find.text('Alpha'), findsOneWidget);
    final view = await app.services.preferences.view(profile, MediaKind.movie);
    expect(view.filters, const LibraryFilters());
    await app.stop(tester);
  });

  testWidgets('keeps the saved ids of a server whose options cannot be read', (
    tester,
  ) async {
    final app = await start(tester);
    final library = FakeLibrary(items: [movie('Alpha', profile: 7)])
      ..optionsFailure = const Unreachable();
    final id = await addServer(app, 'Films', library);
    final profile = await app.activeProfile;
    final saved = LibraryView(
      filters: LibraryFilters(qualityProfiles: {InstanceOptionId(id, 7)}),
    );
    await app.services.preferences.saveView(profile, MediaKind.movie, saved);

    await openLibrary(tester, app);
    await openFilters(tester);

    expect(find.text('Unavailable profile 7'), findsOneWidget);
    expect(find.textContaining('could not be loaded'), findsOneWidget);
    expect(
      await app.services.preferences.view(profile, MediaKind.movie),
      saved,
    );
    await app.stop(tester);
  });

  testWidgets('sorts, and each profile keeps its own view', (tester) async {
    final app = await start(tester);
    const titles = ['Alpha', 'Beta', 'Gamma'];
    await addServer(
      app,
      'Films',
      FakeLibrary(
        items: [
          movie('Alpha', year: 2000, size: 1 << 30, added: DateTime.utc(2024)),
          movie('Beta', year: 2020, size: 3 << 30, added: DateTime.utc(2025)),
          movie('Gamma', year: 2010, size: 2 << 30, added: DateTime.utc(2026)),
        ],
      ),
    );
    final away = await app.addProfile('Away');
    await addServer(
      app,
      'Cabin',
      FakeLibrary(items: [movie('Alpha'), movie('Beta')]),
      profileId: away,
    );
    await openLibrary(tester, app);
    expect(shown(tester, titles), titles);

    await chooseSort(tester, 'Year');
    expect(shown(tester, titles), ['Beta', 'Gamma', 'Alpha']);
    await chooseSort(tester, 'Ascending');
    expect(shown(tester, titles), ['Alpha', 'Gamma', 'Beta']);
    await chooseSort(tester, 'Date added');
    expect(shown(tester, titles), ['Gamma', 'Beta', 'Alpha']);
    await chooseSort(tester, 'Size on disk');
    await chooseLayout(tester, 'List');
    expect(shown(tester, titles), ['Beta', 'Gamma', 'Alpha']);
    expect(find.textContaining('3.0 GiB'), findsOneWidget);

    final home = await app.activeProfile;
    await app.services.registry.switchTo(away);
    await tester.pumpAndSettle();
    expect(find.byType(SliverGrid), findsOneWidget);
    expect(shown(tester, titles), ['Alpha', 'Beta']);

    await app.services.registry.switchTo(home);
    await tester.pumpAndSettle();
    expect(find.byType(SliverGrid), findsNothing);
    expect(shown(tester, titles), ['Beta', 'Gamma', 'Alpha']);
    final view = await app.services.preferences.view(home, MediaKind.movie);
    expect(view.layout, LibraryLayout.list);
    expect(view.sort, const LibrarySort(field: 'size', ascending: false));
    await app.stop(tester);
  });

  testWidgets('an item without a module screen yet opens a placeholder', (
    tester,
  ) async {
    final app = await start(tester);
    await addServer(app, 'Films', FakeLibrary(items: [movie('Alpha')]));
    await openLibrary(tester, app);

    await tester.tap(find.text('Alpha'));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(AppBar, 'Alpha'), findsOneWidget);
    expect(find.textContaining('not built yet'), findsOneWidget);
    await app.stop(tester);
  });

  testWidgets('an item opens the screen its module routes to', (tester) async {
    final app = await start(tester);
    await addServer(
      app,
      'Films',
      FakeLibrary(items: [movie('Alpha', id: 7)])
        ..route = (ref) => ModuleRoute(
          instanceId: ref.instanceId,
          path: 'movies/items/${ref.remoteId}',
          query: {'from': 'library'},
        ),
    );
    await openLibrary(tester, app);

    await tester.tap(find.text('Alpha'));
    await tester.pumpAndSettle();

    expect(find.text('Films item 7 library'), findsOneWidget);
    await app.stop(tester);
  });

  testWidgets('builds only what is on screen of 10,000 movies', (tester) async {
    final app = await start(tester);
    final items = [
      for (var id = 1; id <= 10000; id++)
        movie('Film ${'$id'.padLeft(5, '0')}', id: id, year: 1950 + id % 76),
    ];
    await addServer(app, 'Films', FakeLibrary(items: items));
    await openLibrary(tester, app);

    int tiles() => find.byType(LibraryGridTile).evaluate().length;
    expect(tiles(), inInclusiveRange(6, 40));

    await tester.fling(
      find.byType(CustomScrollView),
      const Offset(0, -3000),
      8000,
    );
    await tester.pumpAndSettle();
    expect(tiles(), inInclusiveRange(6, 40));

    await tester.enterText(find.byType(TextField), '09999');
    await tester.pumpAndSettle();
    expect(tiles(), 1);
    await app.stop(tester);
  });

  for (final size in [const Size(320, 640), const Size(800, 360)]) {
    testWidgets('nothing overflows at 200% text on $size', (tester) async {
      final app = await start(tester, size);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final long = 'A very long title that goes on and on ' * 3;
      await addServer(
        app,
        'An instance with a rather long name',
        FakeLibrary(
          items: [movie(long, year: 2000, state: ItemState.unmonitored)],
          serverOptions: [
            ServerOption(
              kind: ServerOptionKind.qualityProfile,
              id: 1,
              label: long,
            ),
          ],
        ),
      );
      final broken = FakeLibrary(
        cached: Cached([movie(long)], fetchedAt: DateTime.utc(2026)),
      )..failure = const Unreachable();
      await addServer(app, 'Second', broken);

      await app.pump(tester);
      await tester.tap(
        find.descendant(
          of: find.byType(size.width < 600 ? NavigationBar : NavigationRail),
          matching: find.text('Library'),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await chooseLayout(tester, 'List');
      expect(tester.takeException(), isNull);

      await openFilters(tester);
      expect(tester.takeException(), isNull);
      await app.stop(tester);
    });
  }

  test('Needs attention is offered where a list can carry it', () {
    const carrying = {
      MediaKind.series,
      MediaKind.episode,
      MediaKind.author,
      MediaKind.book,
    };
    for (final kind in MediaKind.values) {
      expect(
        filterOffers(kind, ItemState.needsAttention),
        carrying.contains(kind),
        reason: '$kind',
      );
    }
    expect(filterOffers(MediaKind.movie, ItemState.partial), isFalse);
    expect(filterOffers(MediaKind.series, ItemState.partial), isTrue);
    expect(filterOffers(MediaKind.movie, ItemState.missing), isTrue);
  });

  testWidgets('a movie library has no Needs attention filter', (tester) async {
    final app = await start(tester);
    await addServer(app, 'Films', FakeLibrary(items: [movie('Alpha')]));
    await openLibrary(tester, app);
    await openFilters(tester);

    expect(find.text('Missing'), findsOneWidget);
    expect(find.text('Needs attention'), findsNothing);
    await app.stop(tester);
  });

  testWidgets('meets the tap target and label guidelines', (tester) async {
    final app = await start(tester);
    final semantics = tester.ensureSemantics();
    await addServer(app, 'Films', FakeLibrary(items: [movie('Alpha')]));
    await addServer(app, 'More films', FakeLibrary(items: [movie('Beta')]));
    await openLibrary(tester, app);
    await tester.enterText(find.byType(TextField), 'a');
    await tester.pumpAndSettle();

    for (final layout in ['List', 'Grid']) {
      await expectAccessibleThroughout(tester);
      await chooseLayout(tester, layout);
    }
    await openFilters(tester);
    await expectAccessibleThroughout(tester);
    semantics.dispose();
    await app.stop(tester);
  });

  for (final trueBlack in [false, true]) {
    testWidgets('every service chip label is whole at 200% text on 320 dp'
        '${trueBlack ? ', in true black' : ''}', (tester) async {
      const attic = 'The server that lives up in the attic';
      final app = await start(tester, const Size(320, 640));
      final semantics = tester.ensureSemantics();
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      if (trueBlack) {
        await app.services.preferences.setThemeMode(AppThemeMode.dark);
        await app.services.preferences.setTrueBlack(true);
      }
      await addServer(app, attic, FakeLibrary(items: [movie('One', id: 1)]));
      await addServer(app, 'Cellar', FakeLibrary(items: [movie('Two', id: 2)]));
      await openLibrary(tester, app);

      expectChipLabelsFit(['All', attic, 'Cellar']);
      await expectAccessibleThroughout(tester, bothThemes: !trueBlack);
      semantics.dispose();
      await app.stop(tester);
    });
  }

  testWidgets('holds long and non-Latin titles at 200% text on 320 dp', (
    tester,
  ) async {
    final app = await start(tester, const Size(320, 640));
    final semantics = tester.ensureSemantics();
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await addServer(
      app,
      'Films',
      FakeLibrary(
        items: [
          for (final (i, title) in [
            'The Extraordinarily Long and Winding Chronicles of a Series '
                'Whose Title Never Ends',
            'SupercalifragilisticexpialidociousSupercalifragilistic',
            '進撃の巨人 ファイナルシーズン 完結編 前編 長いタイトルの例',
            'مسلسل طويل جدا عنوانه يستمر ولا ينتهي أبدا في الحلقة الأخيرة',
            'Очень длинное название сериала, которое никак не заканчивается',
          ].indexed)
            movie(
              title,
              id: i + 1,
              year: 2000 + i,
              state: ItemState.values[i % ItemState.values.length],
            ),
        ],
      ),
    );
    await openLibrary(tester, app);

    for (final layout in ['List', 'Grid']) {
      await chooseLayout(tester, layout);
      await expectAccessibleThroughout(tester);
    }
    semantics.dispose();
    await app.stop(tester);
  });
}
