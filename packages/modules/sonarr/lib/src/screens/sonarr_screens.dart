import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../sonarr_routes.dart';
import 'episode_detail.dart';
import 'files_screen.dart';
import 'season_detail.dart';
import 'series_detail.dart';
import 'sonarr_sources.dart';

List<ModuleScreen> sonarrScreens(
  SonarrSources Function(InstanceContext instance) sourcesOf,
) {
  ModuleScreen screen(
    String path,
    Widget? Function(SonarrSources sources, int? Function(String name) number)
    build,
  ) => ModuleScreen(
    path: path,
    builder: (context, instance, parameters) =>
        build(
          sourcesOf(instance),
          (name) => int.tryParse(parameters[name] ?? ''),
        ) ??
        Scaffold(appBar: AppBar(), body: ItemGoneView()),
  );

  return [
    screen(
      seriesPath,
      (sources, number) => switch (number('seriesId')) {
        final id? => SeriesDetailScreen(sources: sources, seriesId: id),
        null => null,
      },
    ),
    screen(
      seasonPath,
      (sources, number) => switch ((number('seriesId'), number('season'))) {
        (final id?, final season?) => SeasonScreen(
          sources: sources,
          seriesId: id,
          number: season,
        ),
        _ => null,
      },
    ),
    screen(
      filesPath,
      (sources, number) => switch (number('seriesId')) {
        final id? => FilesScreen(sources: sources, seriesId: id),
        null => null,
      },
    ),
    screen(
      seasonFilesPath,
      (sources, number) => switch ((number('seriesId'), number('season'))) {
        (final id?, final season?) => FilesScreen(
          sources: sources,
          seriesId: id,
          season: season,
        ),
        _ => null,
      },
    ),
    screen(
      episodePath,
      (sources, number) => switch (number('episodeId')) {
        final id? => EpisodeScreen(sources: sources, episodeId: id),
        null => null,
      },
    ),
  ];
}
