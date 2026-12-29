library;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/composition.dart';
import '../../app/providers.dart';
import 'connection_tester.dart';
import 'same_server.dart';

typedef FormTarget = ({String? serviceType, String? instanceId});

sealed class FormSeed {
  const FormSeed();
}

final class FormReady extends FormSeed {
  const FormReady({
    required this.module,
    required this.profileId,
    required this.suggestedName,
    this.instance,
    this.credential,
    this.credentialUnreadable = false,
    this.servers = const [],
  });

  final ServiceModule module;

  final List<SameServer> servers;

  final String profileId;

  final String suggestedName;

  final Instance? instance;

  final Credential? credential;

  final bool credentialUnreadable;
}

final class FormInstanceRemoved extends FormSeed {
  const FormInstanceRemoved();
}

final class FormUnsupported extends FormSeed {
  const FormUnsupported(this.name);

  final String name;
}

final formSeedProvider = FutureProvider.autoDispose
    .family<FormSeed, FormTarget>((ref, target) async {
      final services = ref.watch(appServicesProvider);
      final instanceId = target.instanceId;
      if (instanceId == null) {
        final serviceType = target.serviceType ?? '';
        final module = services.modules[serviceType];
        if (module == null) return FormUnsupported(serviceType);
        final profileId = (await services.preferences.read()).activeProfileId!;
        final saved = await services.profiles.savedInstances(profileId);
        return FormReady(
          module: module,
          profileId: profileId,
          suggestedName: _freeName(module.descriptor.displayName, [
            for (final other in saved.instances) other.name,
            for (final other in saved.unreadable) other.name,
          ]),
          servers: sameServers(saved.instances, serviceType: module.id),
        );
      }
      final instance = await services.profiles.instance(instanceId);
      if (instance == null) return const FormInstanceRemoved();
      final module = services.modules[instance.serviceType];
      if (module == null) return FormUnsupported(instance.name);
      Credential? credential;
      var unreadable = false;
      try {
        credential = await services.profiles.credential(instanceId);
      } catch (error) {
        unreadable = true;
        services.log.log(
          LogLevel.warning,
          'A stored credential could not be read (${error.runtimeType})',
        );
      }
      return FormReady(
        module: module,
        profileId: instance.profileId,
        suggestedName: instance.name,
        instance: instance,
        credential: credential,
        credentialUnreadable: unreadable,
      );
    });

String _freeName(String base, List<String> names) {
  final taken = {for (final name in names) name.toLowerCase()};
  var name = base;
  for (var number = 2; taken.contains(name.toLowerCase()); number++) {
    name = '$base $number';
  }
  return name;
}

sealed class TestStatus {
  const TestStatus();
}

final class NotTested extends TestStatus {
  const NotTested();
}

final class Testing extends TestStatus {
  const Testing();
}

final class TestPassed extends TestStatus {
  const TestPassed(this.input, this.probe);

  final ConnectionInput input;
  final ProbeResult probe;
}

final class TestFailed extends TestStatus {
  const TestFailed(this.input, this.failure);

  final ConnectionInput input;
  final ServiceFailure failure;
}

final class InstanceFormState {
  const InstanceFormState({
    this.test = const NotTested(),
    this.isSaving = false,
  });

  final TestStatus test;
  final bool isSaving;
}

final instanceFormProvider = NotifierProvider.autoDispose
    .family<InstanceFormController, InstanceFormState, FormTarget>(
      InstanceFormController.new,
    );

class InstanceFormController extends Notifier<InstanceFormState> {
  InstanceFormController(this.target);

  final FormTarget target;

  ConnectionTest? _running;

  @override
  InstanceFormState build() {
    ref.onDispose(() => _running?.cancel());
    return const InstanceFormState();
  }

  void invalidate() {
    _running?.cancel();
    _running = null;
    if (state.test is! NotTested) state = const InstanceFormState();
  }

  Future<void> test(
    FormReady seed,
    ConnectionInput input,
    ExplainLocalNetwork explain,
  ) async {
    if (state.isSaving) return;
    _running?.cancel();
    final services = ref.read(appServicesProvider);
    final run = _running = ConnectionTest(
      module: seed.module,
      input: input,
      log: services.log,
      localNetwork: services.localNetwork,
      artwork: services.artwork,
      cache: services.cache,
      navigator: services.navigator,
    );
    state = const InstanceFormState(test: Testing());
    final answer = await run.run(explain);
    if (!ref.mounted || !identical(_running, run)) return;
    _running = null;
    state = InstanceFormState(
      test: switch (answer) {
        Ok(:final value) => TestPassed(input, value),
        Err(:final error) => TestFailed(input, error),
      },
    );
    if (answer case Err(error: AuthFailed())) {
      await _latchIfSaved(services, seed, input);
    }
  }

  Future<void> _latchIfSaved(
    AppServices services,
    FormReady seed,
    ConnectionInput input,
  ) async {
    final instance = seed.instance;
    if (instance == null) return;
    try {
      await services.profiles.rejectAuth((
        instance: Instance(
          id: instance.id,
          profileId: instance.profileId,
          name: instance.name,
          serviceType: instance.serviceType,
          url: input.url,
          authKind: input.authKind,
          createdAt: instance.createdAt,
          updatedAt: instance.updatedAt,
        ),
        credential: input.credential,
      ));
    } catch (error) {
      services.log.log(
        LogLevel.warning,
        'A rejected sign-in could not be recorded (${error.runtimeType})',
      );
    }
  }

  Future<Result<Instance, RuleViolation>> save(
    FormReady seed,
    String name,
    ConnectionInput input, {
    String? keptCertPin,
    bool removeCertPin = false,
  }) async {
    final services = ref.read(appServicesProvider);
    _running?.cancel();
    _running = null;
    final tested = state.test is Testing ? const NotTested() : state.test;
    state = InstanceFormState(test: tested, isSaving: true);
    try {
      final old = seed.instance;
      final draft = InstanceDraft(
        name: name,
        serviceType: seed.module.id,
        url: input.url,
        authKind: input.authKind,
        acceptedCertPin: input.certPin ?? keptCertPin,
        removeCertPin: removeCertPin,
        customCa: input.customCa,
        probe: tested is TestPassed
            ? services.modules.snapshotOf(seed.module.id, tested.probe)
            : null,
        authRejected: tested is TestFailed && tested.failure is AuthFailed,
        enabled: old?.enabled ?? true,
        links: old?.links ?? const [],
      );
      final result = old == null
          ? await services.profiles.addInstance(
              seed.profileId,
              draft,
              credential: input.credential,
            )
          : await services.profiles.updateInstance(
              old.id,
              draft,
              credential: input.credential,
            );
      if (result is Ok) {
        if (old != null && tested is TestPassed) {
          await services.profiles.retryAuth(old.id);
        }
        try {
          await services.registry.refresh();
        } catch (error) {
          services.log.log(
            LogLevel.warning,
            'The profiles could not be read (${error.runtimeType})',
          );
        }
      }
      return result;
    } finally {
      if (ref.mounted) state = InstanceFormState(test: state.test);
    }
  }
}
