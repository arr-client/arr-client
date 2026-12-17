library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/prowlarr_localizations.dart';
import 'grabs.dart';
import 'prowlarr_source.dart';
import 'result_filter.dart';
import 'setup_controller.dart';
import 'swarm.dart';

Future<bool> grabSelected(
  BuildContext context,
  WidgetRef ref,
  ProwlarrSource source,
  String name,
  List<Release> releases,
) async {
  final strings = ProwlarrLocalizations.of(context);
  final grabs = ref.read(grabsProvider.notifier);
  final messenger = ScaffoldMessenger.of(context);
  if (releases.isEmpty || releases.length > batchLimit) return false;

  if (!grabs.beginConfirm(#batch)) return false;
  final confirmed = await showConfirmDialog(
    context,
    title: strings.grabManyTitle(releases.length),
    target: [for (final release in releases) releaseTitle(context, release)]
        .join('\n'),
    consequence: [
      strings.grabManyOnce(name),
      if (releases.where((one) => swarmOf(one) == Swarm.dead).length
          case final dead when dead > 0)
        strings.grabManyDeadNote(dead),
    ].join('\n'),
    confirmLabel: strings.grabManyConfirm(releases.length),
    destructive: false,
    options: _BatchClients(source: source, releases: releases),
  );
  grabs.endConfirm(#batch);
  if (!confirmed) return false;

  if (!context.mounted) {
    if (messenger.mounted) {
      messenger.showSnackBar(
        SnackBar(content: Text(strings.grabServiceChanged(name))),
      );
    }
    return false;
  }

  final sending = grabs.grabMany(source, releases);
  if (sending == null) return false;
  final items = await sending;
  final sent = items.where((item) => item.status == BatchStatus.sent).length;
  final unknown = items.any(
    (item) =>
        item.status == BatchStatus.unknown ||
        item.status == BatchStatus.notReported,
  );
  if (!context.mounted) {
    if (messenger.mounted) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            [
              strings.grabManySummary(name, sent, items.length),
              if (unknown) strings.grabManyUnknownNote,
            ].join('\n'),
          ),
          persist: unknown,
          showCloseIcon: unknown,
        ),
      );
    }
    return true;
  }
  await showDialog<void>(
    context: context,
    builder: (context) => _BatchAnswer(name: name, items: items),
  );
  return true;
}

class _BatchClients extends ConsumerWidget {
  const _BatchClients({required this.source, required this.releases});

  final ProwlarrSource source;
  final List<Release> releases;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ProwlarrLocalizations.of(context);
    final ui = UiLocalizations.of(context);
    final theme = Theme.of(context);
    final clients = ref.watch(downloadClientsProvider(source));
    final lines = <String>[];
    switch (clients) {
      case ViewLoading():
        lines.add(strings.grabClientReading);
      case ViewError():
        lines.add(strings.grabManyClientsUnread);
      case ViewData(:final value):
        for (final protocol in const [
          DownloadProtocol.torrent,
          DownloadProtocol.usenet,
        ]) {
          final count = releases
              .where((release) => release.protocol == protocol)
              .length;
          if (count == 0) continue;
          final label = protocol == DownloadProtocol.torrent
              ? ui.releaseTorrent
              : ui.releaseUsenet;
          final offered = clientsFor(value, protocol);
          lines.add(
            offered.isEmpty
                ? strings.grabManyNoClients(label, count)
                : strings.grabManyClientsOf(
                    label,
                    count,
                    offered.map((client) => client.name).join(', '),
                  ),
          );
        }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            strings.grabClientHeading,
            style: theme.textTheme.titleSmall,
          ),
        ),
        const SizedBox(height: 8),
        for (final line in lines) Text(line),
      ],
    );
  }
}

class _BatchAnswer extends StatelessWidget {
  const _BatchAnswer({required this.name, required this.items});

  final String name;
  final List<BatchItem> items;

  @override
  Widget build(BuildContext context) {
    final strings = ProwlarrLocalizations.of(context);
    final theme = Theme.of(context);
    final sent = items.where((item) => item.status == BatchStatus.sent).length;
    final unknown = items.any(
      (item) =>
          item.status == BatchStatus.unknown ||
          item.status == BatchStatus.notReported,
    );
    String status(BatchItem item) => switch (item.status) {
      BatchStatus.sent => strings.grabItemSent,
      BatchStatus.notReported => strings.grabItemNotReported,
      BatchStatus.unknown => strings.grabItemUnknown,
      BatchStatus.skipped => strings.grabItemSkipped,
      BatchStatus.notSent => switch (item.failure) {
        Validation() => strings.grabItemRefusedAll,
        final failure? => strings.grabItemNotSent(
          failureMessage(context, failure),
        ),
        null => strings.grabItemSkipped,
      },
    };
    return AlertDialog(
      scrollable: true,
      title: Semantics(
        liveRegion: true,
        child: Text(strings.grabManyDoneTitle),
      ),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            strings.grabManySummary(name, sent, items.length),
            style: theme.textTheme.titleMedium,
          ),
          if (unknown) ...[
            const SizedBox(height: 8),
            Text(strings.grabManyUnknownNote),
          ],
          for (final item in items) ...[
            const SizedBox(height: 12),
            MergeSemantics(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    releaseTitle(context, item.release),
                    style: theme.textTheme.titleSmall,
                  ),
                  Text(status(item)),
                ],
              ),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(strings.grabManyClose),
        ),
      ],
    );
  }
}
