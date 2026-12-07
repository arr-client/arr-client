import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';

final savedFiltersProvider =
    NotifierProvider.family<SavedFiltersNotifier, SavedFilters, MediaKind>(
      SavedFiltersNotifier.new,
    );

class SavedFiltersNotifier extends Notifier<SavedFilters> {
  SavedFiltersNotifier(this.kind);

  final MediaKind kind;

  String? _profile;

  Future<void> _loading = Future.value();

  @override
  SavedFilters build() {
    final profile = ref.watch(
      scopeProvider.select((scope) => scope?.profileId),
    );
    _profile = profile;
    _loading = profile == null ? Future.value() : _load(profile);
    return const SavedFilters();
  }

  Future<void> _load(String profile) async {
    SavedFilters saved;
    try {
      saved = await ref
          .read(appServicesProvider)
          .preferences
          .savedFilters(profile, kind);
    } catch (error) {
      _warn('Saved filters could not be read', error);
      return;
    }
    if (!ref.mounted || _profile != profile) return;
    if (saved != state) state = saved;
  }

  Future<void> save(String name, LibraryFilters filters) async {
    await _loading;
    if (!ref.mounted) return;
    await _set(state.saving(SavedFilter(name: name.trim(), filters: filters)));
  }

  Future<void> remove(String name) async {
    await _loading;
    if (!ref.mounted) return;
    await _set(state.removing(name));
  }

  Future<void> _set(SavedFilters filters) async {
    state = filters;
    final profile = _profile;
    if (profile == null) return;
    try {
      await ref
          .read(appServicesProvider)
          .preferences
          .saveSavedFilters(profile, kind, filters);
    } catch (error) {
      _warn('Saved filters could not be written', error);
    }
  }

  void _warn(String message, Object error) => ref
      .read(appServicesProvider)
      .log
      .log(LogLevel.warning, '$message (${error.runtimeType})');
}
