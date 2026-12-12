import 'package:core/core.dart';

final _escapedBreak = RegExp(r'\\[nr]');

final _lineBreak = RegExp(r'\r\n?');

String? tidyLogText(String text, {required int cap}) {
  final head = text.length <= cap + 1
      ? text
      : String.fromCharCodes(text.runes.take(cap + 1));
  return redactText(
    head.replaceAll(_lineBreak, '\n').replaceAll(_escapedBreak, '\n'),
    cap: cap,
    lines: true,
  );
}

String? tidyLine(String text, {required int cap}) => redactText(text, cap: cap);
