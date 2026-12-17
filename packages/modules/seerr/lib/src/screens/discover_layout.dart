library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'seerr_source.dart';

final discoverLayoutProvider = NotifierProvider.autoDispose
    .family<DiscoverLayoutController, LibraryLayout, SeerrSource>(
      DiscoverLayoutController.new,
    );

class DiscoverLayoutController extends Notifier<LibraryLayout> {
  DiscoverLayoutController(this.source);

  final SeerrSource source;

  var _chosen = false;

  @override
  LibraryLayout build() {
    unawaited(_load());
    return LibraryLayout.list;
  }

  Future<void> _load() async {
    final scope = source.layout;
    if (scope == null) return;
    final saved = await scope.read();
    if (ref.mounted && !_chosen) state = saved;
  }

  Future<void> choose(LibraryLayout layout) {
    _chosen = true;
    state = layout;
    return source.layout?.save(layout) ?? Future<void>.value();
  }
}
