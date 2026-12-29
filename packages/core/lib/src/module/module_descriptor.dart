import 'package:flutter/widgets.dart';

import '../instances/auth_kind.dart';
import 'api_key_header.dart';
import 'auth_note.dart';
import 'module_category.dart';

enum ApiKeyPlace { settingsGeneralSecurity, settingsGeneral }

final class ModuleDescriptor {
  const ModuleDescriptor({
    required this.displayName,
    required this.icon,
    required this.category,
    required this.authKinds,
    required this.defaultPort,
    required this.minimumVersion,
    required this.testedVersion,
    this.accent,
    this.minimumForVersion,
    this.apiKeyHeader,
    this.apiKeyPlace,
    this.authNotes = const [],
  });

  final ApiKeyPlace? apiKeyPlace;

  final String displayName;

  final IconData icon;

  final Color? accent;

  final ModuleCategory category;

  final List<AuthKind> authKinds;

  final ApiKeyHeader? apiKeyHeader;

  final int defaultPort;

  final String minimumVersion;

  final String testedVersion;

  final String Function(String version)? minimumForVersion;

  String minimumFor(String version) =>
      minimumForVersion?.call(version) ?? minimumVersion;

  final List<AuthNote> authNotes;
}
