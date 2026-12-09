library;

import 'package:core/core.dart';

const authorPath = 'readarr/authors/:authorId';

const bookPath = 'readarr/books/:bookId';

const unmappedPath = 'readarr/unmapped';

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
