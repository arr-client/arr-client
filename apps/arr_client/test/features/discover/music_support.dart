library;

import 'dart:async';

import 'package:core/core.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/fake_library.dart';
import '../home/services_strip_test.dart' show noon, tapTile;
import '../home/support.dart';

const _offers = {
  CapabilityKind.calendar,
  CapabilityKind.health,
  CapabilityKind.queue,
  CapabilityKind.wanted,
  CapabilityKind.library,
  CapabilityKind.lookup,
  CapabilityKind.history,
};

class MusicOpened {
  MusicOpened(this.home, this.library, this.id);

  final HomeHarness home;

  final MusicDiscoverLibrary library;

  final String id;
}

Future<MusicOpened> openMusicDiscover(
  WidgetTester tester, {
  Size size = const Size(400, 4000),
  double textScale = 1,
  bool trueBlack = false,
  bool artwork = true,
  ArtworkSpy? spy,
  void Function(MusicOpened opened)? seed,
  bool shortcut = true,
  bool rtl = false,
}) async {
  final home = await HomeHarness.start(
    tester,
    now: noon,
    names: const ['Music'],
    size: size,
    category: ModuleCategory.music,
    itemKind: MediaKind.album,
    offers: _offers,
  );
  final library = MusicDiscoverLibrary();
  home.server('Music').library = library;
  final opened = MusicOpened(home, library, home.ids['Music']!);
  seed?.call(opened);
  if (!artwork) {
    await home.app.services.preferences.setLoadThirdPartyArtwork(false);
  }
  await home.pump(
    tester,
    textScale: textScale,
    trueBlack: trueBlack,
    rtl: rtl,
    overrides: [?spy?.override],
  );
  await tapTile(tester, 'Music');
  await tester.pumpAndSettle();
  if (shortcut) {
    final link = find.text('Discover music');
    await tester.scrollUntilVisible(
      link,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(link.first);
    await tester.pump();
    await tester.tap(link.first);
    await tester.pumpAndSettle();
  }
  await tester.pump(const Duration(milliseconds: 100));
  return opened;
}

Future<void> finishMusic(WidgetTester tester, MusicOpened opened) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 300)),
  );
  await tester.pump();
  await tester.pump(const Duration(seconds: 11));
  await opened.home.app.stop(tester);
}

class MusicDiscoverLibrary extends FakeLibrary implements UnmonitoredAlbums {
  MusicDiscoverLibrary() : super(itemKind: MediaKind.artist);

  List<Album> albums = [];

  ServiceFailure? albumsFailure;

  Completer<void>? albumsGate;

  ServiceFailure? monitorFailure;

  Completer<void>? monitorGate;

  var albumReads = 0;

  final monitoredIds = <int>[];

  @override
  ServiceResult<List<Album>> unmonitoredAlbums() async {
    albumReads++;
    await albumsGate?.future;
    final failure = albumsFailure;
    return failure == null ? Ok(List.of(albums)) : Err(failure);
  }

  @override
  ServiceResult<void> setMonitored(MediaTarget target, bool monitored) async {
    await monitorGate?.future;
    final failure = monitorFailure;
    if (failure != null) return Err(failure);
    monitoredIds.add(target.item.remoteId);
    albums.removeWhere((album) => album.ref == target.item);
    return const Ok(null);
  }
}

Artist singer(
  String instanceId,
  int id,
  String name, {
  List<String> genres = const [],
  bool monitored = true,
  List<MediaImage> images = const [],
  ItemState state = ItemState.downloaded,
}) => Artist(
  ref: ItemRef(instanceId: instanceId, kind: MediaKind.artist, remoteId: id),
  title: name,
  sortTitle: name,
  monitored: monitored,
  state: state,
  genres: genres,
  images: images,
);

Album record(
  String instanceId,
  int id,
  String title, {
  required int artistId,
  required String artist,
  DateTime? released,
  bool monitored = false,
  List<MediaImage> images = const [],
}) => Album(
  ref: ItemRef(instanceId: instanceId, kind: MediaKind.album, remoteId: id),
  title: title,
  sortTitle: title,
  monitored: monitored,
  state: ItemState.unmonitored,
  releaseDate: released,
  images: images,
  parent: ItemRef(
    instanceId: instanceId,
    kind: MediaKind.artist,
    remoteId: artistId,
  ),
  parentTitle: artist,
);
