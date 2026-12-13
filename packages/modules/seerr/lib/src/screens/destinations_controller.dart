library;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../adapters/destinations.dart';
import 'seerr_source.dart';

typedef DestinationsKey = ({
  SeerrSource source,
  DiscoveryMediaType type,
  bool is4k,
});

final destinationsProvider = FutureProvider.autoDispose
    .family<Result<List<DestinationServer>, ServiceFailure>, DestinationsKey>(
      (ref, key) => key.source.guard(
        () => key.source.destinations.servers(key.type, is4k: key.is4k),
      ),
    );
