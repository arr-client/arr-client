library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../../app/composition.dart';
import '../../../app/providers.dart';
import '../../../app/screens/message_page.dart';
import '../../../app/screens/read_failed.dart';
import '../../../src/l10n/generated/app_localizations.dart';
import '../../onboarding/category_label.dart';
import 'change_instance.dart';

const _none = '';

class InstanceLinksScreen extends ConsumerStatefulWidget {
  const InstanceLinksScreen({required this.instanceId, super.key});

  final String instanceId;

  @override
  ConsumerState<InstanceLinksScreen> createState() =>
      _InstanceLinksScreenState();
}

class _InstanceLinksScreenState extends ConsumerState<InstanceLinksScreen> {
  var _saving = false;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final modules = ref.watch(appServicesProvider).modules;
    switch (ref.watch(instanceSiblingsProvider(widget.instanceId))) {
      case AsyncData(value: null):
        return MessagePage(
          title: strings.serviceLinks,
          message: strings.instanceRemoved,
        );
      case AsyncData(value: final saved?):
        if (modules[saved.instance.serviceType]
                ?.descriptor
                .category
                .linksToTargets !=
            true) {
          return MessagePage(message: strings.pageUnknown);
        }
        final linkedIds = {
          for (final link in saved.instance.links) link.instanceId,
        };
        final targets = <ModuleCategory, List<Instance>>{};
        for (final other in saved.siblings) {
          final category = modules[other.serviceType]?.descriptor.category;
          if (category != null &&
              isSubtitleTarget(category) &&
              (other.isUsable || linkedIds.contains(other.id))) {
            (targets[category] ??= []).add(other);
          }
        }
        if (targets.isEmpty) {
          return MessagePage(
            title: strings.serviceLinks,
            message: strings.linksNoTargets,
          );
        }
        return _page(context, saved.instance, targets);
      case AsyncError(isLoading: false):
        return ReadFailedPage(
          onRetry: () =>
              ref.invalidate(instanceSiblingsProvider(widget.instanceId)),
        );
      default:
        return const LoadingPage();
    }
  }

  Widget _page(
    BuildContext context,
    Instance instance,
    Map<ModuleCategory, List<Instance>> targets,
  ) {
    final strings = AppLocalizations.of(context);
    final linked = {for (final link in instance.links) link.instanceId};
    return Scaffold(
      appBar: AppBar(title: Text(strings.serviceLinks)),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final padding = EdgeInsets.symmetric(
              horizontal: screenMargin(constraints.maxWidth),
            );
            return ListView(
              padding: const EdgeInsets.only(top: 8, bottom: 16),
              children: [
                Padding(
                  padding: padding,
                  child: Text(strings.linksExplanation(instance.name)),
                ),
                for (final category in ModuleCategory.values)
                  if (targets[category] case final candidates?) ...[
                    Padding(
                      padding: padding.add(
                        const EdgeInsets.only(top: 16, bottom: 8),
                      ),
                      child: Semantics(
                        header: true,
                        child: Text(
                          categoryLabel(strings, category),
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                      ),
                    ),
                    RadioGroup<String>(
                      groupValue:
                          candidates
                              .where((target) => linked.contains(target.id))
                              .firstOrNull
                              ?.id ??
                          _none,
                      onChanged: (chosen) {
                        if (chosen != null) {
                          unawaited(
                            _choose(category, chosen == _none ? null : chosen),
                          );
                        }
                      },
                      child: Column(
                        children: [
                          RadioListTile<String>(
                            contentPadding: padding,
                            value: _none,
                            title: Text(strings.linksNone),
                          ),
                          for (final target in candidates)
                            _target(strings, target, padding),
                        ],
                      ),
                    ),
                  ],
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _target(
    AppLocalizations strings,
    Instance target,
    EdgeInsets padding,
  ) {
    final module = ref.read(appServicesProvider).modules[target.serviceType]!;
    return RadioListTile<String>(
      key: ValueKey(target.id),
      contentPadding: padding,
      value: target.id,
      title: Text(target.name),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(module.descriptor.displayName),
          Text('${target.url}'),
          if (!target.enabled) Text(strings.serviceDisabled),
          if (!target.isUsable)
            Text(
              target.unsupportedVersion != null
                  ? strings.linksUnsupported
                  : strings.linksNotRead,
            ),
        ],
      ),
    );
  }

  Future<void> _choose(ModuleCategory category, String? targetId) async {
    if (_saving) return;
    _saving = true;
    final services = ref.read(appServicesProvider);
    final messenger = ScaffoldMessenger.of(context);
    final failed = AppLocalizations.of(context).changeFailed;
    try {
      final refused = await _link(services, category, targetId);
      if (refused != null) throw StateError('Refused: ${refused.name}');
    } catch (error) {
      services.log.log(
        LogLevel.warning,
        'A link could not be saved (${error.runtimeType})',
      );
      if (messenger.mounted) {
        messenger.showSnackBar(SnackBar(content: Text(failed)));
      }
    } finally {
      _saving = false;
    }
  }

  Future<RuleViolation?> _link(
    AppServices services,
    ModuleCategory category,
    String? targetId,
  ) async {
    final profiles = services.profiles;
    final instance = await profiles.instance(widget.instanceId);
    if (instance == null) return null;
    final saved = await profiles.savedInstances(instance.profileId);
    final types = {
      for (final other in saved.instances) other.id: other.serviceType,
      for (final other in saved.unreadable) other.id: other.serviceType,
    };
    final others = {
      for (final MapEntry(:key, :value) in types.entries)
        key: services.modules[value]?.descriptor.category,
    };
    return changeInstance(
      profiles,
      instance.id,
      links: [
        for (final link in instance.links)
          if (others[link.instanceId] != category) link,
        if (targetId != null)
          InstanceLink(
            type: InstanceLinkType.subtitlesFor,
            instanceId: targetId,
          ),
      ],
    );
  }
}
