import 'package:core/core.dart';

import '../json_reading.dart';
import '../records/protocol_record.dart';
import '../records/quality_record.dart';
import '../servarr_refs.dart';

BlocklistEntry blocklistEntry(JsonObject record, ServarrRefs refs) =>
    BlocklistEntry(
      id: requireInt(record, 'id'),
      sourceTitle: optionalString(record, 'sourceTitle') ?? '',
      date: DateTime.parse(requireString(record, 'date')).toUtc(),
      itemRef: refs.item ?? refs.parent,
      quality: recordQuality(record['quality']),
      reason: optionalString(record, 'message'),
      protocol: recordProtocol(record['protocol']),
      indexer: optionalString(record, 'indexer'),
      seriesTitle: switch ((record['series'], record['movie'])) {
        (final JsonObject series, _) => optionalString(series, 'title'),
        (_, final JsonObject movie) => optionalString(movie, 'title'),
        _ => null,
      },
    );
