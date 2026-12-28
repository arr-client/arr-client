library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/navigation/locations.dart';
import '../../src/l10n/generated/app_localizations.dart';
import '../home/dashboard/music_rails.dart';
import '../home/refresh_home.dart';
import 'music_discover_data.dart';
import 'music_discover_parts.dart';
import 'music_more_rail.dart';

class MusicDiscoverPage extends StatelessWidget {
  const MusicDiscoverPage({required this.instanceId, super.key});

  final String instanceId;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(strings.musicDiscoverTitle),
        actions: [MusicDiscoverRefresh(instanceId: instanceId)],
      ),
      body: MusicDiscoverBody(instanceId: instanceId),
    );
  }
}

Future<void> refreshMusicDiscover(WidgetRef ref, String instanceId) async {
  ref
    ..invalidate(musicLibraryProvider(instanceId))
    ..invalidate(unmonitoredAlbumsProvider(instanceId));
  await refreshHome(ref);
}

class MusicDiscoverRefresh extends ConsumerWidget {
  const MusicDiscoverRefresh({required this.instanceId, super.key});

  final String instanceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) => IconButton(
    icon: const Icon(Icons.refresh),
    tooltip: AppLocalizations.of(context).homeRefresh,
    onPressed: () => unawaited(refreshMusicDiscover(ref, instanceId)),
  );
}

class MusicDiscoverBody extends ConsumerWidget {
  const MusicDiscoverBody({required this.instanceId, super.key});

  final String instanceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final library = ref.watch(musicLibraryProvider(instanceId));
    return LayoutBuilder(
      builder: (context, constraints) {
        final margin = screenMargin(constraints.maxWidth);
        return ListTileTheme.merge(
          contentPadding: EdgeInsets.symmetric(horizontal: margin),
          child: RefreshIndicator(
            onRefresh: () => refreshMusicDiscover(ref, instanceId),
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverSafeArea(
                  top: false,
                  sliver: SliverMainAxisGroup(
                    slivers: [
                      SliverToBoxAdapter(
                        child: MusicSearchEntry(
                          onOpen: () =>
                              unawaited(context.push<void>(searchLocation)),
                        ),
                      ),
                      MusicComingRail(instanceId: instanceId),
                      MusicNewRail(instanceId: instanceId),
                      SliverToBoxAdapter(
                        child: MusicMoreRail(
                          instanceId: instanceId,
                          lately: true,
                        ),
                      ),
                      SliverToBoxAdapter(
                        child: MusicGenres(
                          instanceId: instanceId,
                          library: library,
                          onRetry: () =>
                              ref.invalidate(musicLibraryProvider(instanceId)),
                        ),
                      ),
                      SliverToBoxAdapter(
                        child: MusicMoreRail(instanceId: instanceId),
                      ),
                      SliverToBoxAdapter(
                        child: MusicEmpty(
                          library: library,
                          onSearch: () =>
                              unawaited(context.push<void>(searchLocation)),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
