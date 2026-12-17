import 'package:core/core.dart';

import '../json_reading.dart';
import '../records/history_record.dart';
import '../records/protocol_record.dart';
import '../records/quality_record.dart';
import '../servarr_refs.dart';

BlocklistEntry blocklistEntry(
  JsonObject record,
  ServarrRefs refs, {
  List<MediaImage> Function(JsonObject record)? images,
}) => BlocklistEntry(
  id: requireInt(record, 'id'),
  sourceTitle: optionalString(record, 'sourceTitle') ?? '',
  date: DateTime.parse(requireString(record, 'date')).toUtc(),
  itemRef: refs.item ?? refs.parent,
  quality: recordQuality(record['quality']),
  reason: optionalString(record, 'message'),
  protocol: recordProtocol(record['protocol']),
  indexer: optionalString(record, 'indexer'),
  seriesTitle: embeddedSubject(record, creatorAlone: true),
  images: images?.call(record) ?? const [],
);
