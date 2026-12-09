import 'download_protocol.dart';

enum IndexerPrivacy { public, semiPrivate, private, unknown }

enum IndexerContent { movies, tv, audio, books }

final class Indexer {
  const Indexer({
    required this.id,
    required this.name,
    required this.protocol,
    required this.enabled,
    this.failureUntil,
    this.lastFailure,
    this.failuresRead = true,
    this.supportsPagination = false,
    this.privacy = IndexerPrivacy.unknown,
    this.priority,
    this.content = const {},
  });

  final int id;

  final String name;

  final DownloadProtocol protocol;

  final bool enabled;

  final DateTime? failureUntil;

  final DateTime? lastFailure;

  final bool failuresRead;

  final bool supportsPagination;

  final IndexerPrivacy privacy;

  final int? priority;

  final Set<IndexerContent> content;
}
