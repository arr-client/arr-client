import 'package:core/core.dart';

final class BazarrSource {
  BazarrSource({
    required this.instanceId,
    required this.provider,
    required this.logger,
  });

  final String instanceId;

  final SubtitleProvider provider;

  final Logger logger;

  ServiceResult<T> guard<T>(
    ServiceResult<T> Function() request, {
    ServiceFailure otherwise = const MalformedResponse(),
  }) async {
    try {
      return await request();
    } catch (error) {
      logger.log(
        LogLevel.error,
        'A Bazarr request failed (${error.runtimeType})',
      );
      return Err(otherwise);
    }
  }
}
