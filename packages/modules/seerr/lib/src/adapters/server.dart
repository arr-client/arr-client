library;

import 'package:core/core.dart';

import '../api/probe.dart';

final class SeerrServer {
  const SeerrServer._(this._product, this._numbers);

  factory SeerrServer.of(ProbeSnapshot? probe) => SeerrServer._(
    probe?.product ?? 'Seerr',
    probe == null ? null : releaseNumbers(probe.version),
  );

  final String _product;

  final String? _numbers;

  bool _since(String version) {
    final numbers = _numbers;
    return numbers == null || compareVersions(numbers, version) >= 0;
  }

  bool get _recent => switch (_product) {
    'Overseerr' => false,
    'Jellyseerr' => _since('2.6.0'),
    _ => true,
  };

  bool get ranksDiscovery => switch (_product) {
    'Overseerr' => _since('1.33.0'),
    'Jellyseerr' => _since('2.0.0'),
    _ => true,
  };

  bool get narrowsRequestsByType => switch (_product) {
    'Overseerr' => false,
    'Jellyseerr' => _since('2.6.0'),
    _ => true,
  };

  bool get ordersRequestsBothWays => switch (_product) {
    'Overseerr' => false,
    'Jellyseerr' => _since('2.2.0'),
    _ => true,
  };

  String proxiedPoster(String size, String path) =>
      'imageproxy/${_recent ? 'tmdb/' : ''}t/p/$size$path';

  Availability availability(Object? number) => switch (number) {
    2 => Availability.pending,
    3 => Availability.processing,
    4 => Availability.partial,
    5 => Availability.available,
    6 when _product != 'Overseerr' => Availability.blocklisted,
    6 when _since('1.35.0') => Availability.deleted,
    7 when _recent => Availability.deleted,
    _ => Availability.unknown,
  };
}
