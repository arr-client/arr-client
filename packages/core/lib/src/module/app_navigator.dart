import '../models/add_candidate.dart';
import '../models/item_ref.dart';
import '../models/media_target.dart';

abstract interface class AppNavigator {
  Future<void> openReleases(MediaTarget target);

  Future<void> openEdit(ItemRef ref);

  Future<bool> openDelete(ItemRef ref);

  Future<void> openHistory(ItemRef ref);

  Future<void> openAdd(AddCandidate candidate);
}
