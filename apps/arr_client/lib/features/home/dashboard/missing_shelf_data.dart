library;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../calendar/service_answer.dart';
import '../../calendar/service_read_notifier.dart';
import '../../wanted/wanted_query.dart';

final class MissingShelf {
  const MissingShelf({required this.items, required this.total});

  final List<LibraryItem> items;

  final int total;
}

final missingShelfProvider = NotifierProvider.autoDispose
    .family<_ShelfRead, ServiceAnswers<MissingShelf>?, String>(_ShelfRead.new);

class _ShelfRead extends ServiceReadNotifier<WantedProvider, MissingShelf> {
  _ShelfRead(this.instanceId);

  final String instanceId;

  @override
  CapabilityKind<WantedProvider> get kind => CapabilityKind.wanted;

  @override
  bool asks(ActiveInstance active) => active.instance.id == instanceId;

  @override
  ServiceResult<List<MissingShelf>> read(WantedProvider provider) async {
    final Result<ResultPage<LibraryItem>, ServiceFailure> result;
    try {
      result = await switch (provider) {
        final WantedControls controls => controls.missingBy(
          resolveWantedQuery(
            const WantedQuery(),
            controls.sorts.toSet(),
            fallback: wantedDefaultOrder(provider),
          ),
        ),
        _ => provider.missing(),
      };
    } catch (_) {
      return const Err(MalformedResponse());
    }
    return switch (result) {
      Ok(:final value) => Ok([
        MissingShelf(
          items: value.items,
          total: value.total ?? value.items.length,
        ),
      ]),
      Err(:final error) => Err(error),
    };
  }
}
