library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import 'release_grabs.dart';

typedef ReleaseSearchKey = ({MediaTarget target, Object client});

final releaseSearchProvider = NotifierProvider.autoDispose
    .family<ReleaseSearchController, ReleaseSearchState, ReleaseSearchKey>(
      ReleaseSearchController.new,
    );

final class ReleaseSearchState {
  const ReleaseSearchState({
    this.releases,
    this.fetchedAt,
    this.failure,
    this.searching = true,
  });

  final List<Release>? releases;

  final DateTime? fetchedAt;

  final ServiceFailure? failure;

  final bool searching;
}

final class ReleaseSearchController extends Notifier<ReleaseSearchState> {
  ReleaseSearchController(this.key);

  final ReleaseSearchKey key;

  var _running = false;
  var _retrying = false;

  @override
  ReleaseSearchState build() {
    scheduleMicrotask(() {
      if (ref.mounted) unawaited(search());
    });
    return const ReleaseSearchState();
  }

  Future<void> search() async {
    final active = _active();
    final provider = active?.capability(CapabilityKind.release);
    if (_running || active == null || provider == null) return;
    _running = true;
    final log = ref.read(appServicesProvider).log;
    ref.read(releaseGrabsProvider.notifier).forgetAccepted(active.instance.id);
    state = ReleaseSearchState(
      releases: state.releases,
      fetchedAt: state.fetchedAt,
      failure: state.failure,
    );
    Result<List<Release>, ServiceFailure> result;
    if (active.instance.authFailed) {
      result = Err(active.instance.authFailure);
    } else {
      try {
        result = await provider.releases(key.target);
      } catch (error) {
        log.log(
          LogLevel.error,
          'A release search failed (${error.runtimeType})',
        );
        result = const Err(MalformedResponse());
      }
    }
    _running = false;
    if (!ref.mounted || _active() == null) return;
    state = switch (result) {
      Ok(:final value) => ReleaseSearchState(
        releases: List.unmodifiable(value),
        fetchedAt: DateTime.now(),
        searching: false,
      ),
      Err(:final error) => ReleaseSearchState(
        releases: state.releases,
        fetchedAt: state.fetchedAt,
        failure: error,
        searching: false,
      ),
    };
  }

  Future<void> retry() async {
    if (_retrying) return;
    _retrying = true;
    final services = ref.read(appServicesProvider);
    try {
      final active = _active();
      if (active != null &&
          (active.instance.authFailed || state.failure is AuthFailed)) {
        await services.profiles.retryAuth(key.target.item.instanceId);
        await services.registry.refresh();
      }
    } catch (error) {
      services.log.log(
        LogLevel.warning,
        'A sign-in could not be retried (${error.runtimeType})',
      );
    } finally {
      _retrying = false;
    }
    if (ref.mounted) await search();
  }

  ActiveInstance? _active() {
    final active = ref
        .read(appServicesProvider)
        .registry
        .scope
        ?.instance(key.target.item.instanceId);
    return active != null && identical(active.context.http, key.client)
        ? active
        : null;
  }
}
