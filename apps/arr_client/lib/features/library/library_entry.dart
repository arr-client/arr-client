import 'package:core/core.dart';

final class LibraryEntry {
  LibraryEntry(this.item, {this.ordering})
    : titleKey = item.title.toLowerCase(),
      sortKey = item.sortTitle.toLowerCase();

  final LibraryItem item;

  final LibraryOrdering? ordering;

  final String titleKey;

  final String sortKey;

  String get instanceId => item.ref.instanceId;
}
