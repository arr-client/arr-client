import 'package:core/core.dart';

final class LibraryEntry {
  LibraryEntry(this.item)
    : titleKey = item.title.toLowerCase(),
      sortKey = item.sortTitle.toLowerCase();

  final LibraryItem item;

  final String titleKey;

  final String sortKey;

  String get instanceId => item.ref.instanceId;
}
