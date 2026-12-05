import 'package:core/core.dart';

final class ProwlarrSource {
  ProwlarrSource({
    required this.instanceId,
    required this.provider,
    required this.logger,
  });

  final String instanceId;

  final IndexerSearchProvider provider;

  final Logger logger;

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
