library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';

const searchWallFromWidth = 600.0;

final searchLayoutProvider =
    NotifierProvider<SearchLayoutChoice, LibraryLayout?>(
      SearchLayoutChoice.new,
    );

class SearchLayoutChoice extends Notifier<LibraryLayout?> {
  String? _profile;

  @override
  LibraryLayout? build() {
    final profile = ref.watch(
      scopeProvider.select((scope) => scope?.profileId),
    );
    _profile = profile;
    if (profile != null) unawaited(_load(profile));
    return null;
  }

  Future<void> _load(String profile) async {
    final services = ref.read(appServicesProvider);
    try {
      final saved = await services.preferences.searchLayout(profile);
      if (!ref.mounted || _profile != profile || state != null) return;
      state = saved;
    } on Object catch (error) {
      services.log.log(
        LogLevel.warning,
        'The search layout was not read (${error.runtimeType})',
      );
    }
  }

  void choose(LibraryLayout layout) {
    state = layout;
    final profile = _profile;
    if (profile == null) return;
    final services = ref.read(appServicesProvider);
    unawaited(
      services.preferences.saveSearchLayout(profile, layout).catchError((
        Object error,
      ) {
        services.log.log(
          LogLevel.warning,
          'The search layout was not saved (${error.runtimeType})',
        );
      }),
    );
  }
}

LibraryLayout searchLayoutFor(LibraryLayout? chosen, double width) =>
    chosen ??
    (width >= searchWallFromWidth ? LibraryLayout.grid : LibraryLayout.list);
