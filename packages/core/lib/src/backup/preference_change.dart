import 'imported_setting.dart';

final class PreferenceChange {
  const PreferenceChange({
    required this.setting,
    required this.from,
    required this.to,
  });

  final ImportedSetting setting;

  final Object from;

  final Object to;
}
