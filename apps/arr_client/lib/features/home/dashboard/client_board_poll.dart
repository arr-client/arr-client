library;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../../app/providers.dart';
import '../../calendar/service_answer.dart';
import 'client_board_data.dart';

Future<bool> pollClientBoards(WidgetRef ref) async {
  final scope = ref.read(scopeProvider);
  if (scope == null) return true;
  final reads = <Future<bool>>[];
  for (final (active, provider) in scope.providers(
    CapabilityKind.downloadProgress,
  )) {
    if (provider is! TorrentClientOverview) continue;
    final board = clientBoardProvider(active.instance.id);
    if (ref.read(board.exists)) reads.add(ref.read(board.notifier).poll());
  }
  return !(await Future.wait(reads)).contains(false);
}

class ClientBoardsPoll extends ConsumerWidget {
  const ClientBoardsPoll({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      VisiblePoller(poll: () => pollClientBoards(ref), child: child);
}

class ClientBoardPoll extends ConsumerWidget {
  const ClientBoardPoll({
    required this.instanceId,
    required this.child,
    super.key,
  });

  final String instanceId;

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final board = clientBoardProvider(instanceId);
    return VisiblePoller(
      poll: () => ref.read(board.notifier).poll(),
      child: _Pulse(instanceId: instanceId, child: child),
    );
  }
}

class _Pulse extends ConsumerWidget {
  const _Pulse({required this.instanceId, required this.child});

  final String instanceId;

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen<ServiceAnswers<ClientSummary>?>(
      clientBoardProvider(instanceId),
      (previous, next) {
        final answer = next?.firstOrNull;
        if (answer == null || answer.loading) return;
        VisiblePoller.restart(context, ok: answer.failure == null);
      },
    );
    return child;
  }
}
