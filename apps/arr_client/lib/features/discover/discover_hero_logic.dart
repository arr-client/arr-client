library;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'discover_rails_data.dart';

const discoverHeroPool = 5;

typedef HeroKey = (DiscoveryMediaType mediaType, int tmdbId);

HeroKey heroKeyOf(DiscoveryTitle title) => (title.mediaType, title.tmdbId);

enum HeroAsk { request, open, requested }

class DiscoverHeroStep extends Notifier<int> {
  @override
  int build() => 0;

  void next() => state++;
}

final discoverHeroStepProvider = NotifierProvider<DiscoverHeroStep, int>(
  DiscoverHeroStep.new,
);

bool heroEligible(DiscoveryTitle title) =>
    title.backdrop != null &&
    standingOf(title) == null &&
    title.availability != Availability.blocklisted &&
    title.availability != Availability.deleted &&
    !title.hasActiveRequest;

List<DiscoveryTitle> heroCandidates(List<DiscoveryTitle> titles) => [
  for (final title in titles)
    if (heroEligible(title)) title,
].take(discoverHeroPool).toList();

DiscoveryTitle? heroPick(
  List<DiscoveryTitle> titles, {
  required DateTime now,
  required int step,
}) {
  final candidates = heroCandidates(titles);
  if (candidates.isEmpty) return null;
  return candidates[(tonightSeed(now) + step) % candidates.length];
}

DiscoveryTitle? heroTitle(
  List<DiscoveryTitle> titles, {
  required HeroKey? kept,
  required DateTime now,
  required int step,
}) {
  if (kept != null) {
    for (final title in titles) {
      if (heroKeyOf(title) == kept && title.backdrop != null) return title;
    }
  }
  return heroPick(titles, now: now, step: step);
}

HeroAsk heroAsk(
  DiscoveryTitle title, {
  required bool canRequest,
  required bool stale,
}) {
  final standing = standingOf(title);
  if (standing == TitleStanding.requested) return HeroAsk.requested;
  if (standing != null) return HeroAsk.open;
  return canRequest && !stale ? HeroAsk.request : HeroAsk.open;
}

bool heroHolds(DiscoveryTitle title) =>
    standingOf(title) == TitleStanding.available;
