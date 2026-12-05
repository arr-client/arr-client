import '../network/service_response.dart';

final class ApiKeyHeader {
  const ApiKeyHeader(
    this.name, {
    this.prefix = '',
    this.rejectionStatus,
    this.check,
  });

  final String name;

  final String prefix;

  final int? rejectionStatus;

  final ApiKeyCheck? check;
}

final class ApiKeyCheck {
  const ApiKeyCheck({required this.path, required this.refuses});

  final String path;

  final bool Function(ServiceResponse response) refuses;
}
