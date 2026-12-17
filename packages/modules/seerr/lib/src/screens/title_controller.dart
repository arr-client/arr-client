library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ui/ui.dart';

import '../adapters/extras.dart';
import '../adapters/facts.dart';
import '../adapters/standing.dart';
import 'seerr_source.dart';
import 'title_news.dart';

typedef TitleKey = (SeerrSource, DiscoveryRef);

final class TitlePage {
  const TitlePage({
    required this.title,
    required this.standing,
    this.extras = const TitleExtras(),
    this.facts = const TitleFacts(),
    this.user,
    this.userFailure,
  });

  final DiscoveryTitle title;

  final TitleStanding standing;

  final TitleExtras extras;

  final TitleFacts facts;

  final SessionUser? user;

  final ServiceFailure? userFailure;
}

final titleProvider = NotifierProvider.autoDispose
    .family<TitleController, ViewState<TitlePage>, TitleKey>(
      TitleController.new,
    );

final class TitleController extends Notifier<ViewState<TitlePage>> {
  TitleController(this.key);

  final TitleKey key;

  DateTime _fetchedAt = DateTime.now();
  Future<void>? _loading;

  var _load = 0;

  @override
  ViewState<TitlePage> build() {
    ref.listen(titleChangesProvider(key), (_, _) => unawaited(reload()));
    Future.microtask(refresh);
    return const ViewLoading();
  }

  Future<void> refresh() => _loading ?? reload();

  Future<void> reload() {
    if (!ref.mounted) return Future.value();
    switch (state) {
      case ViewData(:final value):
        state = ViewData(value, staleness: Staleness(fetchedAt: _fetchedAt));
      case ViewError():
        state = const ViewLoading();
      case ViewLoading():
        break;
    }
    final load = ++_load;
    return _loading = _fetch(load).whenComplete(() {
      if (load == _load) _loading = null;
    });
  }

  Future<void> _fetch(int load) async {
    final (source, title) = key;
    final (detail, session) = await (
      source.guard(() => source.titles.detailWithStanding(title)),
      source.guard(source.requests.session),
    ).wait;
    if (!ref.mounted || load != _load) return;
    switch (detail) {
      case Ok(:final value):
        _fetchedAt = DateTime.now();
        state = ViewData(
          TitlePage(
            title: value.title,
            standing: value.standing,
            extras: value.extras,
            facts: value.facts,
            user: switch (session) {
              Ok(:final value) => value,
              Err() => null,
            },
            userFailure: switch (session) {
              Ok() => null,
              Err(:final error) => error,
            },
          ),
        );
        ref.read(readTitleProvider(source).notifier).publish(value.title);
      case Err(error: NotFound()):
        state = const ViewError(NotFound());
      case Err(:final error):
        state = switch (state) {
          ViewData(:final value) => ViewData(
            value,
            staleness: Staleness(fetchedAt: _fetchedAt, failure: error),
          ),
          ViewLoading() || ViewError() => ViewError(error),
        };
    }
  }
}
