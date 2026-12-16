import '../module/localized_text.dart';

final class MonitorOption {
  const MonitorOption({
    required this.id,
    required this.label,
    this.description,
    this.alsoMonitorsItem = false,
  });

  final String id;

  final LocalizedText label;

  final LocalizedText? description;

  final bool alsoMonitorsItem;
}
