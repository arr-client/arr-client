import 'package:core/core.dart';

import '../api/bazarr_api.dart';
import '../models/bazarr_records.dart';

final class BazarrHealth implements HealthProvider {
  const BazarrHealth(this._api);

  final BazarrApi _api;

  @override
  bool get providesDiskSpace => false;

  @override
  ServiceResult<List<HealthIssue>> health() =>
      _api.systemHealth((json) => dataRecords(json).map(healthIssue).toList());

  @override
  ServiceResult<List<DiskSpace>> diskSpace() async => const Ok([]);
}
