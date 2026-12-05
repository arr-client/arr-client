import 'package:core/core.dart';

import 'image_record.dart';
import 'json_fields.dart';

Credit readCredit(JsonObject record) {
  final type =
      CreditType.values.asNameMap()[record['type']] ?? CreditType.unknown;
  return Credit(
    person: requireText(record, 'personName'),
    type: type,
    role: optionalText(record, 'job') ?? optionalText(record, 'department'),
    character: type == CreditType.cast
        ? optionalText(record, 'character')
        : null,
    image: readImages(record).firstOrNull,
  );
}
