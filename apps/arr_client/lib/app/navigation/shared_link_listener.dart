library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../platform/incoming_share.dart';
import '../providers.dart';
import 'shared_link.dart';

final pendingShareProvider = NotifierProvider<PendingShare, String?>(
  PendingShare.new,
);

class PendingShare extends Notifier<String?> {
  @override
  String? build() => null;

  void hold(String location) => state = location;

  void clear() => state = null;
}

class SharedLinkListener extends ConsumerStatefulWidget {
  const SharedLinkListener({
    required this.router,
    required this.child,
    super.key,
  });

  final GoRouter router;
  final Widget child;

  @override
  ConsumerState<SharedLinkListener> createState() => _SharedLinkListenerState();
}

class _SharedLinkListenerState extends ConsumerState<SharedLinkListener> {
  late final IncomingShares _shares = ref.read(appServicesProvider).incoming;

  @override
  void initState() {
    super.initState();
    _shares.listen(_arrived);
    unawaited(_shares.launchedWith().then(_launched));
  }

  @override
  void dispose() {
    _shares.close();
    super.dispose();
  }

  void _launched(String? text) {
    if (text != null) _arrived(text);
  }

  void _arrived(String text) {
    final location = sharedLocation(text);
    if (location != null) unawaited(_open(location));
  }

  Future<void> _open(String location) async {
    final services = ref.read(appServicesProvider);
    final pending = ref.read(pendingShareProvider.notifier);
    await services.lock.unlocked;
    var hasServices = false;
    try {
      final saved = await readProfileInstances(services);
      hasServices = saved?.instances.isNotEmpty ?? false;
    } catch (_) {
      hasServices = false;
    }
    if (!mounted) return;
    if (!hasServices) {
      pending.hold(location);
      return;
    }
    pending.clear();
    unawaited(widget.router.push<void>(location));
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
