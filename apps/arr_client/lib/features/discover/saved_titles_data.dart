library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import 'discover_rails_data.dart';

enum SavedNoticeKind { saved, removed, failed }

final class SavedNotice {
  const SavedNotice(this.kind, this.title, {this.inRail = false});

  final SavedNoticeKind kind;

  final bool inRail;

  final String title;
}

final class SavedState {
  const SavedState({this.titles = const [], this.notice, this.read = false});

  final List<SavedTitle> titles;

  final SavedNotice? notice;

  final bool read;

  bool contains(DiscoveryMediaType type, int tmdbId) =>
      isSaved(titles, type, tmdbId);
}

List<SavedTitle> savedVisible(
  List<SavedTitle> titles,
  Set<String> serviceIds,
) => [
  for (final title in titles)
    if (serviceIds.contains(title.serviceId)) title,
];

final savedTitlesProvider = NotifierProvider<SavedTitlesNotifier, SavedState>(
  SavedTitlesNotifier.new,
);

class SavedTitlesNotifier extends Notifier<SavedState> {
  SavedTitlesScope? _scope;

  @override
  SavedState build() {
    final profile = ref.watch(
      scopeProvider.select((scope) => scope?.profileId),
    );
    if (profile == null) {
      _scope = null;
      return const SavedState();
    }
    final scope = ref
        .read(appServicesProvider)
        .preferences
        .savedTitlesScope(profile);
    _scope = scope;
    final changes = scope.changes().listen((titles) {
      if (ref.mounted && _scope == scope) {
        state = SavedState(titles: titles, notice: state.notice, read: true);
      }
    });
    ref.onDispose(() => unawaited(changes.cancel()));
    ref.listen(discoverReloadProvider, (_, _) => clearNotice());
    ref.listen(savedReloadProvider, (_, _) => clearNotice());
    unawaited(_load(scope));
    return const SavedState();
  }

  Future<void> _load(SavedTitlesScope scope) async {
    try {
      final titles = await scope.read();
      if (!ref.mounted || _scope != scope) return;
      state = SavedState(titles: titles, notice: state.notice, read: true);
    } on Object catch (error) {
      ref
          .read(appServicesProvider)
          .log
          .log(
            LogLevel.warning,
            'The saved titles were not read (${error.runtimeType})',
          );
    }
  }

  Future<void> save(SavedTitle title) async {
    final scope = _scope;
    if (scope == null) return;
    try {
      final titles = await scope.add(title);
      if (!ref.mounted || _scope != scope) return;
      state = SavedState(
        titles: titles,
        notice: SavedNotice(SavedNoticeKind.saved, title.title),
        read: true,
      );
    } on Object {
      _failed(title.title);
    }
  }

  Future<void> remove(
    DiscoveryMediaType type,
    int tmdbId,
    String name, {
    bool inRail = false,
  }) async {
    final scope = _scope;
    if (scope == null) return;
    try {
      final titles = await scope.remove(type, tmdbId);
      if (!ref.mounted || _scope != scope) return;
      state = SavedState(
        titles: titles,
        notice: SavedNotice(SavedNoticeKind.removed, name, inRail: inRail),
        read: true,
      );
    } on Object {
      _failed(name, inRail: inRail);
    }
  }

  void _failed(String name, {bool inRail = false}) {
    if (!ref.mounted) return;
    state = SavedState(
      titles: state.titles,
      notice: SavedNotice(SavedNoticeKind.failed, name, inRail: inRail),
      read: state.read,
    );
  }

  void clearNotice() {
    if (state.notice == null) return;
    state = SavedState(titles: state.titles, read: state.read);
  }
}

typedef SavedStandingKey = (
  String instanceId,
  DiscoveryMediaType mediaType,
  int tmdbId,
);

final savedReloadProvider = NotifierProvider<DiscoverReload, int>(
  DiscoverReload.new,
);

final savedStandingProvider =
    NotifierProvider.family<
      SavedStandingNotifier,
      DiscoveryTitle?,
      SavedStandingKey
    >(SavedStandingNotifier.new);

class SavedStandingNotifier extends Notifier<DiscoveryTitle?> {
  SavedStandingNotifier(this.key);

  final SavedStandingKey key;

  var _round = 0;

  @override
  DiscoveryTitle? build() {
    ref.listen(discoverReloadProvider, (_, _) => unawaited(reload()));
    ref.listen(savedReloadProvider, (_, _) => unawaited(reload()));
    Future.microtask(reload);
    return null;
  }

  Future<void> reload() async {
    if (!ref.mounted) return;
    final round = ++_round;
    final provider = ref
        .read(scopeProvider)
        ?.instance(key.$1)
        ?.capability(CapabilityKind.discovery);
    if (provider == null) return;
    Result<DiscoveryTitle, ServiceFailure> answer;
    try {
      answer = await provider.detail(
        DiscoveryRef(mediaType: key.$2, tmdbId: key.$3),
      );
    } on Object {
      return;
    }
    if (!ref.mounted || round != _round) return;
    if (answer case Ok(:final value)) state = value;
  }
}
