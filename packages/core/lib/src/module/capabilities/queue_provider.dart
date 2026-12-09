import '../../models/command.dart';
import '../../models/edition.dart';
import '../../models/import_choices.dart';
import '../../models/import_release.dart';
import '../../models/manual_import_candidate.dart';
import '../../models/queue_item.dart';
import '../../models/remove_options.dart';
import '../capability.dart';
import '../service_result.dart';

abstract interface class QueueProvider implements Capability {
  ServiceResult<List<QueueItem>> queue({bool withEpisodes = false});

  ServiceResult<void> remove(int queueId, RemoveOptions options);

  ServiceResult<void> removeMany(List<int> queueIds, RemoveOptions options);

  ServiceResult<void> grabNow(int queueId);

  ServiceResult<List<ManualImportCandidate>> importCandidates(QueueItem item);

  ServiceResult<ImportChoices> importChoices();

  ServiceResult<ImportRelease?> importRelease(ManualImportCandidate candidate);

  bool canImport(List<ManualImportCandidate> candidates);

  ServiceResult<List<ManualImportCandidate>> reprocess(
    List<ManualImportCandidate> candidates,
  );

  ServiceResult<Command> importFiles(List<ManualImportCandidate> candidates);
}

abstract interface class QueueControls implements QueueProvider {}

abstract interface class ImportEditions implements QueueProvider {
  ServiceResult<List<Edition>> importEditions(int bookId);

  String? importEditionId(ManualImportCandidate candidate);

  ManualImportCandidate onEdition(
    ManualImportCandidate candidate,
    String editionId,
  );
}
