library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ui/ui.dart';

import '../models/series_record.dart';
import 'readarr_sources.dart';

const seriesStripLimit = 40;

const seriesStatesMaxAge = Duration(hours: 24);

final class SeriesStripEntry {
  const SeriesStripEntry({
    required this.bookId,
    required this.number,
    required this.current,
    this.position,
    this.book,
    this.state,
  });

  final int bookId;

  final int number;

  final String? position;

  final bool current;

  final Book? book;

  final ItemState? state;

  SeriesStripEntry shownAs(Book page) => SeriesStripEntry(
    bookId: bookId,
    number: number,
    position: position,
    current: current,
    book: page,
    state: state,
  );

  String get label =>
      position == null || position!.isEmpty ? '$number' : position!;
}

final class SeriesStrip {
  const SeriesStrip({
    required this.listed,
    required this.title,
    required this.entries,
    required this.total,
    required this.currentNumber,
    this.statesOld = false,
  });

  final bool listed;

  final String title;

  final List<SeriesStripEntry> entries;

  final int total;

  final int currentNumber;

  final bool statesOld;
}

final class BookSeriesKey {
  const BookSeriesKey({
    required this.sources,
    required this.book,
    required this.author,
    required this.seriesTitle,
  });

  final ReadarrSources sources;

  final ItemRef book;

  final ItemRef author;

  final String? seriesTitle;

  @override
  bool operator ==(Object other) =>
      other is BookSeriesKey &&
      other.sources == sources &&
      other.book == book &&
      other.author == author &&
      other.seriesTitle == seriesTitle;

  @override
  int get hashCode => Object.hash(sources, book, author, seriesTitle);
}

final bookSeriesProvider = NotifierProvider.autoDispose
    .family<BookSeriesController, ViewState<SeriesStrip>, BookSeriesKey>(
      BookSeriesController.new,
    );

class BookSeriesController extends Notifier<ViewState<SeriesStrip>> {
  BookSeriesController(this.key);

  final BookSeriesKey key;

  var _load = 0;

  DateTime? _fetchedAt;

  @override
  ViewState<SeriesStrip> build() {
    _load = 0;
    _fetchedAt = null;
    scheduleMicrotask(() {
      if (ref.mounted) unawaited(refresh());
    });
    return const ViewLoading();
  }

  Future<void> refresh() async {
    if (!ref.mounted) return;
    final load = ++_load;
    state = switch (state) {
      ViewError() => const ViewLoading(),
      ViewData(:final value, :final staleness?) => ViewData(
        value,
        staleness: Staleness(fetchedAt: staleness.fetchedAt),
      ),
      final other => other,
    };
    final read = await key.sources.series(key.author);
    if (!ref.mounted || load != _load) return;
    switch (read) {
      case Ok(:final value):
        final strip = await _strip(value);
        if (!ref.mounted || load != _load) return;
        _fetchedAt = DateTime.now().toUtc();
        state = ViewData(strip);
      case Err(:final error):
        state = switch (state) {
          ViewData(:final value) => ViewData(
            value,
            staleness: Staleness(
              fetchedAt: _fetchedAt ?? DateTime.now().toUtc(),
              failure: error,
            ),
          ),
          _ => ViewError(error),
        };
    }
  }

  AuthorSeries? _own(List<AuthorSeries> all) {
    final holding = [
      for (final series in all)
        if (series.entries.any((entry) => entry.bookId == key.book.remoteId))
          series,
    ];
    return holding
            .where((series) => series.title == key.seriesTitle)
            .firstOrNull ??
        holding.firstOrNull;
  }

  Future<SeriesStrip> _strip(List<AuthorSeries> all) async {
    final series = _own(all);
    if (series == null) {
      return SeriesStrip(
        listed: false,
        title: key.seriesTitle ?? '',
        entries: const [],
        total: 0,
        currentNumber: 0,
      );
    }
    final seen = <int>{};
    final listed = [
      for (final entry in series.entries)
        if (seen.add(entry.bookId)) entry,
    ];
    final total = listed.length;
    final at = listed.indexWhere((entry) => entry.bookId == key.book.remoteId);
    final shown = <int>[
      for (var index = 0; index < total; index++)
        if (index < seriesStripLimit - (at >= seriesStripLimit ? 1 : 0) ||
            index == at)
          index,
    ];
    final (known, old) = await _library();
    final entries = <SeriesStripEntry>[];
    var anyOld = old;
    for (final index in shown) {
      final entry = listed[index];
      final current = index == at;
      final (book, bookOld) = current
          ? (null, false)
          : switch (known[entry.bookId]) {
              final listed? => (listed, old),
              null => await _saved(entry),
            };
      anyOld = anyOld || bookOld;
      entries.add(
        SeriesStripEntry(
          bookId: entry.bookId,
          number: index + 1,
          position: entry.position,
          current: current,
          book: book,
          state: bookOld ? null : book?.state,
        ),
      );
    }
    return SeriesStrip(
      listed: true,
      title: series.title,
      entries: entries,
      total: total,
      currentNumber: at + 1,
      statesOld: anyOld,
    );
  }

  Future<(Map<int, Book>, bool)> _library() async {
    final cached = await key.sources.library.cachedChildren(key.author);
    return switch (cached) {
      Ok(value: Cached(:final value, :final fetchedAt)) => (
        {
          for (final item in value)
            if (item is Book) item.ref.remoteId: item,
        },
        DateTime.now().toUtc().difference(fetchedAt) > seriesStatesMaxAge,
      ),
      _ => (const <int, Book>{}, false),
    };
  }

  Future<(Book?, bool)> _saved(SeriesEntry entry) async {
    final cached = await key.sources.library.cachedItem(
      key.sources.book(entry.bookId),
    );
    return switch (cached) {
      Ok(value: Cached(value: final Book book, :final fetchedAt)) => (
        book,
        DateTime.now().toUtc().difference(fetchedAt) > seriesStatesMaxAge,
      ),
      _ => (null, false),
    };
  }
}
