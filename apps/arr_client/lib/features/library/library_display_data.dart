import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';

final libraryDisplayProvider =
    NotifierProvider.family<LibraryDisplayNotifier, LibraryDisplays, MediaKind>(
      LibraryDisplayNotifier.new,
    );

class LibraryDisplayNotifier extends Notifier<LibraryDisplays> {
  LibraryDisplayNotifier(this.kind);

  final MediaKind kind;

  String? _profile;

  @override
  LibraryDisplays build() {
    final profile = ref.watch(
      scopeProvider.select((scope) => scope?.profileId),
    );
    _profile = profile;
    if (profile != null) unawaited(_load(profile));
    return const LibraryDisplays();
  }

  Future<void> _load(String profile) async {
    LibraryDisplays saved;
    try {
      saved = await ref
          .read(appServicesProvider)
          .preferences
          .libraryDisplays(profile, kind);
    } catch (error) {
      _warn('A library display could not be read', error);
      return;
    }
    if (!ref.mounted || _profile != profile) return;
    if (saved != state) state = saved;
  }

  Future<void> change(LibraryLayout layout, LibraryDisplay display) =>
      _set(state.replacing(layout, display));

  Future<void> reset(LibraryLayout layout) => _set(state.without(layout));

  Future<void> _set(LibraryDisplays displays) async {
    state = displays;
    final profile = _profile;
    if (profile == null) return;
    try {
      await ref
          .read(appServicesProvider)
          .preferences
          .saveLibraryDisplays(profile, kind, displays);
    } catch (error) {
      _warn('A library display could not be saved', error);
    }
  }

  void _warn(String message, Object error) => ref
      .read(appServicesProvider)
      .log
      .log(LogLevel.warning, '$message (${error.runtimeType})');
}
