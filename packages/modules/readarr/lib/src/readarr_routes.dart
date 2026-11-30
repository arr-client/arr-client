/// Where the module's screens are, under `/instances/:instanceId/`.
library;

import 'package:core/core.dart';

/// The router pattern of an author.
const authorPath = 'readarr/authors/:authorId';

/// The router pattern of a book.
const bookPath = 'readarr/books/:bookId';

/// The screen of the author or book [ref].
ModuleRoute itemRoute(ItemRef ref) => switch (ref.kind) {
  MediaKind.author => ModuleRoute(
    instanceId: ref.instanceId,
    path: 'readarr/authors/${ref.remoteId}',
  ),
  MediaKind.book => ModuleRoute(
    instanceId: ref.instanceId,
    path: 'readarr/books/${ref.remoteId}',
  ),
  _ => throw ArgumentError.value(ref.kind, 'kind', 'no screen of Readarr'),
};
