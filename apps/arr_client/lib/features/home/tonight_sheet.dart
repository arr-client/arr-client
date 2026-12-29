library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import '../calendar/service_answer.dart';
import '../calendar/today.dart';
import 'explore_data.dart';
import 'library_suggestions.dart';
import 'tonight_length.dart';
import 'tonight_pick.dart';

typedef TonightArtwork = ArtworkLoader? Function(String instanceId);

enum TonightSource { fresh, library }

const tonightLibraryPage = 4;

Future<void> showTonightSheet(
  BuildContext context, {
  required List<TonightPick> picks,
  required TonightArtwork artworkOf,
  required void Function(TonightPick pick) onOpen,
  required int seed,
  TonightSource source = TonightSource.fresh,
  VoidCallback? onDiscover,
  VoidCallback? onLibrary,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  builder: (context) => TonightSheet(
    picks: picks,
    source: source,
    artworkOf: artworkOf,
    seed: seed,
    onOpen: (pick) {
      Navigator.of(context).pop();
      onOpen(pick);
    },
    onDiscover: onDiscover == null
        ? null
        : () {
            Navigator.of(context).pop();
            onDiscover();
          },
    onLibrary: onLibrary == null
        ? null
        : () {
            Navigator.of(context).pop();
            onLibrary();
          },
  ),
);

class TonightSheet extends ConsumerStatefulWidget {
  const TonightSheet({
    required this.picks,
    required this.artworkOf,
    required this.onOpen,
    required this.seed,
    this.source = TonightSource.fresh,
    this.onDiscover,
    this.onLibrary,
    super.key,
  });

  final List<TonightPick> picks;

  final TonightSource source;

  final TonightArtwork artworkOf;

  final void Function(TonightPick pick) onOpen;

  final int seed;

  final VoidCallback? onDiscover;

  final VoidCallback? onLibrary;

  @override
  ConsumerState<TonightSheet> createState() => _TonightSheetState();
}

class _TonightSheetState extends ConsumerState<TonightSheet> {
  late var _source = widget.source;
  var _kind = TonightKind.all;
  var _length = TonightLength.any;
  var _availableOnly = true;
  var _step = 0;

  void _clear() => setState(() {
    _kind = TonightKind.all;
    _availableOnly = false;
    _step = 0;
  });

  void _clearLibrary() => setState(() {
    _kind = TonightKind.all;
    _length = TonightLength.any;
    _step = 0;
  });

  @override
  void initState() {
    super.initState();
    if (_source == TonightSource.library) scheduleMicrotask(_reread);
  }

  void _reread() {
    if (mounted && ref.read(libraryHeldProvider.exists)) {
      unawaited(ref.read(libraryHeldProvider.notifier).reload());
    }
  }

  void _choose(TonightSource source) {
    if (source == TonightSource.library) _reread();
    setState(() {
      _source = source;
      _length = TonightLength.any;
      _step = 0;
      if (source == TonightSource.library &&
          (_kind == TonightKind.music || _kind == TonightKind.books)) {
        _kind = TonightKind.all;
      }
    });
  }

  TonightPick _pickOf(LibraryCandidate candidate, DateTime now) {
    final item = candidate.item;
    return TonightPick(
      instanceId: candidate.instanceId,
      itemRef: item.ref,
      title: item.title,
      images: item.images,
      reason: TonightReason.addedDaysAgo,
      available: true,
      fromImport: false,
      days: libraryAddedDaysAgo(item, now) ?? 0,
    );
  }

  String _kindLabel(AppLocalizations strings, TonightKind kind) =>
      switch (kind) {
        TonightKind.all => strings.tonightKindAll,
        TonightKind.movies => strings.tonightKindMovies,
        TonightKind.series => strings.tonightKindSeries,
        TonightKind.music => strings.tonightKindMusic,
        TonightKind.books => strings.tonightKindBooks,
      };

  String _sourceLabel(AppLocalizations strings, TonightSource source) =>
      switch (source) {
        TonightSource.fresh => strings.tonightSourceNew,
        TonightSource.library => strings.tonightSourceLibrary,
      };

  List<Widget> _fresh(AppLocalizations strings) {
    final shown = tonightFiltered(
      widget.picks,
      kind: _kind,
      availableOnly: _availableOnly,
    );
    final suggestions = tonightSuggestions(shown, step: _step);
    final filtered = _kind != TonightKind.all || _availableOnly;
    return [
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(strings.tonightDownloadedOnly),
        value: _availableOnly,
        onChanged: (value) => setState(() {
          _availableOnly = value;
          _step = 0;
        }),
      ),
      const SizedBox(height: 8),
      if (suggestions.isEmpty)
        _Empty(
          onClear: filtered ? _clear : null,
          onDiscover: widget.onDiscover,
          onLibrary: () {
            _kind = TonightKind.all;
            _choose(TonightSource.library);
          },
        )
      else ...[
        for (final (index, pick) in suggestions.indexed)
          _Suggestion(
            key: ValueKey(('pick', pick.instanceId, pick.itemRef)),
            pick: pick,
            artwork: widget.artworkOf(pick.instanceId),
            lead: index == 0,
            onTap: () => widget.onOpen(pick),
          ),
        if (shown.length > 1)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: FilledButton.tonal(
              style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
              onPressed: () => setState(() => _step++),
              child: Text(strings.tonightSomethingElse),
            ),
          ),
      ],
    ];
  }

  String _lengthLabel(AppLocalizations strings, TonightLength length) {
    String minutes(int value) =>
        formatDuration(context, Duration(minutes: value));
    return switch (length) {
      TonightLength.any => strings.tonightLengthAny,
      TonightLength.short => strings.tonightLengthShort(
        minutes(exploreShortBelow),
      ),
      TonightLength.long => strings.tonightLengthLong(
        minutes(exploreLongAbove),
      ),
      TonightLength.episodes => strings.tonightLengthEpisodes(
        minutes(tonightShortEpisodeBelow),
      ),
    };
  }

  List<Widget> _lengthRow(
    AppLocalizations strings,
    List<TonightLength> choices,
    TonightLength length,
  ) {
    if (choices.isEmpty) return const [];
    return [
      const SizedBox(height: 8),
      SectionHeading(strings.tonightLengthHeading),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final choice in choices)
            WrappingChip.choice(
              key: ValueKey(('length', choice)),
              label: _lengthLabel(strings, choice),
              selected: length == choice,
              onSelected: (_) => setState(() {
                _length = choice;
                _step = 0;
              }),
            ),
        ],
      ),
    ];
  }

  List<Widget> _library(AppLocalizations strings) {
    final answers = ref.watch(libraryHeldProvider);
    final now = ref.read(clockProvider)();
    final saved = <LibraryCandidate>[];
    final readAts = <DateTime>[];
    ServiceFailure? failure;
    var reading = false;
    for (final answer in answers ?? const <ServiceAnswer<SavedItem>>[]) {
      final value = answer.value;
      if (value == null) {
        if (answer.loading) reading = true;
        failure ??= answer.failure;
        continue;
      }
      failure ??= answer.failure;
      for (final entry in value) {
        saved.add((instanceId: answer.instanceId, item: entry.item));
        readAts.add(entry.readAt);
      }
    }
    void retry() => unawaited(ref.read(libraryHeldProvider.notifier).reload());
    if (saved.isEmpty) {
      if (reading) return [_Reading(label: strings.tonightLibraryReading)];
      if (failure != null) {
        return [
          QuietReadFailure(
            failure: failure,
            heading: strings.tonightLibraryReadLine,
            onRetry: retry,
          ),
        ];
      }
      return [
        _LibraryEmpty(
          title: strings.tonightLibrarySavedTitle,
          body: strings.tonightLibrarySavedBody,
          onLibrary: widget.onLibrary,
          onClear: null,
        ),
      ];
    }
    final candidates = tonightLibrary(saved, seed: widget.seed, kind: _kind);
    final choices = tonightLengthChoices([
      for (final candidate in candidates) candidate.item,
    ]);
    final length = _length;
    final held = [
      for (final candidate in candidates)
        if (tonightLengthAdmits(candidate.item, length)) candidate,
    ];
    final shown = tonightSuggestions(
      held,
      step: _step * tonightLibraryPage,
      limit: tonightLibraryPage,
    );
    final oldest = readAts.reduce((a, b) => a.isBefore(b) ? a : b);
    final lengthRow = _lengthRow(strings, choices, length);
    if (shown.isEmpty) {
      final byLength = length != TonightLength.any;
      return [
        ...lengthRow,
        _LibraryEmpty(
          title: byLength
              ? strings.tonightLengthNoneTitle
              : strings.tonightLibraryNoneTitle,
          body: byLength
              ? strings.tonightLengthNoneBody
              : strings.tonightLibraryNoneBody,
          onLibrary: null,
          onClear: byLength || _kind != TonightKind.all ? _clearLibrary : null,
          clearLabel: byLength
              ? strings.tonightClearFilters
              : strings.tonightKindBoth,
        ),
      ];
    }
    return [
      ...lengthRow,
      if (failure != null)
        QuietReadFailure(
          failure: failure,
          heading: strings.tonightLibraryReadLine,
          onRetry: retry,
        ),
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Semantics(
          liveRegion: true,
          container: true,
          child: Text(
            strings.tonightLibraryCount(shown.length, held.length),
            style: CinemaText.reason(context),
          ),
        ),
      ),
      for (final (index, candidate) in shown.indexed)
        _LibraryRow(
          key: ValueKey(('library', candidate.instanceId, candidate.item.ref)),
          item: candidate.item,
          days: libraryAddedDaysAgo(candidate.item, now),
          artwork: widget.artworkOf(candidate.instanceId),
          lead: index == 0,
          onTap: () => widget.onOpen(_pickOf(candidate, now)),
        ),
      if (held.length > tonightLibraryPage)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: FilledButton.tonal(
            style: FilledButton.styleFrom(
              minimumSize: const Size(48, 48),
              tapTargetSize: MaterialTapTargetSize.padded,
            ),
            onPressed: () => setState(() => _step++),
            child: Text(strings.tonightSomethingElse),
          ),
        ),
      Padding(
        padding: const EdgeInsets.only(top: 8),
        child: ReadStamp(readAt: oldest, now: now),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final library = _source == TonightSource.library;
    final kinds = library
        ? const [TonightKind.all, TonightKind.movies, TonightKind.series]
        : TonightKind.values;
    return SingleChildScrollView(
      padding: EdgeInsetsDirectional.fromSTEB(
        pageMargin(context),
        0,
        pageMargin(context),
        24,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              strings.tonightSheetTitle,
              style: CinemaText.railHeading(context),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final source in TonightSource.values)
                WrappingChip.choice(
                  key: ValueKey(('source', source)),
                  label: _sourceLabel(strings, source),
                  selected: _source == source,
                  onSelected: (_) => _choose(source),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final kind in kinds)
                WrappingChip.choice(
                  label: library && kind == TonightKind.all
                      ? strings.tonightKindBoth
                      : _kindLabel(strings, kind),
                  selected: _kind == kind,
                  onSelected: (_) => setState(() {
                    _kind = kind;
                    _length = TonightLength.any;
                    _step = 0;
                  }),
                ),
            ],
          ),
          ...library ? _library(strings) : _fresh(strings),
        ],
      ),
    );
  }
}

class TonightLibraryButton extends StatelessWidget {
  const TonightLibraryButton({required this.onPressed, super.key});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsetsDirectional.fromSTEB(
      pageMargin(context) - 8,
      8,
      pageMargin(context),
      0,
    ),
    child: Align(
      alignment: AlignmentDirectional.centerStart,
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 48),
          tapTargetSize: MaterialTapTargetSize.padded,
        ),
        onPressed: onPressed,
        child: Text(AppLocalizations.of(context).homePickFromLibrary),
      ),
    ),
  );
}

class _Reading extends StatelessWidget {
  const _Reading({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 16),
    child: Semantics(
      liveRegion: true,
      container: true,
      child: Text(label, style: CinemaText.reason(context)),
    ),
  );
}

class _LibraryRow extends StatelessWidget {
  const _LibraryRow({
    required this.item,
    required this.days,
    required this.artwork,
    required this.lead,
    required this.onTap,
    super.key,
  });

  final LibraryItem item;

  final int? days;

  final ArtworkLoader? artwork;

  final bool lead;

  final VoidCallback onTap;

  static const _poster = 56.0;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final added = days;
    final reason = added == null
        ? strings.tonightLibraryHeld
        : added == 0
        ? strings.tonightLibraryAddedToday
        : strings.tonightLibraryAddedDays(added);
    final year = item.year;
    final facts = _facts(context, strings);
    final label = [item.title, ?year?.toString(), reason, ?facts].join(', ');
    return Semantics(
      container: true,
      button: true,
      label: label,
      onTap: onTap,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: _poster,
                  height: _poster * 1.5,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: ArtworkPoster(
                      kind: item.ref.kind,
                      images: item.images,
                      artwork: artwork,
                      width: _poster,
                      title: item.title,
                      typographic: true,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.title,
                        style: lead
                            ? Theme.of(context).textTheme.titleMedium
                            : CinemaText.cardTitle(context),
                      ),
                      if (year != null)
                        Text('$year', style: CinemaText.reason(context)),
                      Text(reason, style: CinemaText.reason(context)),
                      if (facts != null)
                        Text(facts, style: CinemaText.reason(context)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String? _facts(BuildContext context, AppLocalizations strings) {
    final runtime = tonightRuntimeOf(item);
    final genre = tonightGenreOf(item);
    final length = runtime == null
        ? null
        : item is Series
        ? strings.tonightFactEpisodes(formatDuration(context, runtime))
        : formatDuration(context, runtime);
    if (length == null) return genre;
    if (genre == null) return length;
    return strings.tonightFactsJoined(length, genre);
  }
}

class _LibraryEmpty extends StatelessWidget {
  const _LibraryEmpty({
    required this.title,
    required this.body,
    required this.onLibrary,
    required this.onClear,
    this.clearLabel,
  });

  final String title;

  final String body;

  final VoidCallback? onLibrary;

  final VoidCallback? onClear;

  final String? clearLabel;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(title, style: CinemaText.railHeading(context)),
          ),
          const SizedBox(height: 8),
          Text(body, style: CinemaText.reason(context)),
          Wrap(
            spacing: 8,
            children: [
              if (onLibrary != null)
                TextButton(
                  style: TextButton.styleFrom(
                    minimumSize: const Size(48, 48),
                    tapTargetSize: MaterialTapTargetSize.padded,
                  ),
                  onPressed: onLibrary,
                  child: Text(strings.tonightOpenLibrary),
                ),
              if (onClear != null)
                TextButton(
                  style: TextButton.styleFrom(
                    minimumSize: const Size(48, 48),
                    tapTargetSize: MaterialTapTargetSize.padded,
                  ),
                  onPressed: onClear,
                  child: Text(clearLabel ?? strings.tonightKindBoth),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Suggestion extends StatelessWidget {
  const _Suggestion({
    required this.pick,
    required this.artwork,
    required this.lead,
    required this.onTap,
    super.key,
  });

  final TonightPick pick;

  final ArtworkLoader? artwork;

  final bool lead;

  final VoidCallback onTap;

  static const _poster = 56.0;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final reason = tonightReasonText(context, pick);
    final status = pick.available
        ? strings.tonightReady
        : strings.tonightNotReady;
    final icon = pick.available ? Icons.check_circle_outline : Icons.schedule;
    final square = pick.itemRef.kind == MediaKind.album;
    final cover = square || pick.itemRef.kind == MediaKind.book;
    return Semantics(
      container: true,
      button: true,
      label: '${pick.title}, $reason, $status',
      onTap: onTap,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: _poster,
                  height: square ? _poster : _poster * 1.5,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: ArtworkPoster(
                      kind: pick.itemRef.kind,
                      images: pick.images,
                      artwork: artwork,
                      width: _poster,
                      title: cover ? null : pick.title,
                      typographic: !cover,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        pick.title,
                        style: lead
                            ? Theme.of(context).textTheme.titleMedium
                            : CinemaText.cardTitle(context),
                      ),
                      Text(reason, style: CinemaText.reason(context)),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(icon, size: 16),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              status,
                              style: CinemaText.reason(context),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({
    required this.onClear,
    required this.onDiscover,
    required this.onLibrary,
  });

  final VoidCallback? onClear;

  final VoidCallback? onDiscover;

  final VoidCallback onLibrary;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            strings.tonightEmptyTitle,
            style: CinemaText.railHeading(context),
          ),
        ),
        const SizedBox(height: 8),
        Text(strings.tonightEmptyBody, style: CinemaText.reason(context)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            FilledButton.tonal(
              style: FilledButton.styleFrom(
                minimumSize: const Size(48, 48),
                tapTargetSize: MaterialTapTargetSize.padded,
              ),
              onPressed: onLibrary,
              child: Text(strings.tonightSourceLibrary),
            ),
            if (onClear != null)
              TextButton(
                style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                onPressed: onClear,
                child: Text(strings.tonightClearFilters),
              ),
            if (onDiscover != null)
              TextButton(
                style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                onPressed: onDiscover,
                child: Text(strings.tonightOpenDiscover),
              ),
          ],
        ),
      ],
    );
  }
}
