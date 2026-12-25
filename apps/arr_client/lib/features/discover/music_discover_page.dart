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

class MusicDiscoverPage extends ConsumerWidget {
  const MusicDiscoverPage({required this.instanceId, super.key});

  final String instanceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final library = ref.watch(musicLibraryProvider(instanceId));

    Future<void> refresh() async {
      ref
        ..invalidate(musicLibraryProvider(instanceId))
        ..invalidate(unmonitoredAlbumsProvider(instanceId));
      await refreshHome(ref);
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(strings.musicDiscoverTitle),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: strings.homeRefresh,
            onPressed: () => unawaited(refresh()),
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final margin = screenMargin(constraints.maxWidth);
          return ListTileTheme.merge(
            contentPadding: EdgeInsets.symmetric(horizontal: margin),
            child: RefreshIndicator(
              onRefresh: refresh,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverSafeArea(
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
                          child: MusicGenres(
                            instanceId: instanceId,
                            library: library,
                            onRetry: () => ref.invalidate(
                              musicLibraryProvider(instanceId),
                            ),
                          ),
                        ),
                        SliverToBoxAdapter(
                          child: MusicMoreRail(instanceId: instanceId),
                        ),
                        SliverToBoxAdapter(child: MusicEmpty(library: library)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
