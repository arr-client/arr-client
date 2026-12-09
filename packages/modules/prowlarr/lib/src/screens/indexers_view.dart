library;

import 'dart:async';
import 'dart:convert';

import 'package:core/core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ui/ui.dart' show serverText;

import 'prowlarr_source.dart';

enum IndexerState { working, paused, off }

enum IndexerSort { name, priority, state }

const indexersViewDocument = 'prowlarr.indexers.view';

IndexerState indexerStateOf(Indexer indexer, DateTime now) {
  if (!indexer.enabled) return IndexerState.off;
  final until = indexer.failureUntil;
  return until != null && until.isAfter(now)
      ? IndexerState.paused
      : IndexerState.working;
}

const _folds = {
  'a': 'àáâãäåāăą',
  'c': 'çćĉċč',
  'd': 'ďđ',
  'e': 'èéêëēĕėęě',
  'g': 'ĝğġģ',
  'h': 'ĥħ',
  'i': 'ìíîïĩīĭįı',
  'j': 'ĵ',
  'k': 'ķ',
  'l': 'ĺļľŀł',
  'n': 'ñńņňŉ',
  'o': 'òóôõöøōŏő',
  'r': 'ŕŗř',
  's': 'śŝşš',
  't': 'ţťŧ',
  'u': 'ùúûüũūŭůűų',
  'w': 'ŵ',
  'y': 'ýÿŷ',
  'z': 'źżž',
};

final _combining = RegExp('[\u0300-\u036f]');

final _folded = {
  for (final MapEntry(:key, :value) in _folds.entries)
    for (final letter in value.split('')) letter: key,
};

String foldName(String name) {
  final shown = (serverText(name) ?? '').toLowerCase().replaceAll(
    _combining,
    '',
  );
  return shown.split('').map((letter) => _folded[letter] ?? letter).join();
}

List<Indexer> arrangeIndexers(
  List<Indexer> indexers, {
  required IndexerSort sort,
  required IndexerState? state,
  required String name,
  required DateTime now,
}) {
  final wanted = foldName(name);
  final kept = [
    for (final indexer in indexers)
      if ((state == null || indexerStateOf(indexer, now) == state) &&
          (wanted.isEmpty || foldName(indexer.name).contains(wanted)))
        indexer,
  ];
  int byName(Indexer a, Indexer b) {
    final order = a.name.toLowerCase().compareTo(b.name.toLowerCase());
    return order != 0 ? order : a.id.compareTo(b.id);
  }

  int byPriority(Indexer a, Indexer b) {
    final left = a.priority;
    final right = b.priority;
    if (left == right) return byName(a, b);
    if (left == null) return 1;
    if (right == null) return -1;
    return left.compareTo(right);
  }

  int byState(Indexer a, Indexer b) {
    final order = indexerStateOf(
      a,
      now,
    ).index.compareTo(indexerStateOf(b, now).index);
    return order != 0 ? order : byName(a, b);
  }

  return kept..sort(switch (sort) {
    IndexerSort.name => byName,
    IndexerSort.priority => byPriority,
    IndexerSort.state => byState,
  });
}

@immutable
final class IndexersView {
  const IndexersView({this.sort = IndexerSort.name, this.state});

  final IndexerSort sort;

  final IndexerState? state;

  @override
  bool operator ==(Object other) =>
      other is IndexersView && other.sort == sort && other.state == state;

  @override
  int get hashCode => Object.hash(sort, state);
}

final indexersViewProvider = NotifierProvider.autoDispose
    .family<IndexersViewController, IndexersView, ProwlarrSource>(
      IndexersViewController.new,
    );

final class IndexersViewController extends Notifier<IndexersView> {
  IndexersViewController(this.source);

  final ProwlarrSource source;

  var _changed = false;

  @override
  IndexersView build() {
    unawaited(_load());
    return const IndexersView();
  }

  Future<void> _load() async {
    final Cached<String>? saved;
    try {
      saved = await source.cache.readDocument(indexersViewDocument);
    } on Object {
      return;
    }
    if (!ref.mounted || _changed || saved == null) return;
    try {
      final decoded = jsonDecode(saved.value);
      if (decoded is! Map<String, Object?>) return;
      state = IndexersView(
        sort:
            IndexerSort.values.asNameMap()[decoded['sort']] ?? IndexerSort.name,
        state: IndexerState.values.asNameMap()[decoded['state']],
      );
    } on FormatException {
      return;
    }
  }

  void sortBy(IndexerSort sort) =>
      _set(IndexersView(sort: sort, state: state.state));

  void show(IndexerState? only) =>
      _set(IndexersView(sort: state.sort, state: only));

  void _set(IndexersView next) {
    _changed = true;
    state = next;
    unawaited(
      source.cache
          .writeDocument(
            indexersViewDocument,
            jsonEncode({'sort': next.sort.name, 'state': next.state?.name}),
          )
          .onError<Object>((error, stackTrace) {}),
    );
  }
}
