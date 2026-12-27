library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/providers.dart';
import '../../src/l10n/generated/app_localizations.dart';
import 'calendar_look.dart';
import 'calendar_options_data.dart';
import 'not_in_library_data.dart';

Future<void> showCalendarLegend(BuildContext context) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => const CalendarLegend(),
    );

Future<void> showCalendarOptions(BuildContext context) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => const CalendarOptionsSheet(),
    );

typedef TagGroup = ({
  String instanceId,
  String name,
  List<(InstanceOptionId, String)> tags,
});

final calendarTagChoicesProvider = FutureProvider.autoDispose<List<TagGroup>>((
  ref,
) async {
  final scope = ref.watch(scopeProvider);
  if (scope == null) return const [];
  final groups = <TagGroup>[];
  for (final (active, provider) in scope.providers(CapabilityKind.library)) {
    if (provider.itemKind case != MediaKind.series && != MediaKind.movie) {
      continue;
    }
    final result = await provider.options();
    if (result case Ok(:final value)) {
      final tags = [
        for (final option in value)
          if (option.kind == ServerOptionKind.tag)
            (InstanceOptionId(active.instance.id, option.id), option.label),
      ];
      if (tags.isNotEmpty) {
        groups.add((
          instanceId: active.instance.id,
          name: active.instance.name,
          tags: tags,
        ));
      }
    }
  }
  return groups;
});

class _SheetBody extends StatelessWidget {
  const _SheetBody({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final margin = screenMargin(MediaQuery.sizeOf(context).width);
    return SingleChildScrollView(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          margin,
          0,
          margin,
          16 + MediaQuery.viewPaddingOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text, {this.large = false});

  final String text;

  final bool large;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.only(top: large ? 0 : 16, bottom: 8),
      child: Semantics(
        header: true,
        child: Text(
          text,
          style: large
              ? theme.textTheme.titleLarge
              : theme.textTheme.titleSmall,
        ),
      ),
    );
  }
}

class CalendarLegend extends StatelessWidget {
  const CalendarLegend({super.key});

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return _SheetBody(
      children: [
        _Heading(strings.calendarLegend, large: true),
        _Heading(strings.calendarLegendStatuses),
        for (final status in CalendarStatus.values)
          MergeSemantics(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  StatusChip(status),
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      status.hint(strings),
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
          ),
        _Heading(strings.calendarLegendMarkers),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final marker in CalendarMarker.values) MarkerChip(marker),
          ],
        ),
        const SizedBox(height: 16),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: FilledButton(
            onPressed: () => Navigator.pop(context),
            child: Text(strings.calendarLegendClose),
          ),
        ),
      ],
    );
  }
}

class CalendarOptionsSheet extends ConsumerWidget {
  const CalendarOptionsSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final options = ref.watch(calendarOptionsProvider);
    final notifier = ref.read(calendarOptionsProvider.notifier);
    final groups = ref.watch(calendarTagChoicesProvider).value ?? const [];
    final hasSeerr =
        ref
            .watch(scopeProvider)
            ?.providers(CapabilityKind.discovery)
            .isNotEmpty ??
        false;
    final unlistedFailed =
        ref
            .watch(notInLibraryProvider)
            ?.any((answer) => answer.failure != null) ??
        false;

    Widget toggle(
      String title,
      String hint,
      bool value,
      CalendarOptions Function(bool value) change,
    ) => SwitchListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(title),
      subtitle: Text(hint),
      value: value,
      onChanged: (on) => notifier.change(change(on)),
    );

    Set<InstanceOptionId> toggled(InstanceOptionId id, bool on) =>
        on ? {...options.tags, id} : options.tags.difference({id});

    return _SheetBody(
      children: [
        _Heading(strings.calendarOptions, large: true),
        Text(
          strings.calendarOptionsShown,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        toggle(
          strings.calendarOptionShowUnmonitored,
          strings.calendarOptionShowUnmonitoredHint,
          options.showUnmonitored,
          (on) => options.copyWith(showUnmonitored: on),
        ),
        toggle(
          strings.calendarOptionCollapse,
          strings.calendarOptionCollapseHint,
          options.collapse,
          (on) => options.copyWith(collapse: on),
        ),
        toggle(
          strings.calendarOptionInformation,
          strings.calendarOptionInformationHint,
          options.showEpisodeInformation,
          (on) => options.copyWith(showEpisodeInformation: on),
        ),
        toggle(
          strings.calendarOptionPremieres,
          strings.calendarOptionPremieresHint,
          options.premieresOnly,
          (on) => options.copyWith(premieresOnly: on),
        ),
        if (hasSeerr) ...[
          toggle(
            strings.calendarOptionShowNotInLibrary,
            strings.calendarOptionShowNotInLibraryHint,
            options.showNotInLibrary,
            (on) => options.copyWith(showNotInLibrary: on),
          ),
          if (options.showNotInLibrary && unlistedFailed)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  Expanded(
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        strings.calendarNotInLibraryFailed,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => unawaited(
                      ref.read(notInLibraryProvider.notifier).reload(),
                    ),
                    child: Text(
                      UiLocalizations.of(context).retry,
                      semanticsLabel: strings.calendarNotInLibraryRetry,
                    ),
                  ),
                ],
              ),
            ),
        ],
        _Heading(strings.calendarOptionTags),
        Text(
          strings.calendarOptionTagsHint,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 8),
        if (groups.isEmpty)
          Text(strings.calendarOptionTagsNone)
        else
          for (final group in groups) ...[
            if (groups.length > 1)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(group.name, style: theme.textTheme.labelMedium),
              ),
            Wrap(
              spacing: 8,
              children: [
                for (final (id, label) in group.tags)
                  WrappingChip.filter(
                    label: label,
                    selected: options.tags.contains(id),
                    onSelected: (on) => notifier.change(
                      options.copyWith(tags: toggled(id, on)),
                    ),
                  ),
              ],
            ),
          ],
        const SizedBox(height: 16),
        OverflowBar(
          alignment: MainAxisAlignment.end,
          spacing: 8,
          overflowAlignment: OverflowBarAlignment.end,
          children: [
            TextButton(
              onPressed: options == const CalendarOptions()
                  ? null
                  : () => notifier.change(const CalendarOptions()),
              child: Text(strings.calendarOptionsReset),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context),
              child: Text(strings.calendarOptionsDone),
            ),
          ],
        ),
      ],
    );
  }
}
