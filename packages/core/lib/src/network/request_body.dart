import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

sealed class RequestBody {
  const RequestBody();
}

final class JsonBody extends RequestBody {
  const JsonBody(this.value);

  final Object? value;
}

final class FormBody extends RequestBody {
  const FormBody(this.fields);

  final Map<String, String> fields;
}

final class MultipartFile {
  const MultipartFile({
    required this.field,
    required this.filename,
    required this.bytes,
  });

  final String field;

  final String filename;

  final Uint8List bytes;

  @override
  String toString() => 'MultipartFile($field)';
}

final class MultipartBody extends RequestBody {
  MultipartBody({required this.fields, required this.file, Random? random})
    : boundary = _boundaryAbsentFrom(file.bytes, random ?? _random);

  final Map<String, String> fields;

  final MultipartFile file;

  final String boundary;

  String get contentType => 'multipart/form-data; boundary=$boundary';

  Uint8List encode() {
    final out = BytesBuilder(copy: false);
    for (final MapEntry(:key, :value) in fields.entries) {
      out.add(
        utf8.encode(
          '--$boundary\r\n'
          'Content-Disposition: form-data; name="${_quoted(key)}"\r\n\r\n'
          '$value\r\n',
        ),
      );
    }
    out
      ..add(
        utf8.encode(
          '--$boundary\r\n'
          'Content-Disposition: form-data; name="${_quoted(file.field)}"; '
          'filename="${_quoted(file.filename)}"\r\n'
          'Content-Type: application/octet-stream\r\n\r\n',
        ),
      )
      ..add(file.bytes)
      ..add(utf8.encode('\r\n--$boundary--\r\n'));
    return out.takeBytes();
  }

  @override
  String toString() => 'MultipartBody(${fields.keys.join(', ')})';
}

final _random = Random.secure();

String _boundaryAbsentFrom(Uint8List content, Random random) {
  for (;;) {
    final digits = List.generate(
      32,
      (_) => random.nextInt(16).toRadixString(16),
    ).join();
    final boundary = '----arrclient$digits';
    if (!_contains(content, utf8.encode(boundary))) return boundary;
  }
}

bool _contains(Uint8List content, List<int> needle) {
  final last = content.length - needle.length;
  for (var start = 0; start <= last; start++) {
    var index = 0;
    while (index < needle.length && content[start + index] == needle[index]) {
      index++;
    }
    if (index == needle.length) return true;
  }
  return false;
}

final _unquotable = RegExp(r'["\\\u0000-\u001f\u007f]');

String _quoted(String name) => name.replaceAll(_unquotable, '_');
