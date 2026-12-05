final class ModuleRoute {
  const ModuleRoute({
    required this.instanceId,
    required this.path,
    this.query = const {},
  });

  final String instanceId;

  final String path;

  final Map<String, String> query;

  String get location => Uri(
    path: '/instances/$instanceId/$path',
    queryParameters: query.isEmpty ? null : query,
  ).toString();
}
