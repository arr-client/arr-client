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
    if (profile != null) {
      final changes = ref
          .watch(appServicesProvider)
          .profiles
          .changes
          .listen((_) => _loading = _loading.then((_) => _load(profile)));
      ref.onDispose(changes.cancel);
    }
    return const SavedFilters();
  }

  Future<void> _load(String profile) async {
    if (!ref.mounted) return;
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

  Future<void> save(String name, LibraryFilters filters) => _change(
    (saved) => saved.saving(SavedFilter(name: name.trim(), filters: filters)),
  );

  Future<void> remove(String name) => _change((saved) => saved.removing(name));

  Future<void> _change(SavedFilters Function(SavedFilters saved) change) {
    final profile = _profile;
    if (profile == null) return Future.value();
    return _loading = _loading.then((_) => _write(profile, change));
  }

  Future<void> _write(
    String profile,
    SavedFilters Function(SavedFilters saved) change,
  ) async {
    if (!ref.mounted) return;
    try {
      final saved = await ref
          .read(appServicesProvider)
          .preferences
          .updateSavedFilters(profile, kind, change);
      if (!ref.mounted || _profile != profile) return;
      if (saved != state) state = saved;
    } catch (error) {
      _warn('Saved filters could not be written', error);
    }
  }

  void _warn(String message, Object error) => ref
      .read(appServicesProvider)
      .log
      .log(LogLevel.warning, '$message (${error.runtimeType})');
}
