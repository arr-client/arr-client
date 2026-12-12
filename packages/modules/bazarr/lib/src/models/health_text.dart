import 'package:core/core.dart';

const _longest = 300;

String? tidyHealthText(String text) => redactText(text, cap: _longest);
