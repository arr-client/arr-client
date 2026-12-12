library;

import 'dart:convert';

import 'package:core/core.dart';

final _version = RegExp(r'^v?(\d{1,3}(?:\.\d{1,5}){1,3}[A-Za-z0-9.+-]{0,24})$');

final _library = RegExp(r'^\d{1,3}(?:\.\d{1,5}){0,3}[A-Za-z0-9.+-]{0,24}$');

final _platforms = {'linux', 'windows', 'macos', 'freebsd'};

String? versionText(String text) => _version.firstMatch(text.trim())?[1];

SystemStatus? statusOf({
  required String version,
  String? webApi,
  String? buildInfo,
}) {
  final shown = versionText(version);
  if (shown == null) return null;
  final build = _build(buildInfo);
  final platform = build['platform'];
  return SystemStatus(
    version: shown,
    osName: platform is String && _platforms.contains(platform)
        ? platform
        : null,
    linkedVersions: [
      if (webApi != null && versionText(webApi) != null)
        LinkedVersion('Web API', versionText(webApi)!),
      for (final (name, key) in _libraries)
        if (build[key] case final String value when _library.hasMatch(value))
          LinkedVersion(name, value),
    ],
  );
}

const _libraries = [
  ('Qt', 'qt'),
  ('libtorrent', 'libtorrent'),
  ('Boost', 'boost'),
  ('OpenSSL', 'openssl'),
  ('zlib', 'zlib'),
];

Map<String, Object?> _build(String? text) {
  if (text == null) return const {};
  try {
    return switch (jsonDecode(text)) {
      final Map<String, Object?> map => map,
      _ => const {},
    };
  } on FormatException {
    return const {};
  }
}
