import 'dart:collection';

import '../module/service_failure.dart';
import 'imported_item.dart';

enum ImportCoverage { complete, capped, interrupted }

final class RecentImports extends UnmodifiableListView<ImportedItem> {
  RecentImports(
    super.source, {
    this.coverage = ImportCoverage.complete,
    this.interruption,
  });

  final ImportCoverage coverage;

  final ServiceFailure? interruption;

  bool get partial => coverage != ImportCoverage.complete;
}
