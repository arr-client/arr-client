library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'readarr_controllers.dart';
import 'readarr_sources.dart';

typedef BookRowKey = (ReadarrSources, ItemRef book, ItemRef author);

final class BookRowState {
  const BookRowState({
    this.monitored,
    this.saving = false,
    this.searching = false,
  });

  final bool? monitored;

  final bool saving;

  final bool searching;
}

final bookRowProvider = NotifierProvider.autoDispose
    .family<BookRowController, BookRowState, BookRowKey>(BookRowController.new);

class BookRowController extends Notifier<BookRowState> {
  BookRowController(this.key);

  final BookRowKey key;

  ReadarrSources get _sources => key.$1;

  @override
  BookRowState build() => const BookRowState();

  bool beginSearch() {
    if (state.searching) return false;
    state = BookRowState(
      monitored: state.monitored,
      saving: state.saving,
      searching: true,
    );
    return true;
  }

  void endSearch() {
    if (!ref.mounted) return;
    state = BookRowState(monitored: state.monitored, saving: state.saving);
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
      state = BookRowState(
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
        state = BookRowState(searching: state.searching);
      }
      return result;
    } finally {
      alive.close();
    }
  }

  Future<void> _reload() async {
    if (!ref.mounted) return;
    await Future.wait([
      ref.read(booksProvider((_sources, key.$3)).notifier).reload(),
      ref.read(authorProvider((_sources, key.$3)).notifier).reload(),
    ]);
  }
}
