library;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';

enum ChangeKind { markFailed, unblock }

typedef ChangeTarget = ({Object client, ChangeKind kind, int id});

final serverChangesProvider =
    NotifierProvider<ServerChanges, ServerChangesState>(ServerChanges.new);

final class ServerChangesState {
  const ServerChangesState({this.sending = const {}, this.answered = const {}});

  final Set<ChangeTarget> sending;

  final Map<Object, int> answered;

  bool isSending(ActiveInstance instance, ChangeKind kind, int id) =>
      sending.contains((client: instance.context.http, kind: kind, id: id));
}

final class ServerChanges extends Notifier<ServerChangesState> {
  @override
  ServerChangesState build() => const ServerChangesState();

  ServiceResult<void> markFailed(
    ActiveInstance instance,
    int eventId, {
    required Set<int> affected,
  }) => _send(
    instance,
    ChangeKind.markFailed,
    affected,
    (provider) => provider.markFailed(eventId),
  );

  ServiceResult<void> unblock(ActiveInstance instance, List<int> entryIds) =>
      _send(
        instance,
        ChangeKind.unblock,
        entryIds.toSet(),
        (provider) => provider.unblock(entryIds),
      );

  ServiceResult<void> _send(
    ActiveInstance instance,
    ChangeKind kind,
    Set<int> ids,
    ServiceResult<void> Function(HistoryProvider provider) send,
  ) async {
    final provider = instance.capability(CapabilityKind.history);
    if (!instance.isCurrent || provider == null) {
      return const Err(Unreachable());
    }
    final log = ref.read(appServicesProvider).log;
    final client = instance.context.http;
    final targets = {
      for (final id in ids) (client: client, kind: kind, id: id),
    };
    state = ServerChangesState(
      sending: {...state.sending, ...targets},
      answered: state.answered,
    );
    try {
      return await send(provider);
    } catch (error) {
      log.log(LogLevel.error, 'A history change failed (${error.runtimeType})');
      return const Err(OutcomeUnknown());
    } finally {
      state = ServerChangesState(
        sending: state.sending.difference(targets),
        answered: {
          ...state.answered,
          client: (state.answered[client] ?? 0) + 1,
        },
      );
    }
  }
}
