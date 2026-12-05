import 'package:core/core.dart';

Quality? recordQuality(Object? json) => switch (json) {
  {'quality': {'id': final int id, 'name': final String name}} => Quality(
    id: id,
    name: name,
  ),
  _ => null,
};
