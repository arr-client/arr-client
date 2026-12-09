library;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ui/ui.dart';

import '../models/series_record.dart';
import 'cached_item_controller.dart';
import 'readarr_sources.dart';

typedef ItemKey = (ReadarrSources, ItemRef);

final authorProvider = NotifierProvider.autoDispose
    .family<AuthorController, ViewState<Author>, ItemKey>(AuthorController.new);

final booksProvider = NotifierProvider.autoDispose
    .family<BooksController, ViewState<List<Book>>, ItemKey>(
      BooksController.new,
    );

final bookProvider = NotifierProvider.autoDispose
    .family<BookController, ViewState<Book>, ItemKey>(BookController.new);

final filesProvider = NotifierProvider.autoDispose
    .family<FilesController, ViewState<List<MediaFile>>, ItemKey>(
      FilesController.new,
    );

final openBooksProvider = Provider.family<Set<ItemRef>, ReadarrSources>(
  (ref, sources) => {},
);

final optionsProvider = StreamProvider.autoDispose
    .family<List<ServerOption>, ReadarrSources>((ref, sources) async* {
      final saved = switch (await sources.library.cachedOptions()) {
        Ok(value: Cached(:final value)) => value,
        _ => null,
      };
      if (saved != null) yield saved;
      switch (await sources.library.options()) {
        case Ok(:final value):
          yield value;
        case Err():
          if (saved == null) yield const [];
      }
    });

final renamingProvider = FutureProvider.autoDispose
    .family<Result<void, ServiceFailure>, ReadarrSources>(
      (ref, sources) => sources.files.renamingAllowed(),
    );

final seriesProvider = FutureProvider.autoDispose
    .family<Result<List<AuthorSeries>, ServiceFailure>, ItemKey>(
      (ref, key) => key.$1.series(key.$2),
    );

final historyProvider = FutureProvider.autoDispose
    .family<Result<ResultPage<HistoryEvent>, ServiceFailure>, ItemKey>(
      (ref, key) => key.$1.history(key.$2),
    );

Result<T, ServiceFailure> _item<T extends LibraryItem>(
  Result<LibraryItem, ServiceFailure> result,
) => switch (result) {
  Ok(value: final T item) => Ok(item),
  Ok() => const Err(MalformedResponse()),
  Err(:final error) => Err(error),
};

ServiceResult<Cached<T>?> _cachedItem<T extends LibraryItem>(
  ItemKey key,
) async => switch (await key.$1.library.cachedItem(key.$2)) {
  Ok(value: Cached(value: final T item, :final fetchedAt)) => Ok(
    Cached(item, fetchedAt: fetchedAt),
  ),
  Ok() => const Ok(null),
  Err(:final error) => Err(error),
};

final class AuthorController extends CachedItemController<Author> {
  AuthorController(this.key);

  final ItemKey key;

  @override
  ServiceResult<Cached<Author>?> readCached() => _cachedItem(key);

  @override
  ServiceResult<Author> fetch() async =>
      _item(await key.$1.library.item(key.$2));

  @override
  Stream<ItemRef> get removals => key.$1.removals;

  @override
  ViewState<Author>? without(ViewState<Author> shown, ItemRef gone) =>
      gone == key.$2 ? const ViewError(NotFound()) : null;
}

final class BooksController extends CachedItemController<List<Book>> {
  BooksController(this.key);

  final ItemKey key;

  @override
  ServiceResult<Cached<List<Book>>?> readCached() async =>
      switch (await key.$1.library.cachedChildren(key.$2)) {
        Ok(value: Cached(:final value, :final fetchedAt)) => Ok(
          Cached(value.whereType<Book>().toList(), fetchedAt: fetchedAt),
        ),
        Ok() => const Ok(null),
        Err(:final error) => Err(error),
      };

  @override
  ServiceResult<List<Book>> fetch() async =>
      switch (await key.$1.library.children(key.$2)) {
        Ok(:final value) => Ok(value.whereType<Book>().toList()),
        Err(:final error) => Err(error),
      };

  @override
  Stream<ItemRef> get removals => key.$1.removals;

  @override
  ViewState<List<Book>>? without(ViewState<List<Book>> shown, ItemRef gone) {
    if (gone == key.$2) return const ViewError(NotFound());
    if (shown case ViewData(:final value, :final staleness)
        when value.any((book) => book.ref == gone)) {
      return ViewData([
        for (final book in value)
          if (book.ref != gone) book,
      ], staleness: staleness);
    }
    return null;
  }
}

final class BookController extends CachedItemController<Book> {
  BookController(this.key);

  final ItemKey key;

  @override
  ViewState<Book> build() {
    final open = ref.read(openBooksProvider(key.$1))..add(key.$2);
    ref.onDispose(() => open.remove(key.$2));
    return super.build();
  }

  @override
  ServiceResult<Cached<Book>?> readCached() => _cachedItem(key);

  @override
  ServiceResult<Book> fetch() async => _item(await key.$1.library.item(key.$2));

  @override
  Stream<ItemRef> get removals => key.$1.removals;

  @override
  ViewState<Book>? without(ViewState<Book> shown, ItemRef gone) {
    final author = shown is ViewData<Book> ? shown.value.parent : null;
    return gone == key.$2 || gone == author
        ? const ViewError(NotFound())
        : null;
  }
}

final class FilesController extends CachedItemController<List<MediaFile>> {
  FilesController(this.key);

  final ItemKey key;

  @override
  ServiceResult<Cached<List<MediaFile>>?> readCached() async => const Ok(null);

  @override
  ServiceResult<List<MediaFile>> fetch() => key.$1.library.files(key.$2);

  @override
  Stream<ItemRef> get removals => key.$1.removals;

  @override
  ViewState<List<MediaFile>>? without(
    ViewState<List<MediaFile>> shown,
    ItemRef gone,
  ) => gone == key.$2 ? const ViewError(NotFound()) : null;
}
