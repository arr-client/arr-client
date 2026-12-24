library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ui/ui.dart';

import '../../app/providers.dart';

typedef BookShelfState = ViewState<List<Book>>;

LibraryProvider? bookShelfOf(ProfileScope? scope, String instanceId) {
  final library = scope
      ?.instance(instanceId)
      ?.capability(CapabilityKind.library);
  if (library is LibraryShelves) return library.shelf;
  return null;
}

final bookShelfProvider = NotifierProvider.autoDispose
    .family<BookShelfController, BookShelfState, String>(
      BookShelfController.new,
    );

class BookShelfController extends Notifier<BookShelfState> {
  BookShelfController(this.instanceId);

  final String instanceId;

  var _load = 0;

  DateTime? _fetchedAt;

  @override
  BookShelfState build() {
    _load = 0;
    _fetchedAt = null;
    scheduleMicrotask(() {
      if (ref.mounted) unawaited(_first());
    });
    return const ViewLoading();
  }

  LibraryProvider? get _shelf =>
      bookShelfOf(ref.read(scopeProvider), instanceId);

  Future<void> _first() async {
    final load = ++_load;
    final shelf = _shelf;
    if (shelf == null) {
      state = const ViewError(NotFound());
      return;
    }
    try {
      final cached = await shelf.cachedList();
      if (!ref.mounted || load != _load) return;
      if (cached case Ok(value: final saved?)) {
        _fetchedAt = saved.fetchedAt;
        state = ViewData(
          _books(saved.value),
          staleness: Staleness(fetchedAt: saved.fetchedAt),
        );
      }
    } on Object {
      if (!ref.mounted || load != _load) return;
    }
    await _fetch(load, shelf);
  }

  Future<void> reload() async {
    if (!ref.mounted) return;
    final load = ++_load;
    final shelf = _shelf;
    if (shelf == null) {
      state = const ViewError(NotFound());
      return;
    }
    switch (state) {
      case ViewError():
        state = const ViewLoading();
      case ViewData(:final value, staleness: Staleness()):
        state = ViewData(
          value,
          staleness: Staleness(fetchedAt: _fetchedAt ?? DateTime.now()),
        );
      case ViewData() || ViewLoading():
        break;
    }
    await _fetch(load, shelf);
  }

  Future<void> _fetch(int load, LibraryProvider shelf) async {
    final Result<List<LibraryItem>, ServiceFailure> result;
    try {
      result = await shelf.list();
    } on Object {
      if (ref.mounted && load == _load) _failed(const MalformedResponse());
      return;
    }
    if (!ref.mounted || load != _load) return;
    switch (result) {
      case Ok(:final value):
        _fetchedAt = DateTime.now().toUtc();
        state = ViewData(_books(value));
      case Err(:final error):
        _failed(error);
    }
  }

  void _failed(ServiceFailure failure) {
    state = switch (state) {
      ViewData(:final value) => ViewData(
        value,
        staleness: Staleness(
          fetchedAt: _fetchedAt ?? DateTime.now().toUtc(),
          failure: failure,
        ),
      ),
      _ => ViewError(failure),
    };
  }

  List<Book> _books(List<LibraryItem> items) => [
    for (final item in items)
      if (item is Book) item,
  ];
}

final class SeriesRequest {
  const SeriesRequest(this.instanceId, this.authors);

  final String instanceId;

  final List<ItemRef> authors;

  @override
  bool operator ==(Object other) =>
      other is SeriesRequest &&
      other.instanceId == instanceId &&
      other.authors.length == authors.length &&
      [for (var i = 0; i < authors.length; i++) authors[i] == other.authors[i]]
          .every((same) => same);

  @override
  int get hashCode => Object.hash(instanceId, Object.hashAll(authors));
}

final class SeriesReads {
  const SeriesReads({required this.read, required this.failed});

  final List<List<BookSeries>> read;

  final int failed;
}

final bookSeriesReadProvider = FutureProvider.autoDispose
    .family<SeriesReads, SeriesRequest>((ref, request) async {
      final library = ref
          .watch(scopeProvider)
          ?.instance(request.instanceId)
          ?.capability(CapabilityKind.library);
      if (library is! AuthorSeriesEntry) {
        return SeriesReads(read: const [], failed: request.authors.length);
      }
      final answers = await Future.wait([
        for (final author in request.authors) _readSeries(library, author),
      ]);
      return SeriesReads(
        read: [for (final answer in answers) ?answer],
        failed: answers.where((answer) => answer == null).length,
      );
    });

Future<List<BookSeries>?> _readSeries(
  AuthorSeriesEntry library,
  ItemRef author,
) async {
  try {
    return switch (await library.seriesOfAuthor(author)) {
      Ok(:final value) => value,
      Err() => null,
    };
  } on Object {
    return null;
  }
}
