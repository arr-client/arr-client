library;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/composition.dart';
import '../library_controller.dart';

Future<Result<T, ServiceFailure>> readOf<T>(
  AppServices services,
  ServiceResult<T> Function() read,
) => _call(services, read, const MalformedResponse(), 'read');

Future<Result<T, ServiceFailure>> sendOnce<T>(
  AppServices services,
  ActiveInstance instance,
  ServiceResult<T> Function() send,
) async => instance.isCurrent
    ? await _call(services, send, const OutcomeUnknown(), 'change')
    : const Err(Unreachable());

Future<Result<T, ServiceFailure>> _call<T>(
  AppServices services,
  ServiceResult<T> Function() call,
  ServiceFailure thrown,
  String what,
) async {
  try {
    return await call();
  } catch (error) {
    services.log.log(LogLevel.error, 'A $what failed (${error.runtimeType})');
    return Err(thrown);
  }
}

void reloadLibrary(
  ProviderContainer container,
  MediaKind kind,
  String instanceId,
) {
  for (final shown in [kind, if (kind == MediaKind.author) MediaKind.book]) {
    final provider = libraryProvider(shown);
    // ignore: deprecated_member_use
    if (container.exists(provider)) {
      container.read(provider.notifier).reload(instanceId).ignore();
    }
  }
}
