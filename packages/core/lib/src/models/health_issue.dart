import 'health_level.dart';

/// A problem the server reports.
final class HealthIssue {
  /// Creates a [HealthIssue].
  const HealthIssue({
    required this.source,
    required this.level,
    required this.message,
    this.helpUrl,
  });

  /// The part of the server reporting it.
  final String source;

  /// How serious it is.
  final HealthLevel level;

  /// The server's message.
  final String message;

  /// The server's help link.
  final Uri? helpUrl;

  /// The [message] when it is a localisation key rather than a sentence (a
  /// server that did not translate it sends, for example,
  /// `DownloadClientStatusCheckAllClientMessage`), else null. A key is one
  /// token of letters and digits that names a check or a message.
  String? get messageKey => _key.hasMatch(message) ? message : null;

  static final _key = RegExp(r'^[A-Z][A-Za-z0-9]*(Check|Message)[A-Za-z0-9]*$');
}
