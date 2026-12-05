library;

import 'package:core/core.dart';

enum AddressProblem { missing, invalid, userInfo, queryOrFragment }

final _whitespace = RegExp(r'\s');

final _brokenScheme = RegExp(r'^https?:?[/\\]', caseSensitive: false);

bool namesScheme(String text) => text.contains('://');

Result<Uri, AddressProblem> parseAddress(String text) {
  var value = text.trim();
  if (value.isEmpty) return const Err(AddressProblem.missing);
  if (value.contains(_whitespace)) return const Err(AddressProblem.invalid);
  if (!namesScheme(value)) {
    if (value.startsWith(_brokenScheme)) {
      return const Err(AddressProblem.invalid);
    }
    value = 'https://$value';
  }
  final parsed = tryReadUri(value);
  if (parsed == null) return const Err(AddressProblem.invalid);
  if (parsed.userInfo.isNotEmpty) return const Err(AddressProblem.userInfo);
  if (parsed.hasQuery || parsed.hasFragment) {
    return const Err(AddressProblem.queryOrFragment);
  }
  final url = parsed.replace(
    path: parsed.path.replaceFirst(RegExp(r'/+$'), ''),
  );
  return isValidInstanceUrl(url) && !url.host.contains('%')
      ? Ok(url)
      : const Err(AddressProblem.invalid);
}
