import 'dart:collection';
import 'dart:math';

import '../instances/credential.dart';
import 'log_entry.dart';
import 'log_level.dart';
import 'logger.dart';
import 'secret_redactor.dart';

final class DiagnosticLog implements Logger {
  DiagnosticLog({this.capacity = 500, this._clock = DateTime.now})
    : assert(capacity >= 0, 'capacity must not be negative');

  static const maximumTextLength = 4000;

  final int capacity;

  static const _startLength = 6;

  final DateTime Function() _clock;
  final _redactor = SecretRedactor();
  final _entries = Queue<LogEntry>();

  List<LogEntry> get entries => List.unmodifiable(_entries);

  void addSecrets(Iterable<String> secrets) =>
      _drop(_redactor.addSecrets(secrets));

  void addCredential(Credential credential) =>
      _drop(_redactor.addCredential(credential));

  @override
  void log(
    LogLevel level,
    String message, {
    Object? error,
    StackTrace? stackTrace,
  }) {
    _entries.add(
      LogEntry(
        time: _clock(),
        level: level,
        message: _clean(message),
        error: error == null ? null : _clean(_describe(error)),
        stackTrace: stackTrace == null ? null : _clean(_describe(stackTrace)),
      ),
    );
    while (_entries.length > capacity) {
      _entries.removeFirst();
    }
  }

  String export() => _entries.join('\n');

  void clear() => _entries.clear();

  String _clean(String text) {
    final redacted = _redactor.redact(text);
    if (redacted.length <= maximumTextLength) return redacted;
    var end = maximumTextLength;
    if (redacted.codeUnitAt(end - 1) & 0xFC00 == 0xD800) end--;
    return '${redacted.substring(0, end)}...';
  }

  static String _describe(Object error) {
    try {
      if (error is FormatException) return 'FormatException: ${error.message}';
      return error.toString();
    } catch (_) {
      return 'Unprintable ${error.runtimeType}';
    }
  }

  void _drop(Set<String> forms) {
    if (forms.isEmpty) return;
    final starts = {
      for (final form in forms)
        form.substring(0, min(form.length, _startLength)).toLowerCase(),
    };
    _entries.removeWhere((entry) {
      final text = [
        entry.message,
        ?entry.error,
        ?entry.stackTrace,
      ].join('\n').toLowerCase();
      return starts.any(text.contains);
    });
  }
}
