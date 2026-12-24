library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/generated/lidarr_localizations.dart';
import 'lidarr_sources.dart';

final albumsLayoutProvider =
    NotifierProvider.family<
      AlbumsLayoutController,
      CoversLayout,
      LidarrSources
    >(AlbumsLayoutController.new);

class AlbumsLayoutController extends Notifier<CoversLayout> {
  AlbumsLayoutController(this.sources);

  final LidarrSources sources;

  var _chosen = false;

  @override
  CoversLayout build() {
    unawaited(_load());
    return CoversLayout.covers;
  }

  Future<void> _load() async {
    final scope = sources.albumsLayout;
    if (scope == null) return;
    final CoversLayout saved;
    try {
      saved = await scope.read();
    } on Object {
      return;
    }
    if (ref.mounted && !_chosen) state = saved;
  }

  Future<void> choose(CoversLayout layout) async {
    _chosen = true;
    state = layout;
    try {
      await sources.albumsLayout?.save(layout);
    } on Object {
      return;
    }
  }
}

class AlbumsLayoutToggle extends ConsumerWidget {
  const AlbumsLayoutToggle({required this.sources, super.key});

  final LidarrSources sources;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = LidarrLocalizations.of(context);
    final layout = ref.watch(albumsLayoutProvider(sources));
    final covers = layout == CoversLayout.covers;
    final next = covers ? CoversLayout.list : CoversLayout.covers;
    final tooltip = covers
        ? strings.albumsShowListTooltip
        : strings.albumsShowCoversTooltip;
    void choose() => unawaited(
      ref.read(albumsLayoutProvider(sources).notifier).choose(next),
    );
    return Tooltip(
      message: tooltip,
      child: Semantics(
        label: tooltip,
        button: true,
        excludeSemantics: true,
        onTap: choose,
        child: TextButton.icon(
          key: const ValueKey('albums-layout-toggle'),
          style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
          onPressed: choose,
          icon: Icon(covers ? Icons.view_list_outlined : Icons.grid_view),
          label: Text(
            covers ? strings.albumsShowList : strings.albumsShowCovers,
          ),
        ),
      ),
    );
  }
}
