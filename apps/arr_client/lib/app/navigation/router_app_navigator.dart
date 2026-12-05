import 'package:core/core.dart';
import 'package:go_router/go_router.dart';

import '../../features/search/add_request.dart';
import 'locations.dart';

final class RouterAppNavigator implements AppNavigator {
  GoRouter? router;

  @override
  Future<void> openReleases(MediaTarget target) =>
      _push(releasesLocation(target));

  @override
  Future<void> openEdit(ItemRef ref) =>
      _push(itemFlowLocation(ref, InstanceFlow.edit));

  @override
  Future<bool> openDelete(ItemRef ref) async =>
      await router?.push<bool>(itemFlowLocation(ref, InstanceFlow.delete)) ??
      false;

  @override
  Future<void> openHistory(ItemRef ref) => _push(itemHistoryLocation(ref));

  @override
  Future<void> openAdd(AddCandidate candidate) =>
      _push(addLocation, extra: AddRequest(candidate));

  Future<void> _push(String location, {Object? extra}) async {
    await router?.push<void>(location, extra: extra);
  }
}
