library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import 'discover_because_data.dart';
import 'discover_extra_data.dart';
import 'discover_rails_data.dart';

final class HiddenState {
  const HiddenState({this.titles = const [], this.read = false});

  final List<HiddenTitle> titles;

  final bool read;

  bool contains(DiscoveryMediaType type, int tmdbId) =>
      isHidden(titles, type, tmdbId);
}

List<DiscoveryTitle> withoutHidden(
  List<DiscoveryTitle> titles,
  List<HiddenTitle> hidden,
) {
  if (hidden.isEmpty) return titles;
  return [
    for (final title in titles)
      if (!isHidden(hidden, title.mediaType, title.tmdbId)) title,
  ];
}

List<DiscoveryEntry> entriesWithoutHidden(
  List<DiscoveryEntry> entries,
  List<HiddenTitle> hidden,
) {
  if (hidden.isEmpty) return entries;
  return [
    for (final entry in entries)
      if (!isHidden(hidden, entry.mediaType, entry.tmdbId)) entry,
  ];
}

DiscoverRail railWithoutHidden(DiscoverRail rail, List<HiddenTitle> hidden) {
  final titles = rail.titles;
  if (titles == null || hidden.isEmpty) return rail;
  final kept = withoutHidden(titles, hidden);
  return DiscoverRail(
    titles: kept,
    readAt: rail.readAt,
    reading: rail.reading,
    failure: rail.failure,
    withheld: titles.length - kept.length,
  );
}

DiscoverBecause becauseWithoutHidden(
  DiscoverBecause rail,
  List<HiddenTitle> hidden,
) {
  final entries = rail.entries;
  if (entries == null || hidden.isEmpty) return rail;
  return DiscoverBecause(
    entries: entriesWithoutHidden(entries, hidden),
    readAt: rail.readAt,
    reading: rail.reading,
    failure: rail.failure,
  );
}

final hiddenTitlesProvider =
    NotifierProvider<HiddenTitlesNotifier, HiddenState>(
      HiddenTitlesNotifier.new,
    );

class HiddenTitlesNotifier extends Notifier<HiddenState> {
  HiddenTitlesScope? _scope;

  @override
  HiddenState build() {
    final profile = ref.watch(
      scopeProvider.select((scope) => scope?.profileId),
    );
    if (profile == null) {
      _scope = null;
      return const HiddenState();
    }
    final scope = ref
        .read(appServicesProvider)
        .preferences
        .hiddenTitlesScope(profile);
    _scope = scope;
    final changes = scope.changes().listen((titles) {
      if (ref.mounted && _scope == scope) {
        state = HiddenState(titles: titles, read: true);
      }
    });
    ref.onDispose(() => unawaited(changes.cancel()));
    unawaited(_load(scope));
    return const HiddenState();
  }

  Future<void> _load(HiddenTitlesScope scope) async {
    try {
      final titles = await scope.read();
      if (!ref.mounted || _scope != scope) return;
      state = HiddenState(titles: titles, read: true);
    } on Object catch (error) {
      ref
          .read(appServicesProvider)
          .log
          .log(
            LogLevel.warning,
            'The hidden titles were not read (${error.runtimeType})',
          );
    }
  }

  Future<bool> hide(HiddenTitle title) async {
    final scope = _scope;
    if (scope == null) return false;
    try {
      final titles = await scope.add(title);
      if (!ref.mounted || _scope != scope) return false;
      state = HiddenState(titles: titles, read: true);
      return true;
    } on Object {
      return false;
    }
  }

  Future<bool> show(DiscoveryMediaType type, int tmdbId) async {
    final scope = _scope;
    if (scope == null) return false;
    try {
      final titles = await scope.remove(type, tmdbId);
      if (!ref.mounted || _scope != scope) return false;
      state = HiddenState(titles: titles, read: true);
      return true;
    } on Object {
      return false;
    }
  }
}

final discoverRailShownProvider =
    Provider.family<DiscoverRail, DiscoverRailKey>(
      (ref, key) => railWithoutHidden(
        ref.watch(discoverRailProvider(key)),
        ref.watch(hiddenTitlesProvider.select((state) => state.titles)),
      ),
    );

final discoverExtraShownProvider =
    Provider.family<DiscoverRail, DiscoverExtraKey>(
      (ref, key) => railWithoutHidden(
        ref.watch(discoverExtraProvider(key)),
        ref.watch(hiddenTitlesProvider.select((state) => state.titles)),
      ),
    );

final discoverBecauseShownProvider =
    Provider.family<DiscoverBecause, DiscoverBecauseKey>(
      (ref, key) => becauseWithoutHidden(
        ref.watch(discoverBecauseProvider(key)),
        ref.watch(hiddenTitlesProvider.select((state) => state.titles)),
      ),
    );
