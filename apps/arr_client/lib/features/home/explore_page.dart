library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/providers.dart';
import '../../src/l10n/generated/app_localizations.dart';
import '../calendar/calendar_tiles.dart';
import '../calendar/service_answer.dart';
import 'dashboard/music_rails.dart' show albumChip;
import 'explore_chips.dart';
import 'explore_data.dart';
import 'library_suggestions.dart';
import 'rails_data.dart';

class ExplorePage extends ConsumerWidget {
  const ExplorePage({required this.choice, super.key});

  final ExploreChoice? choice;

  String _nameOf(AppLocalizations strings) {
    final choice = this.choice;
    if (choice == null) return strings.exploreHeading;
    final genre = choice.genre;
    if (genre != null) return genre;
    return exploreLengthLabel(strings, choice.length!);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final answers = ref.watch(libraryHeldProvider);
    final titles = exploreTitles(answers);
    final choice = this.choice;
    final rails = choice == null
        ? const <ExploreRail>[]
        : exploreRails(titles, choice);
    Future<void> reload() => ref.read(libraryHeldProvider.notifier).reload();
    final failure = _failureOf(answers);
    final reading = answers == null || answers.any((a) => a.loading);
    final Widget body;
    if (rails.isEmpty && reading) {
      body = Center(
        child: CircularProgressIndicator(
          semanticsLabel: UiLocalizations.of(context).loading,
        ),
      );
    } else if (rails.isEmpty && failure != null) {
      body = ListView(
        padding: const EdgeInsets.all(PosterRail.margin),
        children: [
          QuietReadFailure(
            failure: failure,
            heading: strings.exploreReadFailed,
            onRetry: () => unawaited(reload()),
          ),
        ],
      );
    } else if (rails.isEmpty) {
      body = StateMessage(
        icon: Icons.photo_library_outlined,
        message: strings.exploreEmpty,
      );
    } else {
      body = RefreshIndicator(
        onRefresh: reload,
        child: _Rails(
          rails: rails,
          readAt: oldestRead(titles),
          failure: failure,
          onRetry: () => unawaited(reload()),
          note: choice?.length == null ? null : strings.exploreLengthNote,
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(title: Text(_nameOf(strings))),
      body: body,
    );
  }
}

ServiceFailure? _failureOf(ServiceAnswers<SavedItem>? answers) {
  for (final answer in answers ?? <ServiceAnswer<SavedItem>>[]) {
    if (answer.failure != null) return answer.failure;
  }
  return null;
}

class _Rails extends ConsumerWidget {
  const _Rails({
    required this.rails,
    required this.readAt,
    required this.failure,
    required this.onRetry,
    required this.note,
  });

  final List<ExploreRail> rails;

  final DateTime? readAt;

  final ServiceFailure? failure;

  final VoidCallback onRetry;

  final String? note;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final scope = ref.watch(scopeProvider);
    final stamp = readAt;
    final problem = failure;
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(
            PosterRail.margin,
            8,
            PosterRail.margin,
            0,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (note case final note?)
                Text(note, style: CinemaText.reason(context)),
              if (stamp != null) ReadStamp(readAt: stamp),
              if (problem != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: QuietReadFailure(
                    failure: problem,
                    heading: strings.exploreReadFailed,
                    onRetry: onRetry,
                  ),
                ),
            ],
          ),
        ),
        for (final rail in rails)
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: _KindRail(
              key: ValueKey(('rail', rail.kind)),
              rail: rail,
              artworkOf: (instanceId) =>
                  scope?.instance(instanceId)?.context.artwork,
            ),
          ),
      ],
    );
  }
}

class _KindRail extends ConsumerWidget {
  const _KindRail({required this.rail, required this.artworkOf, super.key});

  final ExploreRail rail;

  final ArtworkLoader? Function(String instanceId) artworkOf;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final square =
        rail.kind == MediaKind.artist || rail.kind == MediaKind.album;
    final title = switch (rail.kind) {
      MediaKind.movie => strings.exploreRailMovies,
      MediaKind.series => strings.exploreRailSeries,
      MediaKind.artist => strings.exploreRailArtists,
      MediaKind.album => strings.exploreRailAlbums,
      _ => strings.exploreRailBooks,
    };
    final titles = rail.titles;
    return PosterRail(
      title: title,
      note: strings.exploreTitleCount(titles.length),
      itemCount: titles.length,
      withReason: true,
      square: square,
      itemBuilder: (context, index, width) {
        final entry = titles[index];
        final item = entry.item;
        final shown = posterStateOf(item.state);
        return PosterCard(
          key: ValueKey(('explore', entry.instanceId, item.ref)),
          kind: item.ref.kind,
          images: item.images,
          artwork: artworkOf(entry.instanceId),
          title: item.title,
          width: width,
          square: square,
          reason: item.year?.toString(),
          chip: shown == null ? null : albumChip(context, shown),
          index: index,
          count: titles.length,
          onTap: () => openItem(context, ref, item.ref, item.title),
        );
      },
    );
  }
}
