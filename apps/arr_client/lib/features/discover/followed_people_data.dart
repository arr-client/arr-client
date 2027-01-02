library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import 'discover_rails_data.dart';
import 'hidden_titles_data.dart';

const followedRailCap = 20;

final class FollowedState {
  const FollowedState({this.people = const [], this.read = false});

  final List<FollowedPerson> people;

  final bool read;

  bool contains(int id) => isFollowed(people, id);
}

final followedPeopleProvider =
    NotifierProvider.autoDispose<FollowedPeopleNotifier, FollowedState>(
      FollowedPeopleNotifier.new,
    );

class FollowedPeopleNotifier extends Notifier<FollowedState> {
  FollowedPeopleScope? _scope;

  @override
  FollowedState build() {
    final profile = ref.watch(
      scopeProvider.select((scope) => scope?.profileId),
    );
    if (profile == null) {
      _scope = null;
      return const FollowedState();
    }
    final scope = ref
        .read(appServicesProvider)
        .preferences
        .followedPeopleScope(profile);
    _scope = scope;
    final changes = scope.changes().listen((people) {
      if (ref.mounted && _scope == scope) {
        state = FollowedState(people: people, read: true);
      }
    });
    ref.onDispose(() => unawaited(changes.cancel()));
    unawaited(_load(scope));
    return const FollowedState();
  }

  Future<void> _load(FollowedPeopleScope scope) async {
    try {
      final people = await scope.read();
      if (!ref.mounted || _scope != scope) return;
      state = FollowedState(people: people, read: true);
    } on Object catch (error) {
      ref
          .read(appServicesProvider)
          .log
          .log(
            LogLevel.warning,
            'The followed people were not read (${error.runtimeType})',
          );
    }
  }

  Future<bool> unfollow(FollowedPerson person) async {
    final scope = _scope;
    if (scope == null) return false;
    try {
      final people = await scope.remove(person.id);
      if (!ref.mounted || _scope != scope) return false;
      state = FollowedState(people: people, read: true);
      return true;
    } on Object {
      return false;
    }
  }
}

typedef FollowedCreditsKey = (String instanceId, int personId);

final followedCreditsProvider = FutureProvider.autoDispose
    .family<List<DiscoveryTitle>?, FollowedCreditsKey>((ref, key) async {
      ref.watch(discoverReloadProvider);
      final Object? reader = ref
          .read(scopeProvider)
          ?.instance(key.$1)
          ?.capability(CapabilityKind.discovery);
      if (reader is! PersonCreditsRead) return null;
      try {
        final answer = await reader.creditsOf(key.$2);
        return switch (answer) {
          Ok(:final value) => value,
          Err() => null,
        };
      } on Object {
        return null;
      }
    });

final followedCreditsShownProvider = Provider.autoDispose
    .family<List<DiscoveryTitle>?, FollowedCreditsKey>((ref, key) {
      final titles = ref.watch(followedCreditsProvider(key)).value;
      if (titles == null) return null;
      return withoutHidden(
        titles,
        ref.watch(hiddenTitlesProvider.select((state) => state.titles)),
      );
    });

final class FollowedPick {
  const FollowedPick(this.title, this.people);

  final DiscoveryTitle title;

  final List<FollowedPerson> people;
}

bool releasesAfter(DiscoveryTitle title, DateTime now) {
  final date = title.releaseDate;
  if (date == null) return false;
  return DateTime(
    date.year,
    date.month,
    date.day,
  ).isAfter(DateTime(now.year, now.month, now.day));
}

List<FollowedPick> followedPicks(
  List<(FollowedPerson, List<DiscoveryTitle>)> reads, {
  required DateTime now,
  int cap = followedRailCap,
}) {
  final byTitle = <(DiscoveryMediaType, int), FollowedPick>{};
  for (final (person, titles) in reads) {
    for (final title in titles) {
      if (title.releaseDate == null) continue;
      final key = (title.mediaType, title.tmdbId);
      final held = byTitle[key];
      if (held == null) {
        byTitle[key] = FollowedPick(title, [person]);
      } else if (!held.people.any((other) => other.id == person.id)) {
        byTitle[key] = FollowedPick(held.title, [...held.people, person]);
      }
    }
  }
  final indexed = byTitle.values.toList().indexed.toList();
  indexed.sort((a, b) {
    final left = a.$2.title;
    final right = b.$2.title;
    final leftSoon = releasesAfter(left, now);
    final rightSoon = releasesAfter(right, now);
    if (leftSoon != rightSoon) return leftSoon ? -1 : 1;
    final order = leftSoon
        ? left.releaseDate!.compareTo(right.releaseDate!)
        : right.releaseDate!.compareTo(left.releaseDate!);
    return order != 0 ? order : a.$1.compareTo(b.$1);
  });
  return [for (final (_, pick) in indexed.take(cap)) pick];
}
