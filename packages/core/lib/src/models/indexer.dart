import 'download_protocol.dart';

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
  });

  final int id;

  final String name;

  final DownloadProtocol protocol;

  final bool enabled;

  final DateTime? failureUntil;

  final DateTime? lastFailure;

  final bool failuresRead;

  final bool supportsPagination;
}
