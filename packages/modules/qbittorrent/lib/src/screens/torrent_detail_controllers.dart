library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ui/ui.dart'
    show Staleness, ViewData, ViewError, ViewLoading, ViewState;

import '../adapters/torrent_detail_reader.dart';
import '../models/torrent_detail.dart';

final class PartKey {
  const PartKey(this.reader, this.hash);

  final TorrentDetailReader reader;

  final String hash;

  @override
  bool operator ==(Object other) =>
      other is PartKey && other.reader == reader && other.hash == hash;

  @override
  int get hashCode => Object.hash(reader, hash);
}

final class PartController<T> extends Notifier<ViewState<T>> {
  PartController(this._read);

  final ServiceResult<T> Function() _read;

  var _reads = 0;

  DateTime? _fetchedAt;

  @override
  ViewState<T> build() {
    unawaited(Future.microtask(reload));
    return const ViewLoading();
  }

  Future<bool> reload({bool quiet = false}) async {
    if (!quiet && state is ViewError<T>) state = const ViewLoading();
    final number = ++_reads;
    final answer = await _read();
    if (!ref.mounted) return false;
    if (number != _reads) return answer is Ok<T, ServiceFailure>;
    switch (answer) {
      case Ok(:final value):
        _fetchedAt = DateTime.now();
        state = ViewData(value);
      case Err(:final error):
        state = switch (state) {
          ViewData(:final value) => ViewData(
            value,
            staleness: Staleness(
              fetchedAt: _fetchedAt ?? DateTime.now(),
              failure: error,
            ),
          ),
          ViewLoading() || ViewError() => ViewError(error),
        };
    }
    return answer is Ok<T, ServiceFailure>;
  }
}

final torrentDetailsProvider = NotifierProvider.autoDispose
    .family<PartController<TorrentDetails>, ViewState<TorrentDetails>, PartKey>(
      (key) => PartController(() => key.reader.details(key.hash)),
    );

final torrentFilesProvider = NotifierProvider.autoDispose
    .family<
      PartController<List<TorrentFile>>,
      ViewState<List<TorrentFile>>,
      PartKey
    >((key) => PartController(() => key.reader.files(key.hash)));

final torrentTrackersProvider = NotifierProvider.autoDispose
    .family<
      PartController<List<TorrentTracker>>,
      ViewState<List<TorrentTracker>>,
      PartKey
    >((key) => PartController(() => key.reader.trackers(key.hash)));
