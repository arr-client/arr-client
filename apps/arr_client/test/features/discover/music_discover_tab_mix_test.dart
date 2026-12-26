library;

import 'package:arr_client/app/navigation/destinations.dart';
import 'package:arr_client/features/discover/discover_browse.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../app/support.dart';
import 'music_support.dart';
import 'tab_support.dart';

class _MusicModule extends FakeModule {
  _MusicModule()
    : super(
        'lidarr',
        offers: const {CapabilityKind.library, CapabilityKind.lookup},
        category: ModuleCategory.music,
        itemKind: MediaKind.artist,
      );

  final libraries = <String, MusicDiscoverLibrary>{};

  @override
  T? capability<T extends Capability>(InstanceContext context) {
    final library = libraries.putIfAbsent(
      context.instance.name,
      MusicDiscoverLibrary.new,
    );
    final Capability? found = switch (T) {
      const (LibraryProvider) => library,
      _ => null,
    };
    return found as T?;
  }
}

void _seedSeerr(TabSeerr seerr) {
  seerr.pages[DiscoveryCategory.trending] = tabPage([
    entry(1, 'Dune Night', poster: 'dune'),
  ]);
}

Future<TabHarness> _open(
  WidgetTester tester,
  _MusicModule music, {
  List<String> lidarrs = const ['Alpha'],
  Set<ServicePermission> permissions = TabHarness.browsing,
  void Function(_MusicModule music)? seed,
}) async {
  seed?.call(music);
  final home = await TabHarness.start(
    tester,
    permissions: permissions,
    seed: _seedSeerr,
    extra: [music],
  );
  for (final name in lidarrs) {
    await home.app.add(music, name);
  }
  await home.pump(tester);
  return home;
}

Navigation _navigation(TabHarness home) =>
    Navigation.of(home.app.services.registry.scope);

void main() {
  testWidgets('with Seerr and Lidarr the tab is the Seerr rails and not the '
      'music rails', (tester) async {
    final music = _MusicModule();
    final home = await _open(tester, music);

    expect(find.byType(DiscoverBrowse), findsOneWidget);
    expect(find.text('Trending'), findsWidgets);
    expect(find.text('Dune Night'), findsWidgets);
    expect(find.text('Search for a movie or series'), findsOneWidget);
    expect(find.text('Search for an artist to add'), findsNothing);
    await home.stop(tester);
  });

  testWidgets('with two Lidarr services the tab shows the first in the '
      'order of the profile', (tester) async {
    final music = _MusicModule();
    final home = await TabHarness.start(
      tester,
      permissions: const {},
      extra: [music],
    );
    await home.app.services.profiles.deleteInstance(home.instanceId);
    final alpha = await home.app.add(music, 'Alpha');
    final beta = await home.app.add(music, 'Beta');
    music.libraries['Alpha'] = MusicDiscoverLibrary()
      ..items = [
        singer(alpha, 1, 'Air', genres: ['Alpha Genre']),
      ];
    music.libraries['Beta'] = MusicDiscoverLibrary()
      ..items = [
        singer(beta, 1, 'Boards', genres: ['Beta Genre']),
      ];
    await home.pump(tester);
    expect(find.text('Alpha Genre', skipOffstage: false), findsWidgets);
    expect(find.text('Beta Genre', skipOffstage: false), findsNothing);
    await home.stop(tester);
  });

  testWidgets('Seerr without request permissions offers Browse only', (
    tester,
  ) async {
    final music = _MusicModule();
    final home = await _open(tester, music, permissions: const {});

    expect(_navigation(home).discoverTabs, [DiscoverTab.browse]);
    await home.stop(tester);
  });

  testWidgets('Seerr with request and issue permissions, and Lidarr, offers '
      'Browse, Requests and Issues', (tester) async {
    final music = _MusicModule();
    final home = await _open(
      tester,
      music,
      permissions: const {
        ServicePermission.requestMovies,
        ServicePermission.viewIssues,
      },
    );

    expect(_navigation(home).discoverTabs, [
      DiscoverTab.browse,
      DiscoverTab.requests,
      DiscoverTab.issues,
    ]);
    await home.stop(tester);
  });

  testWidgets('Lidarr alone offers Browse and never Requests or Issues', (
    tester,
  ) async {
    final music = _MusicModule();
    final home = await TabHarness.start(
      tester,
      permissions: const {},
      extra: [music],
    );
    await home.app.services.profiles.deleteInstance(home.instanceId);
    await home.app.add(music, 'Alpha');
    await home.pump(tester);

    expect(_navigation(home).discoverTabs, [DiscoverTab.browse]);
    await home.stop(tester);
  });
}
