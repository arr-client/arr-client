import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../library/library_controller.dart';

final cacheClearProvider = NotifierProvider<CacheClearController, bool>(
  CacheClearController.new,
);

class CacheClearController extends Notifier<bool> {
  @override
  bool build() => false;

  Future<bool> clear() async {
    final services = ref.read(appServicesProvider);
    state = true;
    var complete = true;
    for (final (what, remove) in [
      ('library data', services.cache.clear),
      ('artwork', services.artwork.clear),
    ]) {
      try {
        await remove();
      } catch (error) {
        services.log.log(
          LogLevel.warning,
          'The cached $what could not be removed (${error.runtimeType})',
        );
        complete = false;
      }
    }
    ref.invalidate(libraryProvider);
    state = false;
    return complete;
  }
}
