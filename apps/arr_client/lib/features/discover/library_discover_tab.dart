library;

import 'package:material_ui/material_ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import 'import_list_view.dart';
import 'music_discover_page.dart';

enum _Shelf { movies, music }

class LibraryDiscoverTab extends StatefulWidget {
  const LibraryDiscoverTab({this.moviesId, this.musicId, super.key});

  final String? moviesId;

  final String? musicId;

  @override
  State<LibraryDiscoverTab> createState() => _LibraryDiscoverTabState();
}

class _LibraryDiscoverTabState extends State<LibraryDiscoverTab> {
  _Shelf _shelf = _Shelf.movies;

  @override
  Widget build(BuildContext context) {
    final movies = widget.moviesId;
    final music = widget.musicId;
    if (movies != null && music != null) {
      final strings = AppLocalizations.of(context);
      return Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(8),
            child: SegmentedButton<_Shelf>(
              segments: [
                ButtonSegment(
                  value: _Shelf.movies,
                  icon: const Icon(Icons.movie_outlined),
                  label: Text(strings.tabMovies),
                ),
                ButtonSegment(
                  value: _Shelf.music,
                  icon: const Icon(Icons.library_music_outlined),
                  label: Text(strings.tabMusic),
                ),
              ],
              selected: {_shelf},
              onSelectionChanged: (picked) =>
                  setState(() => _shelf = picked.first),
            ),
          ),
          Expanded(
            child: _shelf == _Shelf.movies
                ? ImportListMoviesBody(
                    key: ValueKey(movies),
                    instanceId: movies,
                  )
                : MusicDiscoverBody(key: ValueKey(music), instanceId: music),
          ),
        ],
      );
    }
    if (movies != null) {
      return ImportListMoviesBody(key: ValueKey(movies), instanceId: movies);
    }
    return MusicDiscoverBody(key: ValueKey(music), instanceId: music!);
  }
}
