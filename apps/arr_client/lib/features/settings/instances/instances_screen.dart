library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../../app/navigation/locations.dart';
import '../../../app/providers.dart';
import '../../../app/screens/read_failed.dart';
import '../../../src/l10n/generated/app_localizations.dart';
import '../../home/service_mark.dart';
import 'change_instance.dart';
import 'rename_instance_dialog.dart';
import 'status.dart';

class InstancesScreen extends ConsumerWidget {
  const InstancesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final saved = ref.watch(profileInstancesProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(strings.moreServices),
        actions: [
          IconButton(
            icon: const Icon(Icons.switch_account_outlined),
            tooltip: strings.manageProfiles,
            onPressed: () => context.push(profilesLocation),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: null,
        onPressed: () => context.push(addInstanceLocation),
        icon: const Icon(Icons.add),
        label: Text(strings.addService),
      ),
      body: switch (saved) {
        AsyncData(value: final active?)
            when active.instances.isNotEmpty || active.unreadable.isNotEmpty =>
          _InstanceList(
            key: ValueKey(active.profile.id),
            profile: active.profile,
            instances: active.instances,
            unreadable: active.unreadable,
          ),
        AsyncData() => StateMessage(
          icon: Icons.dns_outlined,
          message: strings.noServicesInProfile,
        ),
        AsyncError(isLoading: false) => ReadFailedMessage(
          onRetry: () => ref.invalidate(profileInstancesProvider),
        ),
        _ => Center(
          child: CircularProgressIndicator(
            semanticsLabel: UiLocalizations.of(context).loading,
          ),
        ),
      },
    );
  }
}

enum _Action { edit, rename, links, enable, disable, moveUp, moveDown, remove }

class _InstanceList extends ConsumerStatefulWidget {
  const _InstanceList({
    required this.profile,
    required this.instances,
    required this.unreadable,
    super.key,
  });

  final Profile profile;
  final List<Instance> instances;
  final List<UnreadableInstance> unreadable;

  @override
  ConsumerState<_InstanceList> createState() => _InstanceListState();
}

class _InstanceListState extends ConsumerState<_InstanceList> {
  List<Instance>? _moved;

  @override
  void didUpdateWidget(_InstanceList old) {
    super.didUpdateWidget(old);
    if (!identical(old.instances, widget.instances)) _moved = null;
  }

  List<Instance> get _shown => _moved ?? widget.instances;

  @override
  Widget build(BuildContext context) {
    final instances = _shown;
    final modules = ref.watch(appServicesProvider).modules;
    return ReorderableListView.builder(
      buildDefaultDragHandles: false,
      padding: const EdgeInsets.only(bottom: 88),
      itemCount: instances.length,
      onReorderItem: _move,
      footer: widget.unreadable.isEmpty
          ? null
          : Column(
              children: [
                for (final one in widget.unreadable) _unreadableTile(one),
              ],
            ),
      itemBuilder: (context, index) => _tile(
        context,
        index,
        instances,
        modules[instances[index].serviceType],
      ),
    );
  }

  Widget _tile(
    BuildContext context,
    int index,
    List<Instance> instances,
    ServiceModule? module,
  ) {
    final strings = AppLocalizations.of(context);
    final instance = instances[index];
    final row = ListTile(
      leading: ServiceMark(descriptor: module?.descriptor, size: 40),
      title: Text(instance.name),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(module?.descriptor.displayName ?? strings.serviceUnsupported),
          Text('${instance.url}'),
          if (!instance.enabled) Text(strings.serviceDisabled),
        ],
      ),
      onTap: module == null ? null : () => _edit(instance),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          PopupMenuButton<_Action>(
            tooltip: strings.serviceOptions(instance.name),
            onSelected: (action) => _act(action, instance),
            itemBuilder: (context) => [
              if (module != null) ...[
                PopupMenuItem(
                  value: _Action.edit,
                  child: Text(strings.serviceEdit),
                ),
                PopupMenuItem(
                  value: _Action.rename,
                  child: Text(strings.serviceRename),
                ),
                if (module.descriptor.category.linksToTargets)
                  PopupMenuItem(
                    value: _Action.links,
                    child: Text(strings.serviceLinks),
                  ),
                PopupMenuItem(
                  value: instance.enabled ? _Action.disable : _Action.enable,
                  child: Text(
                    instance.enabled
                        ? strings.serviceDisable
                        : strings.serviceEnable,
                  ),
                ),
              ],
              if (index > 0)
                PopupMenuItem(
                  value: _Action.moveUp,
                  child: Text(strings.serviceMoveUp),
                ),
              if (index < instances.length - 1)
                PopupMenuItem(
                  value: _Action.moveDown,
                  child: Text(strings.serviceMoveDown),
                ),
              PopupMenuItem(
                value: _Action.remove,
                child: Text(strings.serviceRemove),
              ),
            ],
          ),
          if (instances.length > 1)
            ReorderableDragStartListener(
              index: index,
              child: const SizedBox.square(
                dimension: 48,
                child: Icon(Icons.drag_handle),
              ),
            ),
        ],
      ),
    );
    return Column(
      key: ValueKey(instance.id),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        row,
        if (instance.enabled && module != null)
          Padding(
            padding: const EdgeInsetsDirectional.only(
              start: 56,
              end: 16,
              bottom: 8,
            ),
            child: InstanceStatus(instance: instance, module: module),
          ),
      ],
    );
  }

  Widget _unreadableTile(UnreadableInstance one) {
    final strings = AppLocalizations.of(context);
    return ListTile(
      key: ValueKey(one.id),
      leading: const Icon(Icons.error_outline),
      title: Text(one.name),
      subtitle: Text(strings.serviceUnreadable),
      trailing: PopupMenuButton<_Action>(
        tooltip: strings.serviceOptions(one.name),
        onSelected: (_) => unawaited(_remove(one.id, one.name)),
        itemBuilder: (context) => [
          PopupMenuItem(
            value: _Action.remove,
            child: Text(strings.serviceRemove),
          ),
        ],
      ),
    );
  }

  void _edit(Instance instance) =>
      unawaited(context.push(editInstanceLocation(instance.id)));

  void _act(_Action action, Instance instance) {
    final index = _shown.indexWhere((shown) => shown.id == instance.id);
    if (index < 0) return;
    switch (action) {
      case _Action.edit:
        _edit(instance);
      case _Action.rename:
        unawaited(showRenameInstanceDialog(context, ref, instance));
      case _Action.links:
        unawaited(context.push(instanceLinksLocation(instance.id)));
      case _Action.enable:
        unawaited(_setEnabled(instance, true));
      case _Action.disable:
        unawaited(_setEnabled(instance, false));
      case _Action.moveUp:
        unawaited(_move(index, index - 1));
      case _Action.moveDown:
        unawaited(_move(index, index + 1));
      case _Action.remove:
        unawaited(_remove(instance.id, instance.name));
    }
  }

  Future<void> _move(int from, int to) async {
    if (from == to || to < 0 || to >= _shown.length) return;
    final order = [..._shown];
    final instance = order.removeAt(from);
    order.insert(to, instance);
    setState(() => _moved = order);
    final profiles = ref.read(appServicesProvider).profiles;
    final saved = await _save(
      () => profiles.reorderInstances(widget.profile.id, [
        for (final instance in order) instance.id,
      ]),
    );
    if (!saved && mounted) setState(() => _moved = null);
  }

  Future<void> _setEnabled(Instance instance, bool enabled) async {
    final profiles = ref.read(appServicesProvider).profiles;
    await _save(() async {
      final refused = await changeInstance(
        profiles,
        instance.id,
        enabled: enabled,
      );
      if (refused != null) throw StateError('Refused: ${refused.name}');
    });
  }

  Future<void> _remove(String id, String name) async {
    final strings = AppLocalizations.of(context);
    final services = ref.read(appServicesProvider);
    final profiles = services.profiles;
    var lost = 0;
    final counted = await _save(() async {
      lost = await services.preferences.savedFiltersLostWith(id);
    });
    if (!counted || !mounted) return;
    final consequence = strings.removeServiceConsequence(widget.profile.name);
    final confirmed = await showConfirmDialog(
      context,
      title: strings.removeServiceTitle,
      target: name,
      consequence: lost == 0
          ? consequence
          : '$consequence\n\n${strings.removeServiceSavedFilters(lost)}',
      confirmLabel: strings.removeService,
    );
    if (!confirmed || !mounted) return;
    await _save(() => profiles.deleteInstance(id));
  }

  Future<bool> _save(Future<void> Function() change) async {
    final log = ref.read(appServicesProvider).log;
    final messenger = ScaffoldMessenger.of(context);
    final failed = AppLocalizations.of(context).changeFailed;
    try {
      await change();
      return true;
    } catch (error) {
      log.log(
        LogLevel.warning,
        'A service could not be changed (${error.runtimeType})',
      );
      if (messenger.mounted) {
        messenger.showSnackBar(SnackBar(content: Text(failed)));
      }
      return false;
    }
  }
}
