library;

import 'dart:async';
import 'dart:convert';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ui/ui.dart'
    show Staleness, ViewData, ViewError, ViewLoading, ViewState;

import '../adapters/torrent_feed.dart';
import '../models/torrent.dart';
import '../models/torrent_store.dart';
import '../models/torrent_view.dart';

const torrentViewDocument = 'qbittorrent.torrents.view';

final torrentListProvider = NotifierProvider.autoDispose
    .family<TorrentListController, ViewState<TorrentSnapshot>, TorrentFeed>(
      TorrentListController.new,
    );

final class TorrentListController extends Notifier<ViewState<TorrentSnapshot>> {
  TorrentListController(this.feed);

  final TorrentFeed feed;

  var _reads = 0;

  @override
  ViewState<TorrentSnapshot> build() {
    unawaited(Future.microtask(reload));
    return switch (feed.last) {
      final last? => ViewData(last),
      null => const ViewLoading(),
    };
  }

  Future<bool> reload() => _read(retry: false);

  Future<bool> retry() => _read(retry: true);

  Future<bool> poll() => _read(retry: false, quiet: true);

  Future<bool> _read({required bool retry, bool quiet = false}) async {
    if (!quiet && state is ViewError<TorrentSnapshot>) {
      state = const ViewLoading();
    }
    final number = ++_reads;
    final answer = await feed.read(retry: retry);
    if (!ref.mounted) return false;
    if (number != _reads) return answer is Ok<TorrentSnapshot, ServiceFailure>;
    state = switch (answer) {
      Ok(:final value) => ViewData(value),
      Err(:final error) => switch (state) {
        ViewData(:final value) => ViewData(
          value,
          staleness: Staleness(fetchedAt: value.fetchedAt, failure: error),
        ),
        ViewLoading() || ViewError() => ViewError(error),
      },
    };
    return answer is Ok<TorrentSnapshot, ServiceFailure>;
  }
}

final torrentViewProvider = NotifierProvider.autoDispose
    .family<TorrentViewController, TorrentView, TorrentFeed>(
      TorrentViewController.new,
    );

final class TorrentViewController extends Notifier<TorrentView> {
  TorrentViewController(this.feed);

  final TorrentFeed feed;

  var _changed = false;

  @override
  TorrentView build() {
    unawaited(_load());
    return const TorrentView();
  }

  Future<void> _load() async {
    final Cached<String>? saved;
    try {
      saved = await feed.cache.readDocument(torrentViewDocument);
    } on Object {
      return;
    }
    if (!ref.mounted || _changed || saved == null) return;
    try {
      final decoded = jsonDecode(saved.value);
      if (decoded is! Map<String, Object?>) return;
      final category = decoded['category'];
      final tag = decoded['tag'];
      state = TorrentView(
        sort:
            TorrentSort.values.asNameMap()[decoded['sort']] ?? TorrentSort.name,
        group: TorrentGroup.values.asNameMap()[decoded['group']],
        category: category is String ? category : null,
        tag: tag is String ? tag : null,
      );
    } on FormatException {
      return;
    }
  }

  void sortBy(TorrentSort sort) => _set(state.copyWith(sort: sort));

  void showGroup(TorrentGroup? group) =>
      _set(state.copyWith(group: (value: group)));

  void showCategory(String? category) =>
      _set(state.copyWith(category: (value: category)));

  void showTag(String? tag) => _set(state.copyWith(tag: (value: tag)));

  void clearFilters() => _set(TorrentView(sort: state.sort));

  void _set(TorrentView next) {
    _changed = true;
    state = next;
    unawaited(
      feed.cache
          .writeDocument(
            torrentViewDocument,
            jsonEncode({
              'sort': next.sort.name,
              'group': next.group?.name,
              'category': next.category,
              'tag': next.tag,
            }),
          )
          .onError<Object>((error, stackTrace) {}),
    );
  }
}
