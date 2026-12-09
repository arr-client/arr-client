import 'package:core/core.dart';

import '../adapters/history.dart';
import '../adapters/setup.dart';

final class ProwlarrSource {
  ProwlarrSource({
    required this.instanceId,
    required this.provider,
    required this.history,
    required this.setup,
    required this.logger,
    required this.cache,
  });

  final String instanceId;

  final IndexerSearchProvider provider;

  final ProwlarrHistory history;

  final ProwlarrSetup setup;

  final Logger logger;

  final CacheScope cache;

  ServiceResult<T> guard<T>(
    ServiceResult<T> Function() read, {
    ServiceFailure otherwise = const MalformedResponse(),
  }) async {
    try {
      return await read();
    } catch (error) {
      logger.log(
        LogLevel.error,
        'A Prowlarr request failed (${error.runtimeType})',
      );
      return Err(otherwise);
    }
  }
}
