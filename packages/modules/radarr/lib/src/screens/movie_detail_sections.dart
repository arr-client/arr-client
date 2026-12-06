import 'package:core/core.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/radarr_localizations.dart';
import 'movie_header_parts.dart';

class SectionHeading extends StatelessWidget {
  const SectionHeading(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 24, bottom: 8),
    child: Semantics(
      container: true,
      header: true,
      child: Text(text, style: Theme.of(context).textTheme.titleMedium),
    ),
  );
}

class MovieFacts extends StatelessWidget {
  const MovieFacts({
    required this.movie,
    required this.options,
    required this.onRetry,
    super.key,
  });

  final Movie movie;

  final ViewState<List<ServerOption>> options;

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final strings = RadarrLocalizations.of(context);
    final profile = switch (options) {
      ViewData(:final value) =>
        value
            .where(
              (option) =>
                  option.kind == ServerOptionKind.qualityProfile &&
                  option.id == movie.qualityProfileId,
            )
            .firstOrNull
            ?.label,
      ViewLoading() || ViewError() => null,
    };
    final failure = switch (options) {
      ViewError(:final failure) when movie.qualityProfileId != null => failure,
      _ => null,
    };
    String? day(DateTime? date) => date == null
        ? null
        : formatDay(context, DateTime(date.year, date.month, date.day));
    final tags = switch (options) {
      ViewData(:final value) => [
        for (final id in movie.tagIds)
          ?value
              .where(
                (option) =>
                    option.kind == ServerOptionKind.tag && option.id == id,
              )
              .firstOrNull
              ?.label,
      ],
      ViewLoading() || ViewError() => const <String>[],
    };
    final ratings = [
      for (final rating in movie.ratings)
        if (rating.value > 0) _rating(strings, rating),
    ];
    final facts = <(String, String?)>[
      (strings.movieRating, ratings.isEmpty ? null : ratings.join('\n')),
      (
        strings.movieGenres,
        movie.genres.isEmpty
            ? null
            : movie.genres.join(strings.movieListSeparator),
      ),
      (strings.movieStudio, movie.studio),
      (
        strings.movieRuntime,
        switch (movie.runtime) {
          final runtime? => strings.movieMinutes(runtime.inMinutes),
          null => null,
        },
      ),
      (strings.movieCertification, movie.certification),
      (strings.movieInCinemas, day(movie.inCinemas)),
      (strings.movieDigitalRelease, day(movie.digitalRelease)),
      (strings.moviePhysicalRelease, day(movie.physicalRelease)),
      (
        strings.movieMinimumAvailability,
        minimumAvailabilityLabel(strings, movie.minimumAvailability),
      ),
      (strings.movieQualityProfile, profile),
      (
        strings.movieTags,
        tags.isEmpty ? null : tags.join(strings.movieListSeparator),
      ),
      (strings.moviePath, movie.path),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FactList([
          for (final (name, value) in facts)
            if (value != null) (name, value),
        ]),
        if (failure != null) ...[
          Text(
            strings.movieQualityProfile,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          Text(failureMessage(context, failure)),
          TextButton(
            onPressed: onRetry,
            child: Text(strings.movieRetryQualityProfile),
          ),
        ],
      ],
    );
  }
}

class MovieFiles extends StatelessWidget {
  const MovieFiles({
    required this.files,
    required this.onDelete,
    this.missing = false,
    super.key,
  });

  final bool missing;

  final List<MediaFile> files;

  final ValueChanged<MediaFile>? onDelete;

  @override
  Widget build(BuildContext context) {
    final strings = RadarrLocalizations.of(context);
    if (files.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (missing) ...[
            const ItemStateLine(ItemState.missing),
            const SizedBox(height: 4),
          ],
          Text(strings.movieNoFile),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final file in files) ...[
          FactList([
            if (file.quality case final quality?)
              (strings.movieFileQuality, quality.name),
            if (file.size > 0)
              (strings.movieFileSize, formatBytes(context, file.size)),
            if (file.languages.isNotEmpty)
              (
                strings.movieFileLanguages,
                file.languages
                    .map((language) => language.name)
                    .join(strings.movieListSeparator),
              ),
            if (file.video case final video?) (strings.movieFileVideo, video),
            if (file.audio case final audio?) (strings.movieFileAudio, audio),
            (strings.moviePath, file.path),
          ]),
          TextButton.icon(
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
            icon: const Icon(Icons.delete_outline),
            label: Text(strings.movieDeleteFile),
            onPressed: switch (onDelete) {
              final delete? => () => delete(file),
              null => null,
            },
          ),
        ],
      ],
    );
  }
}

class MovieCredits extends StatelessWidget {
  const MovieCredits({
    required this.state,
    required this.offline,
    required this.onRetry,
    super.key,
  });

  final ViewState<List<Credit>> state;

  final bool offline;

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final strings = RadarrLocalizations.of(context);
    final credits = switch (state) {
      ViewData(:final value) => value,
      _ => const <Credit>[],
    };
    if (state case ViewData(staleness: null) when credits.isEmpty) {
      return const SizedBox.shrink();
    }
    final cast = [
      for (final credit in credits)
        if (credit.type == CreditType.cast) credit,
    ];
    final others = [
      for (final credit in credits)
        if (credit.type != CreditType.cast) credit,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (cast.isNotEmpty || others.isEmpty)
          SectionHeading(strings.movieCast),
        _SectionStatus(state: state, offline: offline, onRetry: onRetry),
        if (cast.isNotEmpty)
          _Expandable(
            shown: 10,
            moreLabel: strings.movieShowAllCast(cast.length),
            children: [
              for (final credit in cast)
                _Entry(
                  title: credit.person,
                  subtitle: switch (credit.character) {
                    final character? => strings.movieAsCharacter(character),
                    null => null,
                  },
                ),
            ],
          ),
        if (others.isNotEmpty) ...[
          SectionHeading(strings.movieCrew),
          _Expandable(
            shown: 5,
            moreLabel: strings.movieShowAllCrew(others.length),
            children: [
              for (final credit in others)
                _Entry(title: credit.person, subtitle: credit.role),
            ],
          ),
        ],
      ],
    );
  }
}

const _shownEvents = 5;

class MovieHistory extends StatelessWidget {
  const MovieHistory({
    required this.state,
    required this.onRetry,
    required this.onShowAll,
    super.key,
  });

  final ViewState<ResultPage<HistoryEvent>> state;

  final VoidCallback onRetry;

  final VoidCallback onShowAll;

  @override
  Widget build(BuildContext context) {
    final strings = RadarrLocalizations.of(context);
    final failure = switch (state) {
      ViewError(:final failure) => failure,
      ViewData(:final staleness) => staleness?.failure,
      ViewLoading() => null,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeading(strings.movieHistory),
        if (state is ViewLoading)
          LinearProgressIndicator(semanticsLabel: strings.movieHistory),
        if (failure != null) ...[
          Text(strings.movieHistoryFailed),
          Text(failureMessage(context, failure)),
          TextButton(
            onPressed: onRetry,
            child: Text(strings.movieRetryHistory),
          ),
        ],
        if (state case ViewData(:final value))
          if (value.items.isEmpty)
            Text(strings.movieNoHistory)
          else ...[
            for (final event in value.items.take(_shownEvents))
              _event(context, strings, event),
            if (value.items.length > _shownEvents || value.hasMore)
              TextButton(
                onPressed: onShowAll,
                child: Text(strings.movieShowAllHistory),
              ),
          ],
      ],
    );
  }

  Widget _event(
    BuildContext context,
    RadarrLocalizations strings,
    HistoryEvent event,
  ) {
    final (label, icon) = movieEventLook(strings, event.eventType);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon),
      title: Text(label),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (event.sourceTitle.isNotEmpty) Text(event.sourceTitle),
          Text(
            strings.movieDateAndTime(
              formatDay(context, event.date),
              formatTime(context, event.date),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionStatus extends StatelessWidget {
  const _SectionStatus({
    required this.state,
    required this.offline,
    required this.onRetry,
  });

  final ViewState<Object> state;
  final bool offline;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final ui = UiLocalizations.of(context);
    final failure = switch (state) {
      ViewLoading() => null,
      ViewError(:final failure) => failure,
      ViewData(:final staleness) => staleness?.failure,
    };
    if (state is ViewLoading) {
      return LinearProgressIndicator(semanticsLabel: ui.loading);
    }
    if (failure == null) return const SizedBox.shrink();
    if (offline) {
      return state is ViewError
          ? Text(RadarrLocalizations.of(context).movieNotSaved)
          : const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(failureMessage(context, failure)),
        TextButton(onPressed: onRetry, child: Text(ui.retry)),
      ],
    );
  }
}

class _Expandable extends StatefulWidget {
  const _Expandable({
    required this.shown,
    required this.moreLabel,
    required this.children,
  });

  final int shown;
  final String moreLabel;
  final List<Widget> children;

  @override
  State<_Expandable> createState() => _ExpandableState();
}

class _ExpandableState extends State<_Expandable>
    with AutomaticKeepAliveClientMixin {
  var _all = false;

  @override
  bool get wantKeepAlive => _all;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final cut = !_all && widget.children.length > widget.shown;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ...cut ? widget.children.take(widget.shown) : widget.children,
        if (cut)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              onPressed: () {
                setState(() => _all = true);
                updateKeepAlive();
              },
              child: Text(widget.moreLabel),
            ),
          ),
      ],
    );
  }
}

class _Entry extends StatelessWidget {
  const _Entry({required this.title, required this.subtitle});

  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: theme.textTheme.bodyLarge),
            if (subtitle case final subtitle?)
              Text(
                subtitle,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

String _rating(RadarrLocalizations strings, Rating rating) {
  final (name, percent) = switch (rating.source) {
    'imdb' => ('IMDb', false),
    'tmdb' => ('TMDb', false),
    'trakt' => ('Trakt', false),
    'metacritic' => ('Metacritic', false),
    'rottenTomatoes' => ('Rotten Tomatoes', true),
    final other => (other, false),
  };
  final whole =
      rating.source == 'metacritic' || rating.source == 'rottenTomatoes';
  final number = NumberFormat.decimalPatternDigits(
    locale: strings.localeName,
    decimalDigits: whole ? 0 : 1,
  ).format(rating.value);
  final value = percent ? strings.moviePercent(number) : number;
  return [
    if (name.isEmpty) value else strings.movieRatingFrom(name, value),
    if (rating.votes case final votes? when votes > 0)
      strings.movieVotes(votes),
  ].join(strings.movieSeparator);
}

(String, IconData) movieEventLook(
  RadarrLocalizations strings,
  HistoryEventType type,
) => switch (type) {
  HistoryEventType.grabbed => (
    strings.movieEventGrabbed,
    Icons.cloud_download_outlined,
  ),
  HistoryEventType.imported => (
    strings.movieEventImported,
    Icons.download_done,
  ),
  HistoryEventType.failed => (strings.movieEventFailed, Icons.error_outline),
  HistoryEventType.renamed => (
    strings.movieEventRenamed,
    Icons.drive_file_rename_outline,
  ),
  HistoryEventType.deleted => (strings.movieEventDeleted, Icons.delete_outline),
  HistoryEventType.ignored => (
    strings.movieEventIgnored,
    Icons.do_not_disturb_on_outlined,
  ),
  HistoryEventType.other => (strings.movieEventOther, Icons.history),
};
