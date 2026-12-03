import '../../models/command.dart';
import '../../models/import_choices.dart';
import '../../models/import_release.dart';
import '../../models/manual_import_candidate.dart';
import '../../models/queue_item.dart';
import '../../models/remove_options.dart';
import '../capability.dart';
import '../service_result.dart';

/// The download queue and manual import.
abstract interface class QueueProvider implements Capability {
  /// The whole queue, including downloads the server cannot match.
  ///
  /// With [withEpisodes] each entry also names its episode where the service
  /// can say it ([QueueItem.episode]), which costs a larger answer: only what
  /// shows it asks. A background check or a state lookup does not.
  ServiceResult<List<QueueItem>> queue({bool withEpisodes = false});

  /// Removes one entry.
  ServiceResult<void> remove(int queueId, RemoveOptions options);

  /// Removes several entries.
  ServiceResult<void> removeMany(List<int> queueIds, RemoveOptions options);

  /// Grabs a delayed item at once.
  ServiceResult<void> grabNow(int queueId);

  /// The files of [item] awaiting import.
  ServiceResult<List<ManualImportCandidate>> importCandidates(QueueItem item);

  /// What candidates can be corrected to.
  ServiceResult<ImportChoices> importChoices();

  /// The release of [candidate]'s [ManualImportCandidate.albumReleaseId], with
  /// the tracks it can be matched to. Null without one, and for a service that
  /// has no releases.
  ServiceResult<ImportRelease?> importRelease(ManualImportCandidate candidate);

  /// Whether [candidates], one or several together, say all that [importFiles]
  /// needs and agree with each other. Needs no network.
  bool canImport(List<ManualImportCandidate> candidates);

  /// Has the server evaluate corrected candidates again.
  ServiceResult<List<ManualImportCandidate>> reprocess(
    List<ManualImportCandidate> candidates,
  );

  /// The contract's `import`.
  ServiceResult<Command> importFiles(List<ManualImportCandidate> candidates);
}
