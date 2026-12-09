import 'package:core/core.dart';
import 'package:servarr/servarr.dart';

import '../models/setup_records.dart';

final class ProwlarrSetup {
  ProwlarrSetup(this._client);

  final ServarrClient _client;

  ServiceResult<List<SyncedApplication>> applications() =>
      _client.read('applications', applicationRecords);

  ServiceResult<List<ProwlarrDownloadClient>> downloadClients() =>
      _client.read('downloadclient', downloadClientRecords);

  ServiceResult<List<ProwlarrTag>> tags() =>
      _client.read('tag/detail', tagRecords);

  ServiceResult<List<ApplicationProblem>> applicationProblems() =>
      _client.read('health', applicationProblemRecords);
}
