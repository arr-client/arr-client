import 'health_level.dart';

final class HealthIssue {
  const HealthIssue({
    required this.source,
    required this.level,
    required this.message,
    this.helpUrl,
  });

  final String source;

  final HealthLevel level;

  final String message;

  final Uri? helpUrl;

  String? get messageKey => _key.hasMatch(message) ? message : null;

  static final _key = RegExp(r'^[A-Z][A-Za-z0-9]*(Check|Message)[A-Za-z0-9]*$');
}
