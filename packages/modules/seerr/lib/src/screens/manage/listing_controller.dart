/// A list of requests or issues, with who is looking at it.
library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ui/ui.dart';

import '../seerr_source.dart';
import 'manage_changes.dart';

/// What was read of a list.
@immutable
final class Listing<T> {
  /// Creates a [Listing].
  const Listing({
    this.user,
    this.userFailure,
    this.permitted = true,
    this.items = const [],
    this.pages = 0,
    this.hasMore = false,
    this.loadingMore = false,
    this.moreFailure,
    this.titles = const {},
  });

  /// What the user may do; null if it could not be read, and then nothing is
  /// offered.
  final SessionUser? user;

  /// Why [user] is null.
  final ServiceFailure? userFailure;

  /// Whether the user may see the list at all. If not, it was not read.
  final bool permitted;

  /// In the server's order.
  final List<T> items;

  /// How many pages [items] are.
  final int pages;

  /// Whether the server has more.
  final bool hasMore;

  /// Whether the next page is being read.
  final bool loadingMore;

  /// Why the next page could not be read.
  final ServiceFailure? moreFailure;

  /// The titles read for [items], where the items themselves name none.
  final Map<DiscoveryRef, DiscoveryTitle> titles;

  /// This list with what is given changed.
  Listing<T> _with({
    List<T>? items,
    int? pages,
    bool? hasMore,
    required bool loadingMore,
    required ServiceFailure? moreFailure,
    Map<DiscoveryRef, DiscoveryTitle>? titles,
  }) => Listing(
    user: user,
    userFailure: userFailure,
    permitted: permitted,
    items: items ?? this.items,
    pages: pages ?? this.pages,
    hasMore: hasMore ?? this.hasMore,
    loadingMore: loadingMore,
    moreFailure: moreFailure,
    titles: titles ?? this.titles,
  );
}

/// Reads a list a page at a time, as the user asks for more, and again after
/// each change sent. What was read stays, with its age, while it is read again
/// and if that fails. Only the newest read is believed.
abstract class ListingController<T> extends Notifier<ViewState<Listing<T>>> {
  /// For [source].
  ListingController(this.source);

  /// Whose list.
  final SeerrSource source;

  /// Which list.
  SeerrList get list;

  /// Asks for page [number], from 1.
  ServiceResult<ResultPage<T>> fetch(int number);

  /// What makes an item the same one: a list can change between pages, which
  /// then repeat items.
  int identify(T item);

  /// Whether the list is read for [user], who is null if unknown. Null where
  /// that cannot be said without knowing the user.
  bool? mayList(SessionUser? user) => true;

  /// The title that [item] needs read to be named, if it needs one.
  DiscoveryRef? titleOf(T item) => null;

  DateTime _fetchedAt = DateTime.now();
  var _reads = 0;
  final _titles = <DiscoveryRef, DiscoveryTitle>{};
  final _reading = <DiscoveryRef>{};

  @override
  ViewState<Listing<T>> build() {
    ref.listen(
      listChangesProvider((source, list)),
      (_, _) => unawaited(reload()),
    );
    // Not at once: there is no state to change until this returns.
    unawaited(Future.microtask(() => _read(1)));
    return const ViewLoading();
  }

  /// Reads again the pages already read.
  Future<void> reload() {
    if (!ref.mounted) return Future.value();
    var upTo = 1;
    switch (state) {
      case ViewData(:final value):
        if (value.pages > upTo) upTo = value.pages;
        state = ViewData(
          value._with(loadingMore: false, moreFailure: null),
          staleness: Staleness(fetchedAt: _fetchedAt),
        );
      case ViewError():
        state = const ViewLoading();
      case ViewLoading():
        break;
    }
    return _read(upTo);
  }

  Future<void> _read(int upTo) async {
    if (!ref.mounted) return;
    final number = ++_reads;
    final session = await source.guard(source.requests.session);
    if (!ref.mounted || number != _reads) return;
    final user = switch (session) {
      Ok(:final value) => value,
      Err() => null,
    };
    final userFailure = switch (session) {
      Ok() => null,
      Err(:final error) => error,
    };
    final permitted = mayList(user);
    if (permitted == null) {
      _fail(userFailure!);
      return;
    }
    var read = Listing<T>(
      user: user,
      userFailure: userFailure,
      permitted: permitted,
      hasMore: permitted,
    );
    while (read.hasMore && read.pages < upTo) {
      final answer = await fetch(read.pages + 1);
      if (!ref.mounted || number != _reads) return;
      switch (answer) {
        case Ok(:final value):
          read = _add(read, value);
        case Err(:final error):
          _fail(error);
          return;
      }
    }
    _fetchedAt = DateTime.now();
    state = ViewData(_named(read));
    _readTitles(read.items);
  }

  void _fail(ServiceFailure failure) {
    state = switch (state) {
      ViewData(:final value) => ViewData(
        value,
        staleness: Staleness(fetchedAt: _fetchedAt, failure: failure),
      ),
      ViewLoading() || ViewError() => ViewError(failure),
    };
  }

  /// Reads the next page.
  Future<void> loadMore() async {
    final current = state;
    if (current is! ViewData<Listing<T>> || current.staleness != null) return;
    final before = current.value;
    if (before.loadingMore || !before.hasMore) return;
    final number = ++_reads;
    state = ViewData(before._with(loadingMore: true, moreFailure: null));
    final answer = await fetch(before.pages + 1);
    if (!ref.mounted || number != _reads) return;
    final read = switch (answer) {
      Ok(:final value) => _add(before, value),
      Err(:final error) => before._with(loadingMore: false, moreFailure: error),
    };
    state = ViewData(_named(read));
    _readTitles(read.items);
  }

  Listing<T> _add(Listing<T> read, ResultPage<T> page) {
    final known = {for (final item in read.items) identify(item)};
    final fresh = [
      for (final item in page.items)
        if (known.add(identify(item))) item,
    ];
    return read._with(
      items: List.unmodifiable([...read.items, ...fresh]),
      pages: read.pages + 1,
      // A page with nothing new ends the reading whatever the server says.
      hasMore: page.hasMore && fresh.isNotEmpty,
      loadingMore: false,
      moreFailure: null,
    );
  }

  // [listing] with the titles known by now.
  Listing<T> _named(Listing<T> listing) => listing._with(
    loadingMore: listing.loadingMore,
    moreFailure: listing.moreFailure,
    titles: Map.unmodifiable(_titles),
  );

  // Reads the titles that are not known yet, each once. The list does not wait
  // for them, and one that fails is asked for again with the next read.
  void _readTitles(List<T> items) {
    for (final item in items) {
      final wanted = titleOf(item);
      if (wanted != null &&
          !_titles.containsKey(wanted) &&
          _reading.add(wanted)) {
        unawaited(_readTitle(wanted));
      }
    }
  }

  Future<void> _readTitle(DiscoveryRef wanted) async {
    final answer = await source.guard(() => source.discovery.detail(wanted));
    if (!ref.mounted) return;
    _reading.remove(wanted);
    if (answer case Ok(:final value)) {
      _titles[wanted] = value;
      if (state case ViewData(value: final listing, :final staleness)) {
        state = ViewData(_named(listing), staleness: staleness);
      }
    }
  }
}
