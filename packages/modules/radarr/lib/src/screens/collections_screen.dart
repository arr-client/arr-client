library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../adapters/collections.dart';
import '../adapters/manage.dart';
import '../l10n/generated/radarr_localizations.dart';
import '../models/collection_record.dart';
import '../movie_route.dart';
import 'movie_header_parts.dart';

const _target = 48.0;

const _posterWidth = 72.0;

class CollectionsScreen extends StatefulWidget {
  const CollectionsScreen({
    required this.instance,
    required this.collections,
    required this.commands,
    super.key,
  });

  final InstanceContext instance;

  final RadarrCollections collections;

  final RadarrCommandAdapter commands;

  @override
  State<CollectionsScreen> createState() => _CollectionsScreenState();
}

class _CollectionsScreenState extends State<CollectionsScreen> {
  ViewState<List<MovieCollection>> _view = const ViewLoading();
  final _busy = <int>{};
  final _asked = <int, int>{};
  var _following = false;
  var _opening = false;
  var _disposed = false;
  CommandProgress? _progress;
  late final CommandFollower _follower;

  @override
  void initState() {
    super.initState();
    _follower = CommandFollower(
      commandStatus: widget.commands.commandStatus,
      onChanged: (commands) {
        if (mounted) {
          setState(() => _progress = commands[CommandAction.refresh]);
        }
      },
      onEnded: () => unawaited(_ended()),
    );
    unawaited(_load());
  }

  @override
  void dispose() {
    _disposed = true;
    _follower.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final read = await widget.collections.collections();
    if (_disposed) return;
    setState(() {
      _view = switch (read) {
        Ok(:final value) => ViewData(value),
        Err(:final error) => switch (_view) {
          ViewData(:final value) => ViewData(
            value,
            staleness: Staleness(
              fetchedAt: DateTime.now().toUtc(),
              failure: error,
            ),
          ),
          _ => ViewError(error),
        },
      };
    });
  }

  Future<void> _ended() async {
    await _load();
    if (_disposed || !mounted) return;
    final collections = switch (_view) {
      ViewData(:final value) => value,
      _ => const <MovieCollection>[],
    };
    final strings = RadarrLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context)..clearSnackBars();
    for (final MapEntry(key: id, value: wanted) in _asked.entries.toList()) {
      final left = collections
          .where((collection) => collection.id == id)
          .map((collection) => collection.missing.length)
          .firstOrNull;
      if (left == null) continue;
      final added = (wanted - left).clamp(0, wanted);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            added == 0
                ? strings.collectionAddedNone
                : added == wanted
                ? strings.collectionAddedAll(added)
                : strings.collectionAddedSome(added, wanted),
          ),
        ),
      );
    }
    setState(() {
      _asked.clear();
      _following = false;
    });
  }

  Future<void> _open(CollectionMovie movie) async {
    setState(() => _opening = true);
    final strings = RadarrLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    final instanceId = widget.instance.instance.id;
    try {
      final found = await widget.collections.libraryMovieId(movie.tmdbId);
      if (_disposed || !mounted) return;
      switch (found) {
        case Ok(:final value):
          await router.push<void>(
            ModuleRoute(
              instanceId: instanceId,
              path: movieDetailPath(value),
            ).location,
          );
        case Err(error: NotFound()):
          messenger
            ..clearSnackBars()
            ..showSnackBar(
              SnackBar(content: Text(strings.collectionMovieNotFound)),
            );
        case Err(:final error):
          messenger
            ..clearSnackBars()
            ..showSnackBar(
              SnackBar(content: Text(failureMessage(context, error))),
            );
      }
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  Future<void> _monitor(MovieCollection collection, bool monitored) async {
    if (_busy.contains(collection.id)) return;
    setState(() => _busy.add(collection.id));
    final strings = RadarrLocalizations.of(context);
    try {
      await runAction<void>(
        context,
        action: () => widget.collections.setMonitored(
          collection.id,
          monitored: monitored,
        ),
        acceptedMessage: monitored
            ? strings.collectionMonitorOn
            : strings.collectionMonitorOff,
        onRefresh: () => unawaited(_load()),
      );
      await _load();
    } finally {
      if (mounted) setState(() => _busy.remove(collection.id));
    }
  }

  Future<void> _addMissing(MovieCollection collection) async {
    if (_busy.contains(collection.id) || _following) return;
    setState(() => _following = true);
    final strings = RadarrLocalizations.of(context);
    var started = false;
    try {
      final wanted = collection.missing.length;
      final confirmed = await showConfirmDialog(
        context,
        title: strings.collectionAddConfirmTitle(wanted),
        target: collection.title,
        consequence: collection.searchOnAdd
            ? strings.collectionAddConsequenceSearch
            : strings.collectionAddConsequenceQuiet,
        confirmLabel: strings.collectionAddConfirm,
        destructive: false,
      );
      if (!confirmed || !mounted) return;
      _asked[collection.id] = wanted;
      final result = await runAction<Command>(
        context,
        action: () => _follower.start(
          CommandAction.refresh,
          () => widget.collections.addMissing(collection),
        ),
        acceptedMessage: strings.collectionAddStarted,
        onRefresh: () => unawaited(_load()),
        onGone: () => unawaited(_load()),
      );
      started = result is Ok;
      if (!started) _asked.remove(collection.id);
    } finally {
      if (mounted) {
        setState(() {
          if (!started) _following = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = RadarrLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(strings.collectionsTitle),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: UiLocalizations.of(context).retry,
            onPressed: () => unawaited(_load()),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: StateScaffold<List<MovieCollection>>(
          state: _view,
          onRetry: () => unawaited(_load()),
          isEmpty: (collections) => collections.isEmpty,
          emptyMessage: strings.collectionsNone,
          builder: (context, collections, {required isStale}) => LayoutBuilder(
            builder: (context, constraints) {
              final margin = screenMargin(constraints.maxWidth);
              return RefreshIndicator(
                onRefresh: _load,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsets.fromLTRB(margin, 8, margin, 32),
                  children: [
                    if (_progress case final progress?)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: CommandProgressView(
                          action: CommandAction.refresh,
                          progress: progress,
                        ),
                      ),
                    for (final collection in collections)
                      _CollectionCard(
                        collection: collection,
                        artwork: widget.instance.artwork,
                        saving: _busy.contains(collection.id),
                        locked: isStale || _following,
                        onMonitor: (value) =>
                            unawaited(_monitor(collection, value)),
                        onAdd: () => unawaited(_addMissing(collection)),
                        onOpen: _opening
                            ? null
                            : (movie) => unawaited(_open(movie)),
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _CollectionCard extends StatelessWidget {
  const _CollectionCard({
    required this.collection,
    required this.artwork,
    required this.saving,
    required this.locked,
    required this.onMonitor,
    required this.onAdd,
    required this.onOpen,
  });

  final MovieCollection collection;
  final ArtworkLoader? artwork;
  final bool saving;
  final bool locked;
  final ValueChanged<bool> onMonitor;
  final VoidCallback onAdd;
  final ValueChanged<CollectionMovie>? onOpen;

  @override
  Widget build(BuildContext context) {
    final strings = RadarrLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = ItemStateColors.ofContext(context);
    final missing = collection.missing.length;
    final quiet = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final complete = missing == 0;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: _posterWidth,
                  height: _posterWidth * 1.5,
                  child: ArtworkPoster(
                    kind: MediaKind.movie,
                    images: collection.images,
                    artwork: artwork,
                    width: _posterWidth,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: MergeSemantics(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 4,
                      children: [
                        Semantics(
                          header: true,
                          child: Text(
                            collection.title,
                            style: theme.textTheme.titleMedium,
                          ),
                        ),
                        Text(
                          strings.collectionInLibrary(
                            collection.inLibrary,
                            collection.movies.length,
                          ),
                          style: quiet,
                        ),
                        StateChip(
                          tone: complete ? colors.downloaded : colors.missing,
                          icon: complete
                              ? ItemState.downloaded.stateIcon
                              : ItemState.missing.stateIcon,
                          text: complete
                              ? strings.collectionAllInLibrary
                              : strings.collectionMissingChip(missing),
                        ),
                        MonitoredLine(monitored: collection.monitored),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            MonitorSwitch(
              value: collection.monitored,
              saving: saving,
              onChanged: locked ? null : onMonitor,
            ),
            Text(strings.collectionMonitorHint, style: quiet),
            if (missing > 0 && !collection.monitored)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.info_outline,
                      size: MediaQuery.textScalerOf(context).scale(16),
                    ),
                    const SizedBox(width: 4),
                    Expanded(child: Text(strings.collectionNotMonitoredNote)),
                  ],
                ),
              ),
            if (missing > 0 && collection.monitored)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(_target, _target),
                  ),
                  onPressed: saving || locked ? null : onAdd,
                  icon: const Icon(Icons.add),
                  label: Text(strings.collectionAddMissing(missing)),
                ),
              ),
            _Movies(movies: collection.movies, onOpen: onOpen),
          ],
        ),
      ),
    );
  }
}

class _Movies extends StatelessWidget {
  const _Movies({required this.movies, required this.onOpen});

  final List<CollectionMovie> movies;

  final ValueChanged<CollectionMovie>? onOpen;

  @override
  Widget build(BuildContext context) {
    final strings = RadarrLocalizations.of(context);
    if (movies.isEmpty) return const SizedBox.shrink();
    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      minTileHeight: _target,
      title: Text('${strings.collectionMoviesHeading} (${movies.length})'),
      children: [
        for (final movie in movies) _MovieRow(movie: movie, onOpen: onOpen),
      ],
    );
  }
}

class _MovieRow extends StatelessWidget {
  const _MovieRow({required this.movie, required this.onOpen});

  final CollectionMovie movie;

  final ValueChanged<CollectionMovie>? onOpen;

  @override
  Widget build(BuildContext context) {
    final strings = RadarrLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = ItemStateColors.ofContext(context);
    final quiet = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final (tone, icon, text) = movie.inLibrary
        ? (
            colors.downloaded,
            ItemState.downloaded.stateIcon,
            strings.collectionMovieInLibrary,
          )
        : movie.excluded
        ? (
            colors.unmonitored,
            ItemState.unmonitored.stateIcon,
            strings.collectionMovieExcluded,
          )
        : (
            colors.missing,
            ItemState.missing.stateIcon,
            strings.collectionMovieMissing,
          );
    final details = [
      if (movie.year case final year?) '$year',
      if (movie.runtimeMinutes case final minutes?)
        strings.collectionMovieRuntime(minutes),
      if (movieStatusLook(context, strings, movie.status) case final look?)
        look.label,
    ].join(', ');
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 4,
      children: [
        Text(movie.title, style: theme.textTheme.bodyLarge),
        if (details.isNotEmpty) Text(details, style: quiet),
        StateChip(tone: tone, icon: icon, text: text),
      ],
    );
    if (!movie.inLibrary) {
      return MergeSemantics(
        child: Padding(padding: const EdgeInsets.only(bottom: 12), child: body),
      );
    }
    return Semantics(
      button: true,
      hint: strings.collectionMovieOpenHint,
      child: InkWell(
        onTap: onOpen == null ? null : () => onOpen!(movie),
        child: Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(
            children: [
              Expanded(child: body),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }
}
