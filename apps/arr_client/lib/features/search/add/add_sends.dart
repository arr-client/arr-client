library;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';

typedef AddKey = (String instanceId, MediaKind kind, String title);

AddKey addKey(String instanceId, AddCandidate candidate) {
  final ids = candidate.externalIds;
  final Object? id = switch (candidate.kind) {
    MediaKind.movie => ids.tmdbId,
    MediaKind.series => ids.tvdbId,
    _ => ids.musicBrainzId ?? ids.foreignId,
  };
  return (instanceId, candidate.kind, '${id ?? candidate.title}');
}

final class AddSendsState {
  const AddSendsState({this.sending = const {}, this.sent = const {}});

  final Set<AddKey> sending;

  final Set<AddKey> sent;
}

final addSendsProvider = NotifierProvider<AddSends, AddSendsState>(
  AddSends.new,
);

class AddSends extends Notifier<AddSendsState> {
  @override
  AddSendsState build() => const AddSendsState();

  Future<Result<AddedItem, ServiceFailure>?> send(
    ActiveInstance instance,
    LookupProvider lookup,
    AddCandidate candidate,
    AddChoices choices,
  ) async {
    final id = instance.instance.id;
    final key = addKey(id, candidate);
    if (state.sending.contains(key) || !instance.isCurrent) return null;
    state = AddSendsState(
      sending: {...state.sending, key},
      sent: {...state.sent, key},
    );
    final services = ref.read(appServicesProvider);
    Result<AddedItem, ServiceFailure> result;
    try {
      result = await addItem(lookup, candidate, choices);
    } catch (error, stackTrace) {
      services.log.log(
        LogLevel.error,
        'Adding failed (${error.runtimeType})',
        stackTrace: stackTrace,
      );
      result = const Err(OutcomeUnknown());
    }
    if (result is Ok) {
      try {
        final previous = candidate.kind == MediaKind.book
            ? await services.preferences.lastAddChoices(id)
            : null;
        await services.preferences.saveLastAddChoices(
          id,
          previous == null
              ? choices
              : choices.withMonitorOption(previous.monitorOptionId),
        );
      } catch (error) {
        services.log.log(
          LogLevel.warning,
          'The add choices could not be saved (${error.runtimeType})',
        );
      }
    }
    state = AddSendsState(
      sending: state.sending.difference({key}),
      sent: state.sent,
    );
    return result;
  }
}
