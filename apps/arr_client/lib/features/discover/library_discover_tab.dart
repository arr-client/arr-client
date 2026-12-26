library;

import 'package:material_ui/material_ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import 'book_discover_page.dart';
import 'music_discover_page.dart';

enum _Shelf { music, books }

class LibraryDiscoverTab extends StatefulWidget {
  const LibraryDiscoverTab({this.musicId, this.booksId, super.key});

  final String? musicId;

  final String? booksId;

  @override
  State<LibraryDiscoverTab> createState() => _LibraryDiscoverTabState();
}

class _LibraryDiscoverTabState extends State<LibraryDiscoverTab> {
  _Shelf _shelf = _Shelf.music;

  @override
  Widget build(BuildContext context) {
    final music = widget.musicId;
    final books = widget.booksId;
    if (music != null && books != null) {
      final strings = AppLocalizations.of(context);
      return Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(8),
            child: SegmentedButton<_Shelf>(
              segments: [
                ButtonSegment(
                  value: _Shelf.music,
                  icon: const Icon(Icons.library_music_outlined),
                  label: Text(strings.tabMusic),
                ),
                ButtonSegment(
                  value: _Shelf.books,
                  icon: const Icon(Icons.menu_book_outlined),
                  label: Text(strings.tabBooks),
                ),
              ],
              selected: {_shelf},
              onSelectionChanged: (picked) =>
                  setState(() => _shelf = picked.first),
            ),
          ),
          Expanded(
            child: _shelf == _Shelf.music
                ? MusicDiscoverBody(key: ValueKey(music), instanceId: music)
                : BookDiscoverBody(key: ValueKey(books), instanceId: books),
          ),
        ],
      );
    }
    if (music != null) {
      return MusicDiscoverBody(key: ValueKey(music), instanceId: music);
    }
    return BookDiscoverBody(key: ValueKey(books), instanceId: books!);
  }
}
