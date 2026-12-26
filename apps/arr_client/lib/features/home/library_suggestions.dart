library;

import 'dart:math';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../calendar/service_answer.dart';
import '../calendar/service_read_notifier.dart';
import 'rails_data.dart';

const librarySuggestionLimit = 12;

const librarySuggestionStale = Duration(days: 1);

typedef SavedItem = ({LibraryItem item, DateTime readAt});

final libraryHeldProvider =
    NotifierProvider<
      ServiceReadNotifier<LibraryProvider, SavedItem>,
      ServiceAnswers<SavedItem>?
    >(_LibraryHeld.new);

class _LibraryHeld extends ServiceReadNotifier<LibraryProvider, SavedItem> {
  @override
  CapabilityKind<LibraryProvider> get kind => CapabilityKind.library;

  @override
  ServiceResult<List<SavedItem>> read(LibraryProvider provider) async =>
      switch (await provider.cachedList()) {
        Ok(value: final saved?) => Ok([
          for (final item in saved.value) (item: item, readAt: saved.fetchedAt),
        ]),
        Ok() => const Ok([]),
        Err(:final error) => Err(error),
      };
}

final class LibrarySuggestions {
  const LibrarySuggestions({
    required this.entries,
    required this.square,
    this.readAt,
  });

  static const none = LibrarySuggestions(entries: [], square: false);

  final List<FeedEntry<LibraryItem>> entries;

  final bool square;

  final DateTime? readAt;

  bool staleAt(DateTime now) {
    final at = readAt;
    return at != null && now.difference(at) > librarySuggestionStale;
  }
}

bool _held(LibraryItem item) =>
    item.state == ItemState.downloaded || item.state == ItemState.partial;

bool _tall(MediaKind kind) =>
    kind == MediaKind.series ||
    kind == MediaKind.movie ||
    kind == MediaKind.book;

bool _cover(MediaKind kind) =>
    kind == MediaKind.album || kind == MediaKind.artist;

typedef _Candidate = ({FeedEntry<LibraryItem> entry, DateTime readAt});

LibrarySuggestions _shuffled(
  List<_Candidate> held,
  int seed, {
  required bool square,
}) {
  final ordered = [...held]
    ..sort((a, b) {
      final byService = a.entry.instanceId.compareTo(b.entry.instanceId);
      return byService != 0
          ? byService
          : a.entry.value.ref.remoteId.compareTo(b.entry.value.ref.remoteId);
    });
  ordered.shuffle(Random(seed));
  final picked = ordered.take(librarySuggestionLimit).toList();
  DateTime? oldest;
  for (final candidate in picked) {
    if (oldest == null || candidate.readAt.isBefore(oldest)) {
      oldest = candidate.readAt;
    }
  }
  return LibrarySuggestions(
    entries: [for (final candidate in picked) candidate.entry],
    square: square,
    readAt: oldest,
  );
}

LibrarySuggestions librarySuggestions(
  ServiceAnswers<SavedItem>? answers,
  int seed,
) {
  if (answers == null) return LibrarySuggestions.none;
  final tall = <_Candidate>[];
  final cover = <_Candidate>[];
  for (final answer in answers) {
    for (final saved in answer.value ?? const <SavedItem>[]) {
      final item = saved.item;
      if (!_held(item)) continue;
      final candidate = (
        entry: (instanceId: answer.instanceId, value: item),
        readAt: saved.readAt,
      );
      if (_tall(item.ref.kind)) {
        tall.add(candidate);
      } else if (_cover(item.ref.kind)) {
        cover.add(candidate);
      }
    }
  }
  if (tall.isNotEmpty) return _shuffled(tall, seed, square: false);
  if (cover.isNotEmpty) return _shuffled(cover, seed, square: true);
  return LibrarySuggestions.none;
}
