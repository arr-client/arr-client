import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/bazarr_localizations.dart';
import '../models/language_profile.dart';
import 'bazarr_source.dart';
import 'browse_view.dart';
import 'labels.dart';
import 'list_controllers.dart';
import 'profile_label.dart';
import 'read_controllers.dart';

class ProfilesScreen extends ConsumerWidget {
  const ProfilesScreen({required this.source, super.key});

  final BazarrSource source;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = BazarrLocalizations.of(context);
    final state = ref.watch(languageProfilesProvider(source));
    final controller = ref.read(languageProfilesProvider(source).notifier);
    return Scaffold(
      appBar: AppBar(
        title: Text(strings.profilesTitle),
        actions: [
          IconButton(
            tooltip: strings.refresh,
            icon: const Icon(Icons.refresh),
            onPressed: state is ViewLoading
                ? null
                : () => unawaited(controller.reload()),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: StateScaffold<List<LanguageProfile>>(
          state: state,
          onRetry: () => unawaited(controller.reload()),
          isEmpty: (profiles) => profiles.isEmpty,
          emptyBuilder: (context, profiles, {required isStale}) => EmptyState(
            icon: Icons.translate,
            message: isStale ? strings.profilesNoneStale : strings.profilesNone,
          ),
          builder: (_, profiles, {required isStale}) =>
              _Profiles(source: source, profiles: profiles),
        ),
      ),
    );
  }
}

class _Profiles extends ConsumerWidget {
  const _Profiles({required this.source, required this.profiles});

  final BazarrSource source;

  final List<LanguageProfile> profiles;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = BazarrLocalizations.of(context);
    final movies = ref.watch(
      titlesProvider((source: source, type: SubtitleMediaType.movie)),
    );
    final series = ref.watch(
      titlesProvider((source: source, type: SubtitleMediaType.episode)),
    );
    return LayoutBuilder(
      builder: (context, constraints) => ListView.separated(
        padding: EdgeInsets.symmetric(
          horizontal: screenMargin(constraints.maxWidth),
          vertical: 12,
        ),
        itemCount: profiles.length + 1,
        separatorBuilder: (context, index) => const SizedBox(height: 8),
        itemBuilder: (context, index) => index == 0
            ? Text(strings.profilesNote)
            : _ProfileCard(
                profile: profiles[index - 1],
                movies: movies,
                series: series,
              ),
      ),
    );
  }
}

typedef _Line = ({IconData icon, String text});

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({
    required this.profile,
    required this.movies,
    required this.series,
  });

  final LanguageProfile profile;

  final ViewState<Pages<SubtitleTitle>> movies;

  final ViewState<Pages<SubtitleTitle>> series;

  List<_Line> _languages(BazarrLocalizations strings) => [
    for (final entry in profile.languages) ...[
      (
        icon: entry.language.hi
            ? Icons.hearing
            : entry.language.forced
            ? Icons.outlined_flag
            : Icons.subtitles_outlined,
        text: languageLabel(strings, entry.language),
      ),
      if (entry.skippedWithAudio)
        (
          icon: Icons.volume_off_outlined,
          text: strings.profileSkippedWithAudio,
        ),
    ],
  ];

  _Line _cutoff(BazarrLocalizations strings) => switch (profile.cutoffKind) {
    CutoffKind.none => (
      icon: Icons.all_inclusive,
      text: strings.profileCutoffNone,
    ),
    CutoffKind.anyLanguage => (
      icon: Icons.flag_outlined,
      text: strings.profileCutoffAny,
    ),
    CutoffKind.language => (
      icon: Icons.flag_outlined,
      text: strings.profileCutoffLanguage(
        languageLabel(strings, profile.cutoff!),
      ),
    ),
  };

  List<_Line> _usage(BazarrLocalizations strings) {
    final lists = [movies, series];
    if (lists.any((list) => list is ViewError)) {
      return [(icon: Icons.error_outline, text: strings.profileUsageFailed)];
    }
    if (lists.any((list) => list is! ViewData<Pages<SubtitleTitle>>)) {
      return [(icon: Icons.hourglass_empty, text: strings.profileUsageWaiting)];
    }
    final movieList = (movies as ViewData<Pages<SubtitleTitle>>).value;
    final seriesList = (series as ViewData<Pages<SubtitleTitle>>).value;
    final unknown = [
      ...movieList.items,
      ...seriesList.items,
    ].any((title) => title.hasProfile == true && title.profileId == null);
    if (unknown) {
      return [(icon: Icons.info_outline, text: strings.profileUsageUnknown)];
    }
    final partial = [
      movieList,
      seriesList,
    ].any((pages) => (pages.total ?? 0) > pages.items.length);
    return [
      (
        icon: Icons.movie_outlined,
        text: strings.profileUsedByMovies(
          titlesUsing(profile, movieList.items),
        ),
      ),
      (
        icon: Icons.tv,
        text: strings.profileUsedBySeries(
          titlesUsing(profile, seriesList.items),
        ),
      ),
      if (partial)
        (
          icon: Icons.info_outline,
          text: strings.profileUsageLoaded(
            movieList.items.length,
            seriesList.items.length,
          ),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final strings = BazarrLocalizations.of(context);
    final theme = Theme.of(context);
    final name = profileName(strings, profile);
    final languages = _languages(strings);
    final cutoff = _cutoff(strings);
    final usage = _usage(strings);
    final spoken = [
      for (final line in [...languages, cutoff, ...usage]) line.text,
    ].join('. ');
    final scheme = theme.colorScheme;
    return Material(
      color: scheme.surfaceContainerHigh,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      clipBehavior: Clip.antiAlias,
      child: Semantics(
        container: true,
        label: strings.profileCardLabel(name, spoken),
        child: ExcludeSemantics(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: theme.textTheme.titleMedium),
                const SizedBox(height: 8),
                Text(
                  strings.profileLanguagesHeading,
                  style: theme.textTheme.titleSmall,
                ),
                if (languages.isEmpty)
                  Text(strings.profileNoLanguages)
                else
                  for (final line in languages) _Row(line: line),
                const SizedBox(height: 8),
                _Row(line: cutoff),
                const SizedBox(height: 8),
                for (final line in usage) _Row(line: line),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.line});

  final _Line line;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 2),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          line.icon,
          size: MediaQuery.textScalerOf(context).scale(18),
          color: Theme.of(context).colorScheme.primary,
        ),
        const SizedBox(width: 8),
        Flexible(child: Text(line.text)),
      ],
    ),
  );
}
