library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'composition.dart';

final appServicesProvider = Provider<AppServices>(
  (ref) => throw StateError('No services'),
);

final preferencesProvider = NotifierProvider<PreferencesNotifier, Preferences>(
  PreferencesNotifier.new,
);

final seenMarksProvider = StreamProvider.autoDispose<SeenMarks>(
  (ref) => ref.watch(appServicesProvider).seen.watch(),
);

final scopeProvider = NotifierProvider<ScopeNotifier, ProfileScope?>(
  ScopeNotifier.new,
);

typedef ProfileInstances = ({
  Profile profile,
  List<Instance> instances,
  List<UnreadableInstance> unreadable,
});

Future<ProfileInstances?> readProfileInstances(AppServices services) async {
  final id = (await services.preferences.read()).activeProfileId;
  final profile = (await services.profiles.profiles())
      .where((profile) => profile.id == id)
      .firstOrNull;
  if (profile == null) return null;
  final saved = await services.profiles.savedInstances(profile.id);
  return (
    profile: profile,
    instances: saved.instances,
    unreadable: saved.unreadable,
  );
}

final profileInstancesProvider = StreamProvider.autoDispose<ProfileInstances?>((
  ref,
) {
  final services = ref.watch(appServicesProvider);
  return _onEveryChange(
    services.profiles,
    () => readProfileInstances(services),
  );
});

typedef SavedInstance = ({
  Instance instance,
  Profile profile,
  bool isInActiveProfile,
});

final savedInstanceProvider = StreamProvider.autoDispose
    .family<SavedInstance?, String>((ref, id) {
      final services = ref.watch(appServicesProvider);
      return _onEveryChange(services.profiles, () async {
        final instance = await services.profiles.instance(id);
        if (instance == null) return null;
        final profile = (await services.profiles.profiles())
            .where((profile) => profile.id == instance.profileId)
            .firstOrNull;
        if (profile == null) return null;
        final active = (await services.preferences.read()).activeProfileId;
        return (
          instance: instance,
          profile: profile,
          isInActiveProfile: active == profile.id,
        );
      });
    });

typedef InstanceAndSiblings = ({Instance instance, List<Instance> siblings});

final instanceSiblingsProvider = StreamProvider.autoDispose
    .family<InstanceAndSiblings?, String>((ref, id) {
      final services = ref.watch(appServicesProvider);
      return _onEveryChange(services.profiles, () async {
        final instance = await services.profiles.instance(id);
        if (instance == null) return null;
        return (
          instance: instance,
          siblings: await services.profiles.instances(instance.profileId),
        );
      });
    });

typedef Profiles = ({List<Profile> all, String? activeId});

final profilesProvider = StreamProvider.autoDispose<Profiles>((ref) {
  final services = ref.watch(appServicesProvider);
  return _onEveryChange(services.profiles, () async {
    final activeId = (await services.preferences.read()).activeProfileId;
    return (all: await services.profiles.profiles(), activeId: activeId);
  });
});

Stream<T> _onEveryChange<T>(
  ProfileRepository profiles,
  Future<T> Function() read,
) {
  final triggers = StreamController<void>();
  StreamSubscription<void>? changes;
  triggers
    ..onListen = () {
      changes = profiles.changes.listen(triggers.add);
      triggers.add(null);
    }
    ..onCancel = () async {
      await changes?.cancel();
      unawaited(triggers.close());
    };
  return triggers.stream.asyncMap((_) => read());
}

class PreferencesNotifier extends Notifier<Preferences> {
  @override
  Preferences build() {
    final services = ref.watch(appServicesProvider);
    final changes = services.preferences.watch().listen((value) {
      services.currentPreferences = value;
      state = value;
    }, onError: (Object _) {});
    ref.onDispose(changes.cancel);
    return services.currentPreferences;
  }
}

class ScopeNotifier extends Notifier<ProfileScope?> {
  @override
  ProfileScope? build() {
    final registry = ref.watch(appServicesProvider).registry;
    final changes = registry.changes.listen((scope) => state = scope);
    ref.onDispose(changes.cancel);
    return registry.scope;
  }
}
