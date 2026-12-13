library;

import 'package:ui/ui.dart';

final _address = RegExp(
  r'(\b\d{1,3}(\.\d{1,3}){3}\b)|'
  r'(\S+:\d{2,5}\b)|'
  r'(\b[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)*\.[A-Za-z]{2,}\b)|'
  r'(\b(ENOTFOUND|ECONNREFUSED|ECONNRESET|ETIMEDOUT|EHOSTUNREACH|EAI_AGAIN)\b)|'
  r'(\[[0-9A-Fa-f:]{2,}\])',
);

String? hostFreeText(String? text) {
  final clean = serverText(text);
  if (clean == null || _address.hasMatch(clean)) return null;
  return clean;
}
