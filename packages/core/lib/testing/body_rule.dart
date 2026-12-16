import 'dart:convert';

import '../src/network/request_body.dart';
import 'param_rule.dart';

sealed class BodyRule {
  const BodyRule();

  const factory BodyRule.none() = _NoBody;

  const factory BodyRule.json() = _AnyJson;

  const factory BodyRule.jsonObject(
    Map<String, ParamRule> fields, {
    bool closed,
    Map<String, BodyRule> items,
  }) = _JsonObject;

  const factory BodyRule.jsonObjects(
    Map<String, ParamRule> fields, {
    bool closed,
  }) = _JsonObjects;

  const factory BodyRule.form(Map<String, ParamRule> fields) = _Form;

  const factory BodyRule.multipart(
    Map<String, ParamRule> fields, {
    required String fileField,
    required Set<String> fileExtensions,
  }) = _Multipart;

  bool permits(RequestBody? body);
}

final class _NoBody extends BodyRule {
  const _NoBody();

  @override
  bool permits(RequestBody? body) => body == null;
}

final class _AnyJson extends BodyRule {
  const _AnyJson();

  @override
  bool permits(RequestBody? body) => body is JsonBody;
}

final class _JsonObject extends BodyRule {
  const _JsonObject(this.fields, {this.closed = false, this.items = const {}});

  final Map<String, ParamRule> fields;
  final bool closed;
  final Map<String, BodyRule> items;

  @override
  bool permits(RequestBody? body) {
    if (body is! JsonBody) return false;
    return permitsSent(_asSent(body.value));
  }

  bool permitsSent(Object? sent) {
    if (sent is! Map<String, Object?>) return false;
    if (closed && !sent.keys.every(fields.containsKey)) return false;

    final lowerCased = {for (final name in fields.keys) name.toLowerCase()};
    final disguised = sent.keys.any(
      (name) =>
          !fields.containsKey(name) && lowerCased.contains(name.toLowerCase()),
    );
    return !disguised &&
        items.entries.every(
          (item) => _itemsPermitted(sent[item.key], item.value),
        ) &&
        fields.entries.every((field) {
          if (!sent.containsKey(field.key)) return !field.value.required;
          return switch (sent[field.key]) {
            final String value => field.value.permits([value]),
            final num value => field.value.permits(['$value']),
            final bool value => field.value.permits(['$value']),
            final other =>
              field.value.values == null &&
                  field.value.accepts == null &&
                  (!field.value.nonEmpty || _holdsSomething(other)),
          };
        });
  }

  static bool _itemsPermitted(Object? sent, BodyRule rule) =>
      sent == null ||
      (rule is _JsonObject &&
          sent is List<Object?> &&
          sent.every(rule.permitsSent));

  static bool _holdsSomething(Object? value) => switch (value) {
    final List<Object?> list =>
      list.isNotEmpty &&
          list.every(
            (item) => item != null && !(item is String && item.trim().isEmpty),
          ),
    final Map<Object?, Object?> map => map.isNotEmpty,
    _ => false,
  };

  static Object? _asSent(Object? value) {
    try {
      return jsonDecode(jsonEncode(value));
    } on JsonUnsupportedObjectError {
      return null;
    }
  }
}

final class _JsonObjects extends BodyRule {
  const _JsonObjects(this.fields, {this.closed = false});

  final Map<String, ParamRule> fields;
  final bool closed;

  @override
  bool permits(RequestBody? body) {
    if (body is! JsonBody) return false;
    final sent = _JsonObject._asSent(body.value);
    final rule = _JsonObject(fields, closed: closed);
    return sent is List<Object?> &&
        sent.isNotEmpty &&
        sent.every(rule.permitsSent);
  }
}

final class _Form extends BodyRule {
  const _Form(this.fields);

  final Map<String, ParamRule> fields;

  @override
  bool permits(RequestBody? body) =>
      body is FormBody &&
      ParamRule.permitsAll(fields, {
        for (final field in body.fields.entries) field.key: [field.value],
      });
}

final class _Multipart extends BodyRule {
  const _Multipart(
    this.fields, {
    required this.fileField,
    required this.fileExtensions,
  });

  final Map<String, ParamRule> fields;
  final String fileField;
  final Set<String> fileExtensions;

  @override
  bool permits(RequestBody? body) {
    if (body is! MultipartBody) return false;
    final file = body.file;
    final name = file.filename.toLowerCase();
    return file.field == fileField &&
        !fields.containsKey(fileField) &&
        file.bytes.isNotEmpty &&
        fileExtensions.any(name.endsWith) &&
        ParamRule.permitsAll(fields, {
          for (final field in body.fields.entries) field.key: [field.value],
        });
  }
}
