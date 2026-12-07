library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'lidarr_controllers.dart';
import 'lidarr_sources.dart';

typedef AlbumRowKey = (LidarrSources, ItemRef album, ItemRef artist);

final class AlbumRowState {
  const AlbumRowState({
    this.monitored,
    this.saving = false,
    this.searching = false,
  });

  final bool? monitored;

  final bool saving;

  final bool searching;
}

final albumRowProvider = NotifierProvider.autoDispose
    .family<AlbumRowController, AlbumRowState, AlbumRowKey>(
      AlbumRowController.new,
    );

class AlbumRowController extends Notifier<AlbumRowState> {
  AlbumRowController(this.key);

  final AlbumRowKey key;

  LidarrSources get _sources => key.$1;

  @override
  AlbumRowState build() => const AlbumRowState();

  bool beginSearch() {
    if (state.searching) return false;
    state = AlbumRowState(
      monitored: state.monitored,
      saving: state.saving,
      searching: true,
    );
    return true;
  }

  void endSearch() {
    if (!ref.mounted) return;
    state = AlbumRowState(monitored: state.monitored, saving: state.saving);
  }

  ServiceResult<Command> search() async {
    final alive = ref.keepAlive();
    try {
      final result = await _sources.commands.search([MediaTarget(key.$2)]);
      if (result case Err(error: NotFound() || OutcomeUnknown())) {
        await _reload();
      }
      return result;
    } finally {
      endSearch();
      alive.close();
    }
  }

  ServiceResult<void> setMonitored(bool monitored) async {
    final alive = ref.keepAlive();
    try {
      state = AlbumRowState(
        monitored: monitored,
        saving: true,
        searching: state.searching,
      );
      final result = await _sources.library.setMonitored(
        MediaTarget(key.$2),
        monitored,
      );
      if (result case Ok() || Err(error: NotFound() || OutcomeUnknown())) {
        await _reload();
      }
      if (ref.mounted) {
        state = AlbumRowState(searching: state.searching);
      }
      return result;
    } finally {
      alive.close();
    }
  }

  Future<void> _reload() async {
    if (!ref.mounted) return;
    await Future.wait([
      ref.read(albumsProvider((_sources, key.$3)).notifier).reload(),
      ref.read(artistProvider((_sources, key.$3)).notifier).reload(),
    ]);
  }
}
