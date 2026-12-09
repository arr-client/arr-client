import 'support.dart';

const booksRoot = '/books';

extension UnmappedServer on FakeReadarr {
  void holdUnmapped([String version = recordedVersion]) {
    unmappedRoots = [
      {...records('unmapped_rootfolder', version).single, 'path': booksRoot},
    ];
    unmapped = [
      for (final (index, file) in records('unmapped_files', version).indexed)
        {...file, 'path': '$booksRoot/loose/file ${index + 1}.epub'},
    ];
  }

  void calibreRoot([Object? flag = true]) {
    final root = {...unmappedRoots!.single}..remove('isCalibreLibrary');
    unmappedRoots = [
      {...root, 'isCalibreLibrary': ?flag},
    ];
  }

  void writeTags({
    String audio = 'no',
    String books = 'newFiles',
    bool? scrub,
  }) {
    metadataProvider = {
      ...metadataProvider,
      'writeAudioTags': audio,
      'writeBookTags': books,
      'scrubAudioTags': ?scrub,
    };
  }

  void importUnmapped(int id, int bookId) {
    final file = byId(unmapped, id);
    unmapped.remove(file);
    bookFiles.add({...file, 'bookId': bookId, 'authorId': 1});
  }
}
