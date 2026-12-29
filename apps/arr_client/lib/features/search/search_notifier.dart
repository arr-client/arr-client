library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import 'search_hit.dart';
import 'search_state.dart';

const searchDebounce = Duration(milliseconds: 500);

const searchMinimumLength = 2;

final searchProvider =
    NotifierProvider.autoDispose<SearchNotifier, SearchState>(
      SearchNotifier.new,
    );

const _discoveryKinds = {MediaKind.movie, MediaKind.series};

List<MediaKind> searchKinds(ProfileScope scope) {
  final offered = {
    for (final (_, lookup) in scope.providers(CapabilityKind.lookup))
      ...lookup.itemKinds,
    if (scope.providers(CapabilityKind.discovery).isNotEmpty)
      ..._discoveryKinds,
  };
  return [
    for (final kind in MediaKind.values)
      if (offered.contains(kind)) kind,
  ];
}

class SearchNotifier extends Notifier<SearchState> {
  Timer? _debounce;
  final _asking = <StreamSubscription<void>>[];

  var _typed = '';

  var _sources = '';

  @override
  SearchState build() {
    ref.onDispose(_stop);
    ref.listen(scopeProvider, (_, scope) => _scopeChanged(scope));
    _sources = _signature(ref.read(scopeProvider));
    return const SearchState();
  }

  void type(String text) {
    final term = text.trim();
    if (term == _typed) return;
    _typed = term;
    _debounce?.cancel();
    if (term == state.term) return;
    if (term.length < searchMinimumLength) {
      _clear();
      return;
    }
    _debounce = Timer(searchDebounce, () => _search(term));
  }

  void submit(String text) {
    _typed = text.trim();
    _debounce?.cancel();
    if (_typed.isEmpty) {
      _clear();
    } else if (_typed != state.term) {
      _search(_typed);
    }
  }

  void retry() {
    final failed = state.failures.keys.toSet();
    if (failed.isNotEmpty) _ask(state.term, only: failed);
  }

  void _clear() {
    _cancel();
    state = const SearchState();
  }

  void _search(String term) {
    _cancel();
    state = SearchState(term: term);
    _ask(term);
  }

  void _ask(String term, {Set<SearchSource>? only}) {
    final scope = ref.read(scopeProvider);
    if (scope == null) return;
    _askFor(
      scope,
      CapabilityKind.lookup,
      only: only,
      kinds: (lookup) => lookup.itemKinds,
      read: (lookup) => lookupFound(lookup, term),
      hits: (id, found) => [
        for (final candidate in found.candidates)
          SearchHit.fromLookup(id, candidate),
      ],
      partial: (found) => switch (found.failure) {
        final failure? => (failure: failure, kinds: found.failedKinds),
        null => null,
      },
    );
    _askFor(
      scope,
      CapabilityKind.discovery,
      only: only,
      kinds: (_) => _discoveryKinds,
      read: (discovery) => _discoverySearch(discovery, term),
      hits: (id, found) => [
        for (final title in found.titles.items)
          SearchHit.fromDiscovery(id, title),
      ],
      people: (found) => found.people,
    );
  }

  ServiceResult<DiscoverySearch> _discoverySearch(
    DiscoveryProvider discovery,
    String term,
  ) async {
    if ((discovery as Object) case final PeopleSearch people) {
      return people.searchWithPeople(term);
    }
    return switch (await discovery.search(term)) {
      Err(:final error) => Err(error),
      Ok(:final value) => Ok(DiscoverySearch(titles: value)),
    };
  }

  void _askFor<T extends Capability, R>(
    ProfileScope scope,
    CapabilityKind<T> capability, {
    required Set<SearchSource>? only,
    required Set<MediaKind> Function(T provider) kinds,
    required ServiceResult<R> Function(T provider) read,
    required List<SearchHit> Function(String instanceId, R value) hits,
    SearchFailure? Function(R value)? partial,
    List<PersonHit> Function(R value)? people,
  }) {
    final offered = <String, Set<MediaKind>>{};
    final answered = <String>{};
    final answers = scope.aggregate(
      capability,
      read,
      where: (active, provider) {
        final id = active.instance.id;
        if (only != null && !only.contains((capability, id))) return false;
        offered[id] = kinds(provider);
        return true;
      },
    );
    _asking.add(
      answers.listen((aggregate) {
        final pending = {...state.pending};
        final failures = {...state.failures};
        var found = state.hits;
        var faces = state.people;
        for (final part in aggregate.parts) {
          final id = part.instance.instance.id;
          final source = (capability, id);
          if (only != null && !only.contains(source)) continue;
          if (answered.contains(id)) continue;
          final its = offered[id] ?? const <MediaKind>{};
          switch (part.result) {
            case null:
              pending[source] = its;
              failures.remove(source);
              continue;
            case Ok(:final value):
              failures.remove(source);
              found = mergeHits(found, hits(id, value));
              if (people?.call(value) case final arrived?) {
                faces = [...faces, ...arrived];
              }
              if (partial?.call(value) case final part?) {
                failures[source] = part;
              }
            case Err(:final error):
              failures[source] = (failure: error, kinds: its);
          }
          answered.add(id);
          pending.remove(source);
        }
        state = SearchState(
          term: state.term,
          hits: found,
          people: faces,
          pending: pending,
          failures: failures,
        );
      }),
    );
  }

  void _scopeChanged(ProfileScope? scope) {
    final sources = _signature(scope);
    if (sources == _sources) return;
    _sources = sources;
    if (state.term.isNotEmpty) _search(state.term);
  }

  static String _signature(ProfileScope? scope) => [
    if (scope != null) ...[
      scope.profileId,
      for (final active in scope.instances)
        if (active.capabilities.contains(CapabilityKind.lookup) ||
            active.capabilities.contains(CapabilityKind.discovery))
          '${active.instance.id} ${identityHashCode(active.context.http)} '
              '${active.capabilities.contains(CapabilityKind.lookup)} '
              '${active.capabilities.contains(CapabilityKind.discovery)}',
    ],
  ].join('\n');

  void _cancel() {
    for (final subscription in _asking) {
      unawaited(subscription.cancel());
    }
    _asking.clear();
  }

  void _stop() {
    _debounce?.cancel();
    _cancel();
  }
}
