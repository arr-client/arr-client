library;

import 'package:material_ui/material_ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import 'book_discover_page.dart';
import 'import_list_view.dart';
import 'music_discover_page.dart';
import 'series_discover_view.dart';

enum _Shelf { movies, shows, music, books }

class LibraryDiscoverTab extends StatefulWidget {
  const LibraryDiscoverTab({
    this.moviesId,
    this.showsId,
    this.musicId,
    this.booksId,
    super.key,
  });

  final String? moviesId;

  final String? showsId;

  final String? musicId;

  final String? booksId;

  @override
  State<LibraryDiscoverTab> createState() => _LibraryDiscoverTabState();
}

class _LibraryDiscoverTabState extends State<LibraryDiscoverTab> {
  _Shelf? _shelf;

  String? _idOf(_Shelf shelf) => switch (shelf) {
    _Shelf.movies => widget.moviesId,
    _Shelf.shows => widget.showsId,
    _Shelf.music => widget.musicId,
    _Shelf.books => widget.booksId,
  };

  Widget _bodyOf(_Shelf shelf, String id) => switch (shelf) {
    _Shelf.movies => ImportListMoviesBody(key: ValueKey(id), instanceId: id),
    _Shelf.shows => SeriesDiscoverBody(key: ValueKey(id), instanceId: id),
    _Shelf.music => MusicDiscoverBody(key: ValueKey(id), instanceId: id),
    _Shelf.books => BookDiscoverBody(key: ValueKey(id), instanceId: id),
  };

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final offered = [
      for (final shelf in _Shelf.values)
        if (_idOf(shelf) != null) shelf,
    ];
    final current = offered.contains(_shelf) ? _shelf! : offered.first;
    final body = _bodyOf(current, _idOf(current)!);
    if (offered.length == 1) return body;
    final labels = {
      _Shelf.movies: (Icons.movie_outlined, strings.tabMovies),
      _Shelf.shows: (Icons.tv_outlined, strings.tabSeries),
      _Shelf.music: (Icons.library_music_outlined, strings.tabMusic),
      _Shelf.books: (Icons.menu_book_outlined, strings.tabBooks),
    };
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(8),
          child: Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final shelf in offered)
                ChoiceChip(
                  avatar: Icon(
                    shelf == current ? Icons.check : labels[shelf]!.$1,
                  ),
                  avatarBoxConstraints: BoxConstraints.tightFor(
                    width: 24,
                    height: 24,
                  ),
                  padding: EdgeInsets.zero,
                  labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                  label: Text(labels[shelf]!.$2),
                  selected: shelf == current,
                  showCheckmark: false,
                  onSelected: (_) => setState(() => _shelf = shelf),
                ),
            ],
          ),
        ),
        Expanded(child: body),
      ],
    );
  }
}
