library;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../adapters/seasons.dart';
import 'seerr_source.dart';

typedef SeasonsKey = ({SeerrSource source, int tmdbId, bool is4k});

final seasonsProvider = FutureProvider.autoDispose
    .family<Result<SeasonChoices, ServiceFailure>, SeasonsKey>(
      (ref, key) => key.source.guard(
        () => key.source.seasons.seasons(key.tmdbId, is4k: key.is4k),
      ),
    );

typedef SeasonEpisodesKey = ({SeerrSource source, int tmdbId, int number});

final seasonEpisodesProvider = FutureProvider.autoDispose
    .family<Result<SeasonEpisodes, ServiceFailure>, SeasonEpisodesKey>(
      (ref, key) => key.source.guard(
        () => key.source.seasons.episodes(key.tmdbId, key.number),
      ),
    );
