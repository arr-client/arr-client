library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import 'item_history_controller.dart';

final historyEpisodesProvider = NotifierProvider.autoDispose
    .family<HistoryEpisodes, Map<ItemRef, Episode>, ItemHistoryKey>(
      HistoryEpisodes.new,
    );

final class HistoryEpisodes extends Notifier<Map<ItemRef, Episode>> {
  HistoryEpisodes(this.key);

  final ItemHistoryKey key;

  var _generation = 0;

  var _answered = false;

  @override
  Map<ItemRef, Episode> build() {
    _answered = false;
    if (key.item.kind != MediaKind.series) return const {};
    ref.listen(
      itemHistoryProvider(key).select((history) => history.fetchedAt),
      (_, fetchedAt) {
        if (fetchedAt != null) unawaited(_read());
      },
      fireImmediately: true,
    );
    unawaited(_readSaved());
    return const {};
  }

  Future<void> _readSaved() async {
    final saved = await _ask(
      (library) async => switch (await library.cachedChildren(key.item)) {
        Ok(:final value) => value?.value,
        Err() => null,
      },
    );
    if (saved != null && !_answered) state = _byRef(saved);
  }

  Future<void> _read() async {
    final generation = ++_generation;
    final read = await _ask(
      (library) async => switch (await library.children(key.item)) {
        Ok(:final value) => value,
        Err() => null,
      },
    );
    if (read == null || generation != _generation) return;
    _answered = true;
    state = _byRef(read);
  }

  Future<List<LibraryItem>?> _ask(
    Future<List<LibraryItem>?> Function(LibraryProvider library) read,
  ) async {
    await null;
    if (!ref.mounted) return null;
    final services = ref.read(appServicesProvider);
    final log = services.log;
    final active = services.registry.scope?.instance(key.item.instanceId);
    if (active == null ||
        !identical(active.context.http, key.client) ||
        active.instance.authFailed) {
      return null;
    }
    try {
      final library = active.capability(CapabilityKind.library);
      if (library == null) return null;
      final items = await read(library);
      return ref.mounted && active.isCurrent ? items : null;
    } catch (error) {
      log.log(LogLevel.error, 'An episode read failed (${error.runtimeType})');
      return null;
    }
  }

  static Map<ItemRef, Episode> _byRef(List<LibraryItem> items) => {
    for (final item in items)
      if (item is Episode) item.ref: item,
  };
}
