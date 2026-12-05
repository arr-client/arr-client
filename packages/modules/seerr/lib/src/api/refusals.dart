library;

import 'dart:convert';

import 'package:core/core.dart';

Map<String, Object?>? jsonObjectOf(ServiceResponse response) {
  try {
    final value = jsonDecode(response.text);
    return value is Map<String, Object?> ? value : null;
  } on FormatException {
    return null;
  }
}

bool isNoPermission(ServiceResponse response) =>
    response.statusCode == 403 &&
    jsonObjectOf(response)?['error'] ==
        'You do not have permission to access this endpoint';

bool isCsrfRefusal(ServiceResponse response) =>
    response.statusCode == 403 &&
    jsonObjectOf(response)?['message'] == 'invalid csrf token';
