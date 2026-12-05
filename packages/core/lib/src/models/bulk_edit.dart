import 'tag_change.dart';

final class BulkEdit {
  const BulkEdit({
    this.monitored,
    this.qualityProfileId,
    this.tagIds,
    this.tagChange = TagChange.add,
  });

  final bool? monitored;

  final int? qualityProfileId;

  final Set<int>? tagIds;

  final TagChange tagChange;
}
