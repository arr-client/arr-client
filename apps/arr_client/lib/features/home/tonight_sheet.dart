library;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import 'tonight_pick.dart';

typedef TonightArtwork = ArtworkLoader? Function(String instanceId);

Future<void> showTonightSheet(
  BuildContext context, {
  required List<TonightPick> picks,
  required TonightArtwork artworkOf,
  required void Function(TonightPick pick) onOpen,
  VoidCallback? onDiscover,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  builder: (context) => TonightSheet(
    picks: picks,
    artworkOf: artworkOf,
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
  ),
);

class TonightSheet extends StatefulWidget {
  const TonightSheet({
    required this.picks,
    required this.artworkOf,
    required this.onOpen,
    this.onDiscover,
    super.key,
  });

  final List<TonightPick> picks;

  final TonightArtwork artworkOf;

  final void Function(TonightPick pick) onOpen;

  final VoidCallback? onDiscover;

  @override
  State<TonightSheet> createState() => _TonightSheetState();
}

class _TonightSheetState extends State<TonightSheet> {
  var _kind = TonightKind.all;
  var _availableOnly = true;
  var _step = 0;

  void _clear() => setState(() {
    _kind = TonightKind.all;
    _availableOnly = false;
    _step = 0;
  });

  String _kindLabel(AppLocalizations strings, TonightKind kind) =>
      switch (kind) {
        TonightKind.all => strings.tonightKindAll,
        TonightKind.movies => strings.tonightKindMovies,
        TonightKind.series => strings.tonightKindSeries,
        TonightKind.music => strings.tonightKindMusic,
        TonightKind.books => strings.tonightKindBooks,
      };

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final shown = tonightFiltered(
      widget.picks,
      kind: _kind,
      availableOnly: _availableOnly,
    );
    final suggestions = tonightSuggestions(shown, step: _step);
    final filtered = _kind != TonightKind.all || _availableOnly;
    return SingleChildScrollView(
      padding: const EdgeInsetsDirectional.fromSTEB(
        PosterRail.margin,
        0,
        PosterRail.margin,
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
              for (final kind in TonightKind.values)
                ChoiceChip(
                  label: Text(_kindLabel(strings, kind)),
                  selected: _kind == kind,
                  onSelected: (_) => setState(() {
                    _kind = kind;
                    _step = 0;
                  }),
                ),
            ],
          ),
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
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(48, 48),
                  ),
                  onPressed: () => setState(() => _step++),
                  child: Text(strings.tonightSomethingElse),
                ),
              ),
          ],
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
  const _Empty({required this.onClear, required this.onDiscover});

  final VoidCallback? onClear;

  final VoidCallback? onDiscover;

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
        Wrap(
          spacing: 8,
          children: [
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
