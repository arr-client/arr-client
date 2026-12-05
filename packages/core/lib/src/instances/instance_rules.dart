library;

import 'dart:convert';

import '../module/module_category.dart';
import '../module/module_descriptor.dart';
import 'auth_kind.dart';
import 'credential.dart';

const maximumCustomCaBytes = 64 * 1024;

final _token = RegExp(r"^[!#$%&'*+\-.^_`|~0-9A-Za-z]+$");

bool hasValidNameLength(String name) =>
    name.isNotEmpty && name.runes.length <= 40;

bool isSameName(String a, String b) => a.toLowerCase() == b.toLowerCase();

bool isValidInstanceUrl(Uri url) =>
    (url.isScheme('http') || url.isScheme('https')) &&
    url.host.isNotEmpty &&
    url.userInfo.isEmpty &&
    !url.hasQuery &&
    !url.hasFragment &&
    url.port > 0 &&
    url.port <= 65535;

bool isOtherOrigin(Uri a, Uri b) =>
    a.scheme != b.scheme || a.host != b.host || a.port != b.port;

bool fitsCustomCa(String customCa) =>
    utf8.encode(customCa).length <= maximumCustomCaBytes;

bool isValidHeaderName(String name) =>
    _token.hasMatch(name) &&
    !const {'host', 'content-length'}.contains(name.toLowerCase());

bool excludesBasicAuth(ModuleDescriptor module, AuthKind authKind) =>
    authKind == AuthKind.apiKey &&
    module.apiKeyHeader?.name.toLowerCase() == 'authorization';

bool hasBasicAuth(Credential credential) =>
    credential.basicUser != null || credential.basicPassword != null;

Credential withSession(Credential credential, String? sessionCookie) =>
    Credential(
      apiKey: credential.apiKey,
      username: credential.username,
      password: credential.password,
      basicUser: credential.basicUser,
      basicPassword: credential.basicPassword,
      customHeaders: credential.customHeaders,
      sessionCookie: sessionCookie,
    );

bool isSubtitleTarget(ModuleCategory category) =>
    category == ModuleCategory.movies || category == ModuleCategory.series;
