import 'dart:convert';
import 'dart:io';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:yaml/yaml.dart';

final _keptComment = RegExp(
  r'^//\s*(ignore:|ignore_for_file\b|dart format (off|on)\b|'
  r'coverage:ignore-(line|start|end|file)\b|@dart\s*=)',
);

const _closers = {')', ']', '}'};

Future<void> main(List<String> args) async {
  if (args.length != 2) {
    stderr.writeln(
      'usage: dart run tool/verify_strip.dart BEFORE_DIR AFTER_DIR',
    );
    exit(2);
  }
  final before = Directory(args[0]);
  final after = Directory(args[1]);
  final failures = <String>[];
  var dart = 0;
  var yaml = 0;
  for (final entity in before.listSync(recursive: true)) {
    if (entity is! File) continue;
    final relative = entity.path.substring(before.path.length + 1);
    final other = File('${after.path}/$relative');
    if (!other.existsSync()) continue;
    if (relative.endsWith('.dart')) {
      dart++;
      _compareDart(
        relative,
        entity.readAsStringSync(),
        other.readAsStringSync(),
        failures,
      );
    } else if (relative.endsWith('.yml') || relative.endsWith('.yaml')) {
      yaml++;
      _compareYaml(
        relative,
        entity.readAsStringSync(),
        other.readAsStringSync(),
        failures,
      );
    }
  }
  failures.forEach(stdout.writeln);
  stdout.writeln(
    'Compared $dart Dart and $yaml YAML files; ${failures.length} differ.',
  );
  exit(failures.isEmpty ? 0 : 1);
}

List<String> _tokens(String source, List<String> comments) {
  final unit = parseString(content: source, throwIfDiagnostics: false).unit;
  final tokens = <String>[];
  Token? token = unit.beginToken;
  while (token != null && token.type != TokenType.EOF) {
    Token? comment = token.precedingComments;
    while (comment != null) {
      comments.add(comment.lexeme);
      comment = comment.next;
    }
    tokens.add(token.lexeme);
    token = token.next;
  }
  return tokens;
}

List<String> _withoutTrailingCommas(List<String> tokens) {
  final result = <String>[];
  for (var i = 0; i < tokens.length; i++) {
    if (tokens[i] == ',' &&
        i + 1 < tokens.length &&
        _closers.contains(tokens[i + 1])) {
      continue;
    }
    result.add(tokens[i]);
  }
  return result;
}

void _compareDart(
  String path,
  String before,
  String after,
  List<String> failures,
) {
  final oldComments = <String>[];
  final newComments = <String>[];
  final oldTokens = _withoutTrailingCommas(_tokens(before, oldComments));
  final newTokens = _withoutTrailingCommas(_tokens(after, newComments));
  if (oldTokens.length != newTokens.length) {
    failures.add(
      '$path: ${oldTokens.length} tokens before, ${newTokens.length} after',
    );
    return;
  }
  for (var i = 0; i < oldTokens.length; i++) {
    if (oldTokens[i] != newTokens[i]) {
      failures.add(
        '$path: token $i is ${oldTokens[i]} before and ${newTokens[i]} after',
      );
      return;
    }
  }
  for (final comment in newComments) {
    if (!_keptComment.hasMatch(comment)) {
      failures.add('$path: comment remains: $comment');
      return;
    }
  }
  final keptBefore = oldComments.where(_keptComment.hasMatch).toList();
  final keptAfter = newComments.where(_keptComment.hasMatch).toList();
  if (keptBefore.join('\n') != keptAfter.join('\n')) {
    failures.add('$path: functional comments changed');
  }
}

Object? _plain(Object? node) {
  if (node is YamlMap) {
    return {for (final e in node.entries) '${e.key}': _plain(e.value)};
  }
  if (node is YamlList) return [for (final e in node) _plain(e)];
  if (node is String) {
    return node
        .split('\n')
        .map(
          (l) => l
              .replaceFirst(RegExp(r'(^|\s)#.*$'), '')
              .replaceFirst(RegExp(r'^\s*//.*$'), ''),
        )
        .join(' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }
  return node;
}

void _compareYaml(
  String path,
  String before,
  String after,
  List<String> failures,
) {
  try {
    final a = jsonEncode(_plain(loadYaml(before)));
    final b = jsonEncode(_plain(loadYaml(after)));
    if (a != b) failures.add('$path: parsed data differs');
  } on Object catch (e) {
    failures.add('$path: does not parse: $e');
  }
}
