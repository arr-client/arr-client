library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ui/ui.dart';

import '../seerr_source.dart';
import 'manage_changes.dart';

final listClockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

const listPollInterval = Duration(seconds: 30);

const listPollMaxInterval = Duration(minutes: 5);

@immutable
final class Listing<T> {
  const Listing({
    this.readAt,
    this.user,
    this.userFailure,
    this.permitted = true,
    this.items = const [],
    this.pages = 0,
    this.hasMore = false,
    this.loadingMore = false,
    this.moreFailure,
    this.titles = const {},
    this.unread = const {},
  });

  final DateTime? readAt;

  final SessionUser? user;

  final ServiceFailure? userFailure;

  final bool permitted;

  final List<T> items;

  final int pages;

  final bool hasMore;

  final bool loadingMore;

  final ServiceFailure? moreFailure;

  final Map<DiscoveryRef, DiscoveryTitle> titles;

  final Set<DiscoveryRef> unread;

  Listing<T> firstOf(bool Function(T item) wanted) {
    final at = items.indexWhere(wanted);
    if (at <= 0) return this;
    return _with(
      items: List.unmodifiable([
        items[at],
        ...items.take(at),
        ...items.skip(at + 1),
      ]),
      loadingMore: loadingMore,
      moreFailure: moreFailure,
    );
  }

  Listing<T> _with({
    List<T>? items,
    int? pages,
    bool? hasMore,
    required bool loadingMore,
    required ServiceFailure? moreFailure,
    Map<DiscoveryRef, DiscoveryTitle>? titles,
    Set<DiscoveryRef>? unread,
    DateTime? readAt,
  }) => Listing(
    readAt: readAt ?? this.readAt,
    user: user,
    userFailure: userFailure,
    permitted: permitted,
    items: items ?? this.items,
    pages: pages ?? this.pages,
    hasMore: hasMore ?? this.hasMore,
    loadingMore: loadingMore,
    moreFailure: moreFailure,
    titles: titles ?? this.titles,
    unread: unread ?? this.unread,
  );
}

abstract class ListingController<T> extends Notifier<ViewState<Listing<T>>> {
  ListingController(this.source);

  final SeerrSource source;

  SeerrList get list;

  ServiceResult<ResultPage<T>> fetch(int number);

  int identify(T item);

  bool? mayList(SessionUser? user) => true;

  DiscoveryRef? titleOf(T item) => null;

  @protected
  SessionUser? sessionUser;

  @protected
  void sessionRead(SessionUser? user) {}

  DateTime _fetchedAt = DateTime.now();
  var _reads = 0;
  final _titles = <DiscoveryRef, DiscoveryTitle>{};
  final _reading = <DiscoveryRef>{};
  final _waiting = <DiscoveryRef>[];
  final _unread = <DiscoveryRef>{};
  final _wanters = <DiscoveryRef, Set<Object>>{};
  var _active = 0;

  static const titleReadLimit = 4;

  @override
  ViewState<Listing<T>> build() {
    ref.listen(
      listChangesProvider((source, list)),
      (_, _) => unawaited(reload()),
    );
    unawaited(Future.microtask(() => _read(1)));
    return const ViewLoading();
  }

  Future<bool>? _polling;

  Future<bool> poll() {
    final running = _polling;
    if (running != null) return running;
    final current = state;
    if (!ref.mounted ||
        current is! ViewData<Listing<T>> ||
        current.value.loadingMore) {
      return Future.value(true);
    }
    final upTo = current.value.pages > 1 ? current.value.pages : 1;
    final flight = _read(upTo);
    _polling = flight;
    return flight.whenComplete(() {
      if (identical(_polling, flight)) _polling = null;
    });
  }

  Future<void> refresh() async {
    final running = _polling;
    if (running != null) {
      await running;
      return;
    }
    await reload();
  }

  Future<void> reload() async {
    if (!ref.mounted) return;
    _unread.clear();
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
    await _read(upTo);
  }

  Future<void> restart() async {
    if (!ref.mounted) return;
    _unread.clear();
    state = const ViewLoading();
    await _read(1);
  }

  Future<bool> _read(int upTo) async {
    if (!ref.mounted) return true;
    final number = ++_reads;
    final session = await source.guard(source.requests.session);
    if (!ref.mounted || number != _reads) return true;
    final user = switch (session) {
      Ok(:final value) => value,
      Err() => null,
    };
    final userFailure = switch (session) {
      Ok() => null,
      Err(:final error) => error,
    };
    sessionUser = user;
    sessionRead(user);
    final permitted = mayList(user);
    if (permitted == null) {
      _fail(userFailure!);
      return false;
    }
    var read = Listing<T>(
      user: user,
      userFailure: userFailure,
      permitted: permitted,
      hasMore: permitted,
    );
    while (read.hasMore && read.pages < upTo) {
      final answer = await fetch(read.pages + 1);
      if (!ref.mounted || number != _reads) return true;
      switch (answer) {
        case Ok(:final value):
          read = _add(read, value);
        case Err(:final error):
          _fail(error);
          return false;
      }
    }
    _fetchedAt = ref.read(listClockProvider)();
    state = ViewData(
      _named(
        read._with(loadingMore: false, moreFailure: null, readAt: _fetchedAt),
      ),
    );
    _readTitles(read.items);
    return true;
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
      hasMore: page.hasMore && fresh.isNotEmpty,
      loadingMore: false,
      moreFailure: null,
    );
  }

  Listing<T> _named(Listing<T> listing) => listing._with(
    loadingMore: listing.loadingMore,
    moreFailure: listing.moreFailure,
    titles: Map.unmodifiable(_titles),
    unread: Set.unmodifiable(_unread),
  );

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

  void wantTitle(DiscoveryRef wanted, Object owner) {
    if (_titles.containsKey(wanted) || _unread.contains(wanted)) return;
    _wanters.putIfAbsent(wanted, () => {}).add(owner);
    if (!_reading.add(wanted)) return;
    _waiting.add(wanted);
    scheduleMicrotask(_readWaiting);
  }

  void unwantTitle(DiscoveryRef wanted, Object owner) {
    if (!ref.mounted) return;
    final owners = _wanters[wanted];
    if (owners == null) return;
    owners.remove(owner);
    if (owners.isNotEmpty) return;
    _wanters.remove(wanted);
    if (_waiting.remove(wanted)) _reading.remove(wanted);
  }

  void _readWaiting() {
    if (!ref.mounted) return;
    while (_active < titleReadLimit && _waiting.isNotEmpty) {
      _active++;
      unawaited(
        _readTitle(_waiting.removeAt(0)).whenComplete(() {
          _active--;
          _readWaiting();
        }),
      );
    }
  }

  Future<void> _readTitle(DiscoveryRef wanted) async {
    final answer = await source.guard(() => source.discovery.detail(wanted));
    if (!ref.mounted) return;
    _reading.remove(wanted);
    _wanters.remove(wanted);
    switch (answer) {
      case Ok(:final value):
        _titles[wanted] = value;
      case Err():
        _unread.add(wanted);
    }
    if (state case ViewData(value: final listing, :final staleness)) {
      state = ViewData(_named(listing), staleness: staleness);
    }
  }
}
