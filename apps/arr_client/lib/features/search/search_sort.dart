library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import 'search_hit.dart';

enum SearchSort {
  bestMatch,
  newest,
  highestRated;

  static SearchSort? named(String? name) => SearchSort.values.asNameMap()[name];
}

final searchSortProvider = NotifierProvider<SearchSortChoice, SearchSort>(
  SearchSortChoice.new,
);

class SearchSortChoice extends Notifier<SearchSort> {
  String? _profile;
  var _chosen = false;

  @override
  SearchSort build() {
    final profile = ref.watch(
      scopeProvider.select((scope) => scope?.profileId),
    );
    _profile = profile;
    _chosen = false;
    if (profile != null) unawaited(_load(profile));
    return SearchSort.bestMatch;
  }

  Future<void> _load(String profile) async {
    final services = ref.read(appServicesProvider);
    try {
      final saved = SearchSort.named(
        await services.preferences.searchSort(profile),
      );
      if (!ref.mounted || _profile != profile || _chosen || saved == null) {
        return;
      }
      state = saved;
    } on Object catch (error) {
      services.log.log(
        LogLevel.warning,
        'The search sort was not read (${error.runtimeType})',
      );
    }
  }

  void choose(SearchSort sort) {
    _chosen = true;
    state = sort;
    final profile = _profile;
    if (profile == null) return;
    final services = ref.read(appServicesProvider);
    unawaited(
      services.preferences.saveSearchSort(profile, sort.name).catchError((
        Object error,
      ) {
        services.log.log(
          LogLevel.warning,
          'The search sort was not saved (${error.runtimeType})',
        );
      }),
    );
  }
}

int? searchReleaseOf(SearchHit hit) {
  for (final title in hit.discovered.values) {
    if (title.releaseDate case final date?) {
      return date.year * 10000 + date.month * 100 + date.day;
    }
  }
  return switch (hit.year) {
    final year? => year * 10000 + 101,
    null => null,
  };
}

double? searchRatingOf(SearchHit hit) {
  for (final title in hit.discovered.values) {
    if (title.rating case final rating? when rating > 0) return rating;
  }
  final facts = hit.facts;
  if (facts.rating case final rating? when rating > 0) {
    final scale = facts.ratingScale ?? (rating > 10 ? 100 : 10);
    return rating / scale * 10;
  }
  return null;
}

List<SearchHit> sortedHits(List<SearchHit> hits, SearchSort sort) {
  if (sort == SearchSort.bestMatch || hits.length < 2) return hits;
  final keyed = [
    for (final (index, hit) in hits.indexed)
      (
        index: index,
        hit: hit,
        key: switch (sort) {
          SearchSort.newest => searchReleaseOf(hit),
          _ => searchRatingOf(hit),
        },
      ),
  ];
  keyed.sort((a, b) {
    final first = a.key;
    final second = b.key;
    if (first != null && second != null) {
      final by = second.compareTo(first);
      if (by != 0) return by;
    } else if (first != null) {
      return -1;
    } else if (second != null) {
      return 1;
    }
    return a.index.compareTo(b.index);
  });
  return [for (final one in keyed) one.hit];
}
