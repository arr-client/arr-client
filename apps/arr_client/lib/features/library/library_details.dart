library;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import '../home/dashboard/dashboard_logic.dart' show percentOf;
import 'library_downloads.dart' show MovieDownload;
import 'library_tiles.dart';
import 'state_appearance.dart';

final class DetailLine {
  const DetailLine({
    required this.detail,
    required this.icon,
    required this.text,
    required this.spoken,
  });

  final LibraryDetail detail;
  final IconData icon;
  final String text;
  final String? spoken;
}

enum ReleaseKind { inCinemas, digital, physical }

final class NextRelease {
  const NextRelease(this.kind, this.date);

  final ReleaseKind kind;
  final DateTime date;
}

DateTime _localDay(DateTime at) {
  final local = at.toLocal();
  return DateTime(local.year, local.month, local.day);
}

DateTime _calendarDay(DateTime releaseDate) {
  final utc = releaseDate.toUtc();
  return DateTime(utc.year, utc.month, utc.day);
}

bool _notPast(DateTime day, DateTime now) => !day.isBefore(_localDay(now));

List<(ReleaseKind, DateTime)> movieReleaseDays(Movie movie) => [
  for (final (kind, date) in [
    (ReleaseKind.inCinemas, movie.inCinemas),
    (ReleaseKind.digital, movie.digitalRelease),
    (ReleaseKind.physical, movie.physicalRelease),
  ])
    if (date != null) (kind, _calendarDay(date)),
];

NextRelease? nextRelease(Movie movie, DateTime now) {
  NextRelease? best;
  for (final (kind, day) in movieReleaseDays(movie)) {
    if (!_notPast(day, now)) continue;
    if (best == null || day.isBefore(best.date)) {
      best = NextRelease(kind, day);
    }
  }
  return best;
}

DateTime? nextEpisode(Series series, DateTime now) {
  final at = series.nextAiring;
  return at != null && _notPast(_localDay(at), now) ? at : null;
}

DetailLine? nextLine(
  BuildContext context,
  LibraryItem item,
  LibraryDetail detail,
  DateTime now,
) {
  final strings = AppLocalizations.of(context);
  String text(DateTime at) =>
      formatCompactWhen(context, at, now: now, withTime: false);
  DetailLine line(IconData icon, String shown, String spoken) =>
      DetailLine(detail: detail, icon: icon, text: shown, spoken: spoken);
  switch (item) {
    case final Movie movie when movie.state == ItemState.unreleased:
      final release = nextRelease(movie, now);
      if (release == null) {
        return movieReleaseDays(movie).isEmpty
            ? line(
                Icons.event_busy_outlined,
                strings.libraryNextNoDate,
                strings.libraryNextNoDate,
              )
            : null;
      }
      final shown = text(release.date);
      final spoken = formatDay(context, release.date);
      final (icon, build) = switch (release.kind) {
        ReleaseKind.inCinemas => (
          Icons.theaters_outlined,
          strings.libraryNextInCinemas,
        ),
        ReleaseKind.digital => (
          Icons.cloud_outlined,
          strings.libraryNextDigital,
        ),
        ReleaseKind.physical => (
          Icons.album_outlined,
          strings.libraryNextPhysical,
        ),
      };
      return line(icon, build(shown), build(spoken));
    case final Series series
        when series.status == SeriesStatus.continuing ||
            series.status == SeriesStatus.upcoming:
      final status = series.status;
      final at = nextEpisode(series, now);
      if (at != null) {
        return line(
          Icons.event_outlined,
          strings.libraryNextEpisode(text(at)),
          strings.libraryNextEpisode(formatDay(context, at)),
        );
      }
      return status == SeriesStatus.continuing
          ? line(
              Icons.event_busy_outlined,
              strings.libraryNextNoEpisode,
              strings.libraryNextNoEpisode,
            )
          : null;
    default:
      return null;
  }
}

List<DetailLine> detailLines(
  BuildContext context,
  LibraryItem item,
  LibraryDisplay display,
  LibraryNames names, {
  required Iterable<LibraryDetail> among,
  DateTime? now,
}) {
  final strings = AppLocalizations.of(context);
  final clock = now ?? DateTime.now();
  final series = item is Series ? item : null;
  final movie = item is Movie ? item : null;
  String short(DateTime at) => formatShortDay(context, at);
  final lines = <DetailLine>[];
  for (final detail in among) {
    if (!display.shows(detail)) continue;
    final line = switch (detail) {
      LibraryDetail.monitored => () {
        final text = item.monitored
            ? strings.libraryFactMonitored
            : strings.libraryFactUnmonitored;
        return DetailLine(
          detail: detail,
          icon: item.monitored ? Icons.bookmark : Icons.bookmark_border,
          text: text,
          spoken: text,
        );
      }(),
      LibraryDetail.next => nextLine(context, item, detail, clock),
      LibraryDetail.network => switch (series?.network) {
        final network? when network.isNotEmpty => DetailLine(
          detail: detail,
          icon: Icons.tv,
          text: network,
          spoken: strings.libraryDetailNetwork(network),
        ),
        _ => null,
      },
      LibraryDetail.qualityProfile =>
        switch (names.profiles[item.qualityProfileId]) {
          final name? => DetailLine(
            detail: detail,
            icon: Icons.high_quality_outlined,
            text: name,
            spoken: strings.libraryDetailProfile(name),
          ),
          _ => null,
        },
      LibraryDetail.previousAiring => switch (series?.previousAiring) {
        final at? => DetailLine(
          detail: detail,
          icon: Icons.event_available_outlined,
          text: strings.libraryFactPreviousAiring(short(at)),
          spoken: strings.libraryFactPreviousAiring(short(at)),
        ),
        _ => null,
      },
      LibraryDetail.added => switch (item.addedAt) {
        final at? => DetailLine(
          detail: detail,
          icon: Icons.add_circle_outline,
          text: strings.libraryFactAdded(short(at)),
          spoken: strings.libraryFactAdded(short(at)),
        ),
        _ => null,
      },
      LibraryDetail.seasons => switch (series?.seasonCount) {
        final count? => DetailLine(
          detail: detail,
          icon: Icons.layers_outlined,
          text: strings.libraryFactSeasons(count),
          spoken: strings.libraryFactSeasons(count),
        ),
        _ => null,
      },
      LibraryDetail.albums => switch (item) {
        Artist(:final albumCount) => DetailLine(
          detail: detail,
          icon: Icons.album_outlined,
          text: strings.libraryFactAlbums(albumCount),
          spoken: strings.libraryFactAlbums(albumCount),
        ),
        _ => null,
      },
      LibraryDetail.books => switch (item) {
        Author(:final totalBookCount) => DetailLine(
          detail: detail,
          icon: Icons.library_books_outlined,
          text: strings.libraryFactBooks(totalBookCount),
          spoken: strings.libraryFactBooks(totalBookCount),
        ),
        _ => null,
      },
      LibraryDetail.lastBook => switch (item) {
        Author(lastBook: final at?) => DetailLine(
          detail: detail,
          icon: Icons.event_available_outlined,
          text: strings.libraryFactLastBook(short(at)),
          spoken: strings.libraryFactLastBook(short(at)),
        ),
        _ => null,
      },
      LibraryDetail.releaseDate => switch (item) {
        Book(releaseDate: final at?) => DetailLine(
          detail: detail,
          icon: Icons.event_outlined,
          text: strings.libraryFactReleaseDate(short(at)),
          spoken: strings.libraryFactReleaseDate(short(at)),
        ),
        _ => null,
      },
      LibraryDetail.path => switch (item.path) {
        final path? when path.isNotEmpty => DetailLine(
          detail: detail,
          icon: Icons.folder_outlined,
          text: path,
          spoken: strings.libraryDetailPath(path),
        ),
        _ => null,
      },
      LibraryDetail.size =>
        item.sizeOnDisk > 0
            ? DetailLine(
                detail: detail,
                icon: Icons.storage_outlined,
                text: formatBytes(context, item.sizeOnDisk),
                spoken: strings.libraryDetailSize(
                  formatBytes(context, item.sizeOnDisk),
                ),
              )
            : null,
      LibraryDetail.tags => () {
        final tags = [for (final id in item.tagIds) ?names.tags[id]]..sort();
        if (tags.isEmpty) return null;
        final joined = tags.join(', ');
        return DetailLine(
          detail: detail,
          icon: Icons.sell_outlined,
          text: joined,
          spoken: strings.libraryDetailTags(joined),
        );
      }(),
      LibraryDetail.year => switch (item.year) {
        final year? => DetailLine(
          detail: detail,
          icon: Icons.calendar_today_outlined,
          text: tileYear(context, year),
          spoken: null,
        ),
        _ => null,
      },
      LibraryDetail.runtime => switch (movie?.runtime) {
        final runtime? when runtime.inMinutes > 0 => () {
          final text = runtimeText(strings, runtime);
          return DetailLine(
            detail: detail,
            icon: Icons.timer_outlined,
            text: text,
            spoken: strings.libraryDetailRuntime(text),
          );
        }(),
        _ => null,
      },
      LibraryDetail.rating => switch (switch (item) {
        Movie() => ratingText(item),
        Book(:final ratings) => plainRating(ratings),
        _ => null,
      }) {
        final text? => DetailLine(
          detail: detail,
          icon: Icons.star_outline,
          text: text,
          spoken: strings.libraryFactRating(text),
        ),
        _ => null,
      },
      LibraryDetail.certification => switch (movie?.certification) {
        final text? when text.trim().isNotEmpty => DetailLine(
          detail: detail,
          icon: Icons.verified_user_outlined,
          text: text.trim(),
          spoken: strings.libraryDetailCertification(text.trim()),
        ),
        _ => null,
      },
      LibraryDetail.inCinemas => switch (movie?.inCinemas) {
        final at? => DetailLine(
          detail: detail,
          icon: Icons.theaters_outlined,
          text: strings.libraryFactInCinemas(short(at)),
          spoken: strings.libraryFactInCinemas(short(at)),
        ),
        _ => null,
      },
      LibraryDetail.digitalRelease => switch (movie?.digitalRelease) {
        final at? => DetailLine(
          detail: detail,
          icon: Icons.cloud_outlined,
          text: strings.libraryFactDigitalRelease(short(at)),
          spoken: strings.libraryFactDigitalRelease(short(at)),
        ),
        _ => null,
      },
      LibraryDetail.physicalRelease => switch (movie?.physicalRelease) {
        final at? => DetailLine(
          detail: detail,
          icon: Icons.album_outlined,
          text: strings.libraryFactPhysicalRelease(short(at)),
          spoken: strings.libraryFactPhysicalRelease(short(at)),
        ),
        _ => null,
      },
      _ => null,
    };
    if (line != null) lines.add(line);
  }
  return lines;
}

String runtimeText(AppLocalizations strings, Duration runtime) {
  final minutes = runtime.inMinutes;
  return minutes >= 60
      ? strings.libraryRuntimeHours(minutes ~/ 60, minutes % 60)
      : strings.libraryRuntimeMinutes(minutes);
}

String? plainRating(List<Rating> ratings) => ratings
    .where((rating) => rating.value > 0)
    .firstOrNull
    ?.value
    .toStringAsFixed(1);

String? ratingText(Movie movie) {
  final rating = movie.ratings.where((rating) => rating.value > 0).firstOrNull;
  if (rating == null) return null;
  final (name, whole) = switch (rating.source) {
    'imdb' => ('IMDb', false),
    'tmdb' => ('TMDb', false),
    'trakt' => ('Trakt', false),
    'metacritic' => ('Metacritic', true),
    'rottenTomatoes' => ('Rotten Tomatoes', true),
    final other => (other, false),
  };
  final value = rating.value.toStringAsFixed(whole ? 0 : 1);
  return name.isEmpty ? value : '$name $value';
}

final class TileProgress {
  const TileProgress({
    required this.files,
    required this.episodes,
    required this.downloading,
    required this.state,
    this.tracks = false,
    this.books = false,
  }) : _percent = null;

  const TileProgress.download(int percent)
    : files = 0,
      episodes = 0,
      downloading = 1,
      state = ItemState.downloading,
      tracks = false,
      books = false,
      _percent = percent;

  final int files;
  final int episodes;
  final int downloading;
  final ItemState state;
  final bool tracks;
  final bool books;
  final int? _percent;

  bool get isMovie => _percent != null;

  int get percent => _percent ?? progressPercent(files, episodes);
}

int progressPercent(int files, int episodes) =>
    episodes <= 0 ? 100 : percentOf(files, episodes);

ItemState progressStateOf({
  required int files,
  required int episodes,
  required int downloading,
  required bool monitored,
}) {
  if (downloading > 0) return ItemState.downloading;
  if (files >= episodes) return ItemState.downloaded;
  return monitored ? ItemState.missing : ItemState.unmonitored;
}

TileProgress? progressOf(
  LibraryItem item, [
  int downloading = 0,
  MovieDownload? download,
]) => switch (item) {
  Movie() when download != null && download.isDownloading =>
    TileProgress.download(download.percent),
  Series(:final episodeFileCount, :final episodeCount, :final monitored) =>
    TileProgress(
      files: episodeFileCount,
      episodes: episodeCount,
      downloading: downloading,
      state: progressStateOf(
        files: episodeFileCount,
        episodes: episodeCount,
        downloading: downloading,
        monitored: monitored,
      ),
    ),
  Artist(:final trackFileCount, :final trackCount, :final state) =>
    TileProgress(
      files: trackFileCount,
      episodes: trackCount,
      downloading: 0,
      state: state,
      tracks: true,
    ),
  Author(:final availableBookCount, :final bookCount, :final state) =>
    TileProgress(
      files: availableBookCount,
      episodes: bookCount,
      downloading: 0,
      state: state,
      books: true,
    ),
  _ => null,
};

ItemState tileState(LibraryItem item, MovieDownload? download) =>
    item is Movie && download != null
    ? switch (download.effect) {
        QueueEffect.needsAttention => ItemState.needsAttention,
        QueueEffect.downloading => ItemState.downloading,
        QueueEffect.none => item.state,
      }
    : item.state;

TileProgress? tileProgress(
  LibraryItem item,
  LibraryDisplay display,
  int downloading,
  MovieDownload? download,
) => item is Movie
    ? progressOf(item, 0, download)
    : display.shows(LibraryDetail.progress)
    ? progressOf(item, downloading)
    : null;

String progressSpoken(BuildContext context, TileProgress progress) {
  final strings = AppLocalizations.of(context);
  if (progress.isMovie) {
    return strings.libraryFactMovieDownloading(progress.percent);
  }
  if (progress.books) {
    return strings.libraryFactBookProgress(
      progress.percent,
      progress.files,
      progress.episodes,
    );
  }
  if (progress.tracks) {
    return strings.libraryFactTrackProgress(
      progress.percent,
      progress.files,
      progress.episodes,
    );
  }
  return progress.downloading > 0
      ? strings.libraryFactProgressDownloading(
          progress.percent,
          progress.files,
          progress.episodes,
          progress.downloading,
        )
      : strings.libraryFactProgress(
          progress.percent,
          progress.files,
          progress.episodes,
        );
}

String progressShort(BuildContext context, TileProgress progress) {
  final strings = AppLocalizations.of(context);
  if (progress.isMovie) {
    return strings.libraryFactMovieDownloadingShort(progress.percent);
  }
  if (progress.books) {
    return strings.libraryFactBookProgressShort(
      progress.percent,
      progress.files,
      progress.episodes,
    );
  }
  if (progress.tracks) {
    return strings.libraryFactTrackProgressShort(
      progress.percent,
      progress.files,
      progress.episodes,
    );
  }
  return progress.downloading > 0
      ? strings.libraryFactProgressShortDownloading(
          progress.percent,
          progress.files,
          progress.episodes,
          progress.downloading,
        )
      : strings.libraryFactProgressShort(
          progress.percent,
          progress.files,
          progress.episodes,
        );
}

class DetailRow extends StatelessWidget {
  const DetailRow({
    required this.icon,
    required this.text,
    this.lines = 1,
    super.key,
  });

  final IconData icon;
  final String text;
  final int lines;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.colorScheme.onSurfaceVariant;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: tileIconSize(context), color: color),
        const SizedBox(width: 4),
        Expanded(
          child: Text(
            text,
            maxLines: lines,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(color: color),
          ),
        ),
      ],
    );
  }
}

const progressBarHeight = 6.0;

const progressGap = 2.0;

double progressHeight(BuildContext context, {int lines = 1}) =>
    progressBarHeight +
    progressGap +
    lines * tileLine(context, Theme.of(context).textTheme.bodySmall!);

class ProgressDetail extends StatelessWidget {
  const ProgressDetail({required this.fact, this.lines = 1, super.key});

  final TileProgress fact;
  final int lines;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tone = fact.state.tone(context);
    return ExcludeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(progressBarHeight / 2),
            child: LinearProgressIndicator(
              value: fact.percent / 100,
              minHeight: progressBarHeight,
              color: tone.accent,
              backgroundColor: theme.colorScheme.surfaceContainerHighest,
            ),
          ),
          const SizedBox(height: progressGap),
          Text(
            progressShort(context, fact),
            maxLines: lines,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class PosterProgress extends StatelessWidget {
  const PosterProgress({required this.fact, super.key});

  final TileProgress fact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final strings = AppLocalizations.of(context);
    final tone = fact.state.tone(context);
    return ExcludeSemantics(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: theme.colorScheme.surface.withValues(alpha: 0.92),
          borderRadius: const BorderRadius.vertical(bottom: Radius.circular(8)),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 3, 4, 3),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(progressBarHeight / 2),
                child: LinearProgressIndicator(
                  value: fact.percent / 100,
                  minHeight: progressBarHeight,
                  color: tone.accent,
                  backgroundColor: theme.colorScheme.surfaceContainerHighest,
                ),
              ),
              const SizedBox(height: progressGap),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 4,
                children: [
                  Icon(
                    fact.state.icon,
                    size: tileIconSize(context),
                    color: tone.accent,
                  ),
                  Text(
                    fact.isMovie
                        ? strings.libraryProgressBadgeMovie(fact.percent)
                        : fact.downloading > 0
                        ? strings.libraryProgressBadgeDownloading(
                            fact.files,
                            fact.downloading,
                            fact.episodes,
                          )
                        : strings.libraryProgressBadge(
                            fact.files,
                            fact.episodes,
                          ),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class SearchAction extends StatelessWidget {
  const SearchAction({required this.title, required this.onSearch, super.key});

  final String title;
  final VoidCallback onSearch;

  @override
  Widget build(BuildContext context) => IconButton.filledTonal(
    tooltip: AppLocalizations.of(context).libraryDetailSearch(title),
    constraints: const BoxConstraints.tightFor(width: 48, height: 48),
    onPressed: onSearch,
    icon: const Icon(Icons.search),
  );
}
