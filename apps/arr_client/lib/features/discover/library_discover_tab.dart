library;

import 'package:material_ui/material_ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import 'import_list_view.dart';
import 'music_discover_page.dart';
import 'series_discover_view.dart';

enum _Shelf { movies, shows, music }

class LibraryDiscoverTab extends StatefulWidget {
  const LibraryDiscoverTab({
    this.moviesId,
    this.showsId,
    this.musicId,
    super.key,
  });

  final String? moviesId;

  final String? showsId;

  final String? musicId;

  @override
  State<LibraryDiscoverTab> createState() => _LibraryDiscoverTabState();
}

class _LibraryDiscoverTabState extends State<LibraryDiscoverTab> {
  _Shelf? _picked;

  Widget _body(_Shelf shelf) => switch (shelf) {
    _Shelf.movies => ImportListMoviesBody(
      key: ValueKey(widget.moviesId),
      instanceId: widget.moviesId!,
    ),
    _Shelf.shows => SeriesDiscoverBody(
      key: ValueKey(widget.showsId),
      instanceId: widget.showsId!,
    ),
    _Shelf.music => MusicDiscoverBody(
      key: ValueKey(widget.musicId),
      instanceId: widget.musicId!,
    ),
  };

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final offered = [
      if (widget.moviesId != null) _Shelf.movies,
      if (widget.showsId != null) _Shelf.shows,
      if (widget.musicId != null) _Shelf.music,
    ];
    final shelf = offered.contains(_picked) ? _picked! : offered.first;
    if (offered.length == 1) return _body(shelf);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(8),
          child: SegmentedButton<_Shelf>(
            segments: [
              for (final entry in offered)
                switch (entry) {
                  _Shelf.movies => ButtonSegment(
                    value: entry,
                    icon: const Icon(Icons.movie_outlined),
                    label: Text(strings.tabMovies),
                  ),
                  _Shelf.shows => ButtonSegment(
                    value: entry,
                    icon: const Icon(Icons.tv_outlined),
                    label: Text(strings.tabSeries),
                  ),
                  _Shelf.music => ButtonSegment(
                    value: entry,
                    icon: const Icon(Icons.library_music_outlined),
                    label: Text(strings.tabMusic),
                  ),
                },
            ],
            selected: {shelf},
            onSelectionChanged: (picked) =>
                setState(() => _picked = picked.first),
          ),
        ),
        Expanded(child: _body(shelf)),
      ],
    );
  }
}
