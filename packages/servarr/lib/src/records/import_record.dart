import 'package:core/core.dart';

import '../json_reading.dart';
import 'quality_record.dart';

const importEventNumber = '3';

const downloadFolderImported = 'downloadFolderImported';

List<ImportedItem> importedItems(
  List<JsonObject> records, {
  required ItemRef? Function(JsonObject record) itemRef,
  required String Function(JsonObject record) title,
  ItemRef? Function(JsonObject record)? parentRef,
  String? Function(JsonObject record)? groupTitle,
  List<MediaImage> Function(JsonObject record)? images,
  String eventWord = downloadFolderImported,
  bool Function(DateTime importedAt)? within,
}) {
  final imports = <({int id, ImportedItem item})>[];
  for (final record in records) {
    if (record['eventType'] != eventWord) continue;
    final id = requireInt(record, 'id');
    final importedAt = DateTime.parse(requireString(record, 'date')).toUtc();
    if (within != null && !within(importedAt)) continue;
    imports.add((
      id: id,
      item: ImportedItem(
        itemRef: itemRef(record),
        parentRef: parentRef?.call(record),
        title: title(record),
        groupTitle: groupTitle?.call(record),
        importedAt: importedAt,
        quality: recordQuality(record['quality']),
        images: images?.call(record) ?? const [],
      ),
    ));
  }
  imports.sort((a, b) {
    final byDate = b.item.importedAt.compareTo(a.item.importedAt);
    return byDate != 0 ? byDate : b.id.compareTo(a.id);
  });
  final seen = <ItemRef>{};
  return [
    for (final (id: _, :item) in imports)
      if (switch (item.itemRef) {
        null => true,
        final ref => seen.add(ref),
      })
        item,
  ];
}
