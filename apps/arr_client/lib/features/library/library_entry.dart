import 'package:core/core.dart';

final class LibraryEntry {
  LibraryEntry(this.item, {this.ordering})
    : sortKey = item.sortTitle.toLowerCase(),
      titleKeys = [for (final title in item.searchTitles) title.toLowerCase()],
      yearKey = item.year?.toString(),
      idKeys = [for (final id in item.searchIds) id.toLowerCase()];

  final LibraryItem item;

  final LibraryOrdering? ordering;

  final String sortKey;

  final List<String> titleKeys;

  final List<String> idKeys;

  final String? yearKey;

  bool matchesText(String text) =>
      titleKeys.any((key) => key.contains(text)) ||
      idKeys.contains(text) ||
      (text.length >= 3 && (yearKey?.startsWith(text) ?? false));

  String get instanceId => item.ref.instanceId;
}
