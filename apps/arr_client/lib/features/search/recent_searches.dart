library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';

const recentSearchLimit = 10;

final recentSearchesProvider = NotifierProvider<RecentSearches, List<String>>(
  RecentSearches.new,
);

class RecentSearches extends Notifier<List<String>> {
  String? _profile;
  Future<void> _ready = Future<void>.value();

  @override
  List<String> build() {
    final profile = ref.watch(
      scopeProvider.select((scope) => scope?.profileId),
    );
    _profile = profile;
    _ready = profile == null ? Future<void>.value() : _load(profile);
    return const [];
  }

  Future<void> _load(String profile) async {
    final services = ref.read(appServicesProvider);
    try {
      final saved = await services.preferences.recentSearches(profile);
      if (!ref.mounted || _profile != profile) return;
      state = _merge(saved);
    } on Object catch (error) {
      services.log.log(
        LogLevel.warning,
        'The recent searches were not read (${error.runtimeType})',
      );
    }
  }

  Future<void> remember(String text) async {
    final term = text.trim();
    if (term.isEmpty) return;
    await _ready;
    if (ref.mounted) _set(_merge([term, ...state]));
  }

  Future<void> clear() async {
    await _ready;
    if (ref.mounted) _set(const []);
  }

  static List<String> _merge(List<String> terms) {
    final seen = <String>{};
    return [
      for (final term in terms)
        if (seen.add(term.toLowerCase())) term,
    ].take(recentSearchLimit).toList();
  }

  void _set(List<String> terms) {
    state = terms;
    final profile = _profile;
    if (profile == null) return;
    final services = ref.read(appServicesProvider);
    unawaited(
      services.preferences.saveRecentSearches(profile, terms).catchError((
        Object error,
      ) {
        services.log.log(
          LogLevel.warning,
          'The recent searches were not saved (${error.runtimeType})',
        );
      }),
    );
  }
}
