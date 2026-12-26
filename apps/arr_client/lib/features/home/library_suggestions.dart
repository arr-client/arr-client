library;

import 'dart:math';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../calendar/service_answer.dart';
import '../calendar/service_read_notifier.dart';
import 'rails_data.dart';

const librarySuggestionLimit = 12;

final libraryHeldProvider =
    NotifierProvider<
      ServiceReadNotifier<LibraryProvider, LibraryItem>,
      ServiceAnswers<LibraryItem>?
    >(_LibraryHeld.new);

class _LibraryHeld extends ServiceReadNotifier<LibraryProvider, LibraryItem> {
  @override
  CapabilityKind<LibraryProvider> get kind => CapabilityKind.library;

  @override
  ServiceResult<List<LibraryItem>> read(LibraryProvider provider) =>
      provider.list();
}

final class LibrarySuggestions {
  const LibrarySuggestions({required this.entries, required this.square});

  static const none = LibrarySuggestions(entries: [], square: false);

  final List<FeedEntry<LibraryItem>> entries;

  final bool square;
}

bool _held(LibraryItem item) =>
    item.state == ItemState.downloaded || item.state == ItemState.partial;

bool _tall(MediaKind kind) =>
    kind == MediaKind.series ||
    kind == MediaKind.movie ||
    kind == MediaKind.book;

bool _cover(MediaKind kind) =>
    kind == MediaKind.album || kind == MediaKind.artist;

List<FeedEntry<LibraryItem>> _shuffled(
  List<FeedEntry<LibraryItem>> held,
  int seed,
) {
  final ordered = [...held]
    ..sort((a, b) {
      final byService = a.instanceId.compareTo(b.instanceId);
      return byService != 0
          ? byService
          : a.value.ref.remoteId.compareTo(b.value.ref.remoteId);
    });
  ordered.shuffle(Random(seed));
  return ordered.take(librarySuggestionLimit).toList();
}

LibrarySuggestions librarySuggestions(
  ServiceAnswers<LibraryItem>? answers,
  int seed,
) {
  if (answers == null) return LibrarySuggestions.none;
  final tall = <FeedEntry<LibraryItem>>[];
  final cover = <FeedEntry<LibraryItem>>[];
  for (final answer in answers) {
    for (final item in answer.value ?? const <LibraryItem>[]) {
      if (!_held(item)) continue;
      final entry = (instanceId: answer.instanceId, value: item);
      if (_tall(item.ref.kind)) {
        tall.add(entry);
      } else if (_cover(item.ref.kind)) {
        cover.add(entry);
      }
    }
  }
  if (tall.isNotEmpty) {
    return LibrarySuggestions(entries: _shuffled(tall, seed), square: false);
  }
  if (cover.isNotEmpty) {
    return LibrarySuggestions(entries: _shuffled(cover, seed), square: true);
  }
  return LibrarySuggestions.none;
}
