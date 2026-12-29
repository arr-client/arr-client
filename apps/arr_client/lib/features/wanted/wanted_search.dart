library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/composition.dart';
import '../../app/providers.dart';
import '../../src/l10n/generated/app_localizations.dart';
import 'wanted_controller.dart';
import 'wanted_tile.dart';

final wantedSearchesProvider = NotifierProvider<WantedSearches, Set<String>>(
  WantedSearches.new,
);

class WantedSearches extends Notifier<Set<String>> {
  @override
  Set<String> build() => const {};

  Future<Result<Command, ServiceFailure>>? send(
    ActiveInstance instance,
    List<LibraryItem> items,
  ) => sendTargets(instance, [for (final item in items) MediaTarget(item.ref)]);

  Future<Result<Command, ServiceFailure>>? sendTargets(
    ActiveInstance instance,
    List<MediaTarget> targets,
  ) {
    final id = instance.instance.id;
    if (state.contains(id)) return null;
    state = {...state, id};
    return _send(instance, targets);
  }

  Future<Result<Command, ServiceFailure>> _send(
    ActiveInstance instance,
    List<MediaTarget> targets,
  ) async {
    final log = ref.read(appServicesProvider).log;
    try {
      final commands = instance.capability(CapabilityKind.command);
      if (!instance.isCurrent || commands == null) {
        return const Err(Unreachable());
      }
      return await commands.search(targets);
    } catch (error) {
      log.log(LogLevel.error, 'A search failed (${error.runtimeType})');
      return const Err(OutcomeUnknown());
    } finally {
      state = {...state}..remove(instance.instance.id);
    }
  }
}

List<LibraryItem> searchable(
  ActiveInstance instance,
  Iterable<LibraryItem> items,
) {
  final commands = instance.capability(CapabilityKind.command);
  if (commands == null) return const [];
  return [
    for (final item in items)
      if (commands.supports(CommandAction.search, MediaTarget(item.ref))) item,
  ];
}

typedef SearchBatch = ({ActiveInstance instance, List<LibraryItem> items});

Future<void> searchWanted(
  BuildContext context,
  WidgetRef ref,
  List<SearchBatch> batches, {
  required void Function(String instanceId) onRefresh,
  VoidCallback? onSent,
}) async {
  final strings = AppLocalizations.of(context);
  final items = [for (final batch in batches) ...batch.items];
  if (items.isEmpty) return;
  final removals = _Removals(ref.read(appServicesProvider));
  try {
    if (items.length > 1) {
      final confirmed = await showConfirmDialog(
        context,
        title: strings.wantedSearchSelectedTitle(items.length),
        target: [
          for (final (:instance, items: own) in batches)
            strings.wantedItemsOn(own.length, instance.instance.name),
        ].join('\n'),
        consequence: _consequence(strings, items),
        confirmLabel: strings.wantedSearchConfirm(items.length),
        destructive: false,
      );
      if (!confirmed || !context.mounted) return;
    }
    onSent?.call();
    await _send(context, ref, removals.without(batches), onRefresh);
  } finally {
    removals.close();
  }
}

Future<void> searchAllWanted(
  BuildContext context,
  WidgetRef ref,
  List<ActiveInstance> instances,
  WantedKind kind, {
  required void Function(String instanceId) onRefresh,
  WantedQuery query = const WantedQuery(),
  List<String> leftOut = const [],
}) async {
  final strings = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  void say(String message) {
    if (messenger.mounted) {
      messenger.showSnackBar(SnackBar(content: Text(message)));
    }
  }

  final removals = _Removals(ref.read(appServicesProvider));
  try {
    final batches = <SearchBatch>[];
    for (final instance in instances) {
      final name = instance.instance.name;
      final result = await showDialog<Result<WantedPages, ServiceFailure>>(
        context: context,
        barrierDismissible: false,
        builder: (context) =>
            _ReadingAll(instance: instance, kind: kind, query: query),
      );
      if (!instance.isCurrent) {
        return say(strings.releaseServiceChanged(name));
      }
      if (!context.mounted) return;
      switch (result) {
        case null:
          return;
        case Err(:final error):
          return say(
            strings.wantedReadAllFailed(name, failureMessage(context, error)),
          );
        case Ok(:final value):
          final items = removals.left(searchable(instance, value.items));
          if (items.isEmpty) {
            onRefresh(instance.instance.id);
            say(strings.wantedNothingToSearch(name));
          } else {
            batches.add((instance: instance, items: items));
          }
      }
    }
    if (batches.isEmpty) return;
    final items = [for (final batch in batches) ...batch.items];
    final confirmed = await showConfirmDialog(
      context,
      title: switch (kind) {
        WantedKind.missing => strings.wantedSearchAllMissingTitle,
        WantedKind.cutoffUnmet => strings.wantedSearchAllCutoffTitle,
      },
      target: [
        for (final (:instance, items: own) in batches)
          strings.wantedItemsOn(own.length, instance.instance.name),
        for (final name in leftOut) strings.wantedLeftOut(name),
      ].join('\n'),
      consequence: _consequence(strings, items),
      confirmLabel: strings.wantedSearchConfirm(items.length),
      destructive: false,
    );
    if (!confirmed || !context.mounted) return;
    await _send(context, ref, removals.without(batches), onRefresh);
  } finally {
    removals.close();
  }
}

class _Removals {
  _Removals(AppServices services) {
    _subscription = services.cache.removals.listen(_gone.add);
  }

  final _gone = <ItemRef>{};
  late final StreamSubscription<ItemRef> _subscription;

  List<LibraryItem> left(List<LibraryItem> items) => [
    for (final item in items)
      if (!isGone(item, _gone)) item,
  ];

  List<SearchBatch> without(List<SearchBatch> batches) => [
    for (final (:instance, :items) in batches)
      (instance: instance, items: left(items)),
  ];

  void close() => unawaited(_subscription.cancel());
}

String _consequence(AppLocalizations strings, List<LibraryItem> items) {
  int count(ItemState state) =>
      items.where((item) => item.state == state).length;
  final unreleased = count(ItemState.unreleased);
  final downloading = count(ItemState.downloading);
  final warnings = [
    if (unreleased > 0) strings.wantedIncludesUnreleased(unreleased),
    if (downloading > 0) strings.wantedIncludesDownloading(downloading),
  ];
  return [
    if (warnings.isNotEmpty) warnings.join('\n'),
    strings.wantedSearchConsequence,
  ].join('\n\n');
}

Future<void> _send(
  BuildContext context,
  WidgetRef ref,
  List<SearchBatch> batches,
  void Function(String instanceId) onRefresh,
) async {
  final strings = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final searches = ref.read(wantedSearchesProvider.notifier);
  final sent = <(SearchBatch, Future<Result<Command, ServiceFailure>?>)>[];
  for (final batch in batches) {
    if (!batch.instance.isCurrent || batch.items.isEmpty) {
      sent.add((batch, Future.value()));
    } else if (searches.send(batch.instance, batch.items) case final result?) {
      sent.add((batch, result));
    }
  }
  if (sent.isEmpty) return;

  String accepted(SearchBatch batch) => switch (batch.items) {
    [final item] => strings.wantedSearchAcceptedOne(
      batch.instance.instance.name,
      wantedItemName(context, strings, item),
    ),
    final items => strings.wantedSearchAccepted(
      batch.instance.instance.name,
      items.length,
    ),
  };
  final answers = <(SearchBatch, Result<Command, ServiceFailure>?)>[];
  String line(SearchBatch batch, Result<Command, ServiceFailure>? result) {
    final name = batch.instance.instance.name;
    return switch (result) {
      null when batch.items.isEmpty => strings.wantedNothingToSearch(name),
      null => strings.releaseServiceChanged(name),
      Ok() => accepted(batch),
      Err(error: OutcomeUnknown()) => strings.wantedSearchUnknown(
        batch.items.length,
        name,
      ),
      Err(error: NotFound()) => strings.wantedSearchFailed(
        name,
        UiLocalizations.of(messenger.context).itemGone,
      ),
      Err(:final error) => strings.wantedSearchFailed(
        name,
        failureMessage(messenger.context, error),
      ),
    };
  }

  await runAction<void>(
    context,
    action: () async {
      for (final (batch, result) in sent) {
        answers.add((batch, await result));
      }
      return answers.every((answer) => answer.$2 is Ok)
          ? const Ok(null)
          : const Err(Conflict());
    },
    acceptedMessage: [for (final (batch, _) in sent) accepted(batch)]
        .join('\n'),
    describeFailure: (_) =>
        [for (final (batch, result) in answers) line(batch, result)].join('\n'),
    onRefresh: () {},
  );
  for (final (batch, result) in answers) {
    if (result case Err(error: OutcomeUnknown() || NotFound())) {
      onRefresh(batch.instance.instance.id);
    }
  }
}

class _ReadingAll extends ConsumerStatefulWidget {
  const _ReadingAll({
    required this.instance,
    required this.kind,
    required this.query,
  });

  final ActiveInstance instance;
  final WantedKind kind;

  final WantedQuery query;

  @override
  ConsumerState<_ReadingAll> createState() => _ReadingAllState();
}

class _ReadingAllState extends ConsumerState<_ReadingAll> {
  var _found = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_read());
  }

  Future<void> _read() async {
    final instance = widget.instance;
    final provider = instance.capability(CapabilityKind.wanted);
    final log = ref.read(appServicesProvider).log;
    await null;
    final result = instance.instance.authFailed
        ? Err<WantedPages, ServiceFailure>(instance.instance.authFailure)
        : provider == null
        ? null
        : await readWantedPages(
            provider,
            widget.kind,
            query: widget.query,
            log: log,
            proceed: () => mounted && instance.isCurrent,
            onPage: (found) {
              if (mounted) setState(() => _found = found);
            },
          );
    if (mounted && (ModalRoute.of(context)?.isCurrent ?? false)) {
      Navigator.pop(context, result);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    return AlertDialog(
      scrollable: true,
      title: Text(strings.wantedReadingAll),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(strings.wantedFoundSoFar(_found)),
          const SizedBox(height: 16),
          LinearProgressIndicator(
            semanticsLabel: UiLocalizations.of(context).loading,
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(UiLocalizations.of(context).cancel),
        ),
      ],
    );
  }
}
