import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/settings/profiles/switch_profile.dart';
import '../../src/l10n/generated/app_localizations.dart';
import '../providers.dart';
import '../screens/message_page.dart';
import '../screens/read_failed.dart';

class InstanceRoute extends ConsumerWidget {
  const InstanceRoute({
    required this.instanceId,
    required this.builder,
    this.serviceType,
    super.key,
  });

  final String instanceId;

  final String? serviceType;

  final Widget Function(BuildContext context, ActiveInstance instance) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final active = ref.watch(scopeProvider)?.instance(instanceId);
    if (active != null) {
      if (serviceType != null && active.instance.serviceType != serviceType) {
        return MessagePage(message: strings.pageUnknown);
      }
      return KeyedSubtree(
        key: ObjectKey(active.context.http),
        child: builder(context, active),
      );
    }

    final modules = ref.watch(appServicesProvider).modules;
    return switch (ref.watch(savedInstanceProvider(instanceId))) {
      AsyncData(value: null) => MessagePage(message: strings.instanceRemoved),
      AsyncData(value: final saved?) when !saved.isInActiveProfile =>
        MessagePage(
          message: strings.instanceOtherProfile(
            saved.instance.name,
            saved.profile.name,
          ),
          action: _SwitchProfile(saved.profile),
        ),
      AsyncData(value: final saved?) when !saved.instance.enabled =>
        MessagePage(message: strings.instanceDisabled(saved.instance.name)),
      AsyncData(value: final saved?)
          when modules[saved.instance.serviceType] == null =>
        MessagePage(message: strings.instanceUnsupported(saved.instance.name)),
      AsyncError(isLoading: false) => ReadFailedPage(
        onRetry: () => ref.invalidate(savedInstanceProvider(instanceId)),
      ),
      _ => const LoadingPage(),
    };
  }
}

class _SwitchProfile extends ConsumerWidget {
  const _SwitchProfile(this.profile);

  final Profile profile;

  @override
  Widget build(BuildContext context, WidgetRef ref) => FilledButton(
    onPressed: () => switchProfile(context, ref, profile.id),
    child: Text(AppLocalizations.of(context).switchProfile(profile.name)),
  );
}
