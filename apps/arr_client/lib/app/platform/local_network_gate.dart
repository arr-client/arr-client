library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/onboarding/local_network_explanation.dart';
import '../providers.dart';
import 'local_network_asker.dart';

class LocalNetworkGate extends ConsumerStatefulWidget {
  const LocalNetworkGate({
    required this.navigatorKey,
    required this.child,
    super.key,
  });

  final GlobalKey<NavigatorState> navigatorKey;
  final Widget child;

  @override
  ConsumerState<LocalNetworkGate> createState() => _LocalNetworkGateState();
}

class _LocalNetworkGateState extends ConsumerState<LocalNetworkGate> {
  late final AppLifecycleListener _lifecycle;
  late final LocalNetworkAsker _asker;
  List<Instance> _instances = const [];

  @override
  void initState() {
    super.initState();
    final services = ref.read(appServicesProvider);
    _asker = LocalNetworkAsker(
      permission: services.localNetwork,
      log: services.log,
    );
    _lifecycle = AppLifecycleListener(onResume: () => unawaited(_ask()));
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _ask() async {
    if (_asker.settled || _instances.isEmpty) return;
    await ref.read(appServicesProvider).lock.unlocked;
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted || widget.navigatorKey.currentContext == null) return;
    await _asker.ensure(
      _instances,
      () async {
        final context = widget.navigatorKey.currentContext;
        return context != null && context.mounted
            ? explainLocalNetwork(context)
            : false;
      },
      () async {
        final context = widget.navigatorKey.currentContext;
        if (context == null || !context.mounted) return;
        if (await explainLocalNetworkDenied(context)) {
          await ref.read(appServicesProvider).openLocalNetworkSettings();
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(profileInstancesProvider, (_, next) {
      _instances = next.value?.instances ?? const [];
      unawaited(_ask());
    });
    return widget.child;
  }
}
