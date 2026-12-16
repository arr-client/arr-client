import 'availability.dart';
import 'discovery_ref.dart';
import 'request_status.dart';

final class TitleRequestEntry {
  const TitleRequestEntry({
    required this.status,
    required this.is4k,
    required this.requester,
  });

  final RequestStatus status;

  final bool is4k;

  final String requester;
}

final class TitleRequests {
  const TitleRequests({
    required this.ref,
    required this.availability,
    required this.availability4k,
    this.entries = const [],
  });

  final DiscoveryRef ref;

  final Availability availability;

  final Availability availability4k;

  final List<TitleRequestEntry> entries;

  bool get isEmpty => entries.isEmpty;

  TitleRequestEntry? newest({required bool is4k}) {
    for (final entry in entries) {
      if (entry.is4k == is4k) return entry;
    }
    return null;
  }
}
