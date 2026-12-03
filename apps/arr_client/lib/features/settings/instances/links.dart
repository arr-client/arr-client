/// The links of a subtitle service to the movie and series services it serves
/// (data-model.md Instance.links, spec FR-051). The user chooses them: nothing
/// is guessed.
library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../../app/composition.dart';
import '../../../app/providers.dart';
import '../../../app/screens/message_page.dart';
import '../../../src/l10n/generated/app_localizations.dart';
import 'change_instance.dart';

/// The radio value for no link; an instance's id is never empty.
const _none = '';

/// Links the subtitle service [instanceId] to at most one movie and one series
/// service of its profile. A choice is saved as it is made.
class InstanceLinksScreen extends ConsumerStatefulWidget {
  const InstanceLinksScreen({required this.instanceId, super.key});

  final String instanceId;

  @override
  ConsumerState<InstanceLinksScreen> createState() =>
      _InstanceLinksScreenState();
}

class _InstanceLinksScreenState extends ConsumerState<InstanceLinksScreen> {
  /// A choice is being saved. Another one meanwhile would be made from the
  /// links as they were, and take the first one back.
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
        if (modules[saved.instance.serviceType]?.descriptor.category !=
            ModuleCategory.subtitles) {
          return MessagePage(message: strings.pageUnknown);
        }
        final linkedIds = {
          for (final link in saved.instance.links) link.instanceId,
        };
        final targets = <ModuleCategory, List<Instance>>{};
        for (final other in saved.siblings) {
          final category = modules[other.serviceType]?.descriptor.category;
          // A service the app cannot use is not offered for a new link, as the
          // add sheet does not offer it; one already linked stays, to be seen
          // and replaced.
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
      case AsyncError():
        return MessagePage(message: strings.loadFailed);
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
                // In a fixed order, whatever that of the services.
                for (final category in ModuleCategory.values)
                  if (targets[category] case final candidates?) ...[
                    Padding(
                      padding: padding.add(
                        const EdgeInsets.only(top: 16, bottom: 8),
                      ),
                      child: Semantics(
                        header: true,
                        child: Text(
                          category == ModuleCategory.movies
                              ? strings.categoryMovies
                              : strings.categorySeries,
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
          // Holds no secret: an address has no user information or query.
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

  /// Links the service of [category] to [targetId], or to none of that kind.
  Future<void> _choose(ModuleCategory category, String? targetId) async {
    if (_saving) return;
    _saving = true;
    // Taken now: the page may be gone by the time the change fails.
    final services = ref.read(appServicesProvider);
    final messenger = ScaffoldMessenger.of(context);
    final failed = AppLocalizations.of(context).changeFailed;
    try {
      final refused = await _link(services, category, targetId);
      if (refused != null) throw StateError('Refused: ${refused.name}');
    } catch (error) {
      // The type only: the text of an error may quote an address or a secret.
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
    // Read here: what the page shows may be out of date.
    final instance = await profiles.instance(widget.instanceId);
    if (instance == null) return null;
    final saved = await profiles.savedInstances(instance.profileId);
    // One that cannot be read is not offered, but a link to it is replaced by
    // another of its kind like any.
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
        // Those to services of the other kind stay.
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
