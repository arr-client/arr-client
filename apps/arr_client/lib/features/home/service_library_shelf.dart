library;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../calendar/service_answer.dart';
import '../calendar/service_read_notifier.dart';
import '../library/library_query.dart';
import 'library_suggestions.dart';
import 'service_browse_logic.dart';

final libraryShelfProvider = NotifierProvider.autoDispose
    .family<
      ServiceReadNotifier<LibraryProvider, SavedItem>,
      ServiceAnswers<SavedItem>?,
      String
    >(_LibraryShelf.new);

class _LibraryShelf extends ServiceReadNotifier<LibraryProvider, SavedItem> {
  _LibraryShelf(this.instanceId);

  final String instanceId;

  @override
  CapabilityKind<LibraryProvider> get kind => CapabilityKind.library;

  @override
  bool asks(ActiveInstance active) => active.instance.id == instanceId;

  @override
  ServiceResult<List<SavedItem>> read(LibraryProvider provider) async {
    final shelf = provider is LibraryShelves ? provider.shelf : provider;
    final Cached<List<LibraryItem>>? saved;
    switch (await shelf.cachedList()) {
      case Ok(:final value):
        saved = value;
      case Err(:final error):
        return Err(error);
    }
    if (saved == null) return const Ok([]);
    var sort = const LibrarySort();
    final profileId = ref.read(scopeProvider)?.profileId;
    if (profileId != null) {
      try {
        final view = await ref
            .read(appServicesProvider)
            .preferences
            .view(profileId, shelf.itemKind);
        sort = view.sort;
      } on Object {
        sort = const LibrarySort();
      }
    }
    var names = const LibraryNames();
    if (await shelf.cachedOptions() case Ok(value: final options?)) {
      names = namesOf(options.value);
    }
    final items = libraryShelf(
      saved.value,
      sort,
      ordering: shelf is LibraryOrdering ? shelf : null,
      names: names,
    );
    return Ok([
      for (final item in items) (item: item, readAt: saved.fetchedAt),
    ]);
  }
}
