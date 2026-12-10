library;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/bazarr_localizations.dart';
import 'history_event_tile.dart';
import 'labels.dart';

@immutable
final class SubtitleHistoryFilter {
  const SubtitleHistoryFilter({this.action, this.language, this.provider});

  final SubtitleAction? action;

  final String? language;

  final String? provider;

  bool get isEmpty => action == null && language == null && provider == null;

  SubtitleHistoryFilter withAction(SubtitleAction? value) =>
      SubtitleHistoryFilter(
        action: value,
        language: language,
        provider: provider,
      );

  SubtitleHistoryFilter withLanguage(String? value) => SubtitleHistoryFilter(
    action: action,
    language: value,
    provider: provider,
  );

  SubtitleHistoryFilter withProvider(String? value) => SubtitleHistoryFilter(
    action: action,
    language: language,
    provider: value,
  );

  bool matches(BazarrLocalizations strings, SubtitleHistoryEvent event) =>
      (action == null || event.kind == action) &&
      (language == null ||
          languageLabel(strings, event.language) == language) &&
      (provider == null || serverText(event.provider) == provider);
}

List<SubtitleHistoryEvent> filtered(
  BazarrLocalizations strings,
  SubtitleHistoryFilter filter,
  List<SubtitleHistoryEvent> events,
) => filter.isEmpty
    ? events
    : [
        for (final event in events)
          if (filter.matches(strings, event)) event,
      ];

class SubtitleHistoryFilterBar extends StatelessWidget {
  const SubtitleHistoryFilterBar({
    required this.events,
    required this.filter,
    required this.onChanged,
    super.key,
  });

  final List<SubtitleHistoryEvent> events;

  final SubtitleHistoryFilter filter;

  final ValueChanged<SubtitleHistoryFilter> onChanged;

  @override
  Widget build(BuildContext context) {
    final strings = BazarrLocalizations.of(context);
    final actions = {for (final event in events) event.kind};
    final languages = {
      for (final event in events) languageLabel(strings, event.language),
    }.toList()..sort();
    final providers = {
      for (final event in events) ?serverText(event.provider),
    }.toList()..sort();
    return Wrap(
      spacing: 8,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        WrappingChip.choice(
          label: strings.historyFilterAll,
          selected: filter.action == null,
          onSelected: (_) => onChanged(filter.withAction(null)),
        ),
        for (final kind in SubtitleAction.values)
          if (actions.contains(kind) || filter.action == kind)
            WrappingChip.choice(
              label: actionLook(strings, kind).label,
              avatar: Icon(actionLook(strings, kind).icon, size: 18),
              semanticsLabel: strings.historyActionFilterFor(
                actionLook(strings, kind).label,
              ),
              selected: filter.action == kind,
              onSelected: (_) => onChanged(filter.withAction(kind)),
            ),
        if (languages.length > 1 || filter.language != null)
          _Menu(
            icon: Icons.translate,
            label: filter.language == null
                ? strings.historyFilterLanguage
                : strings.historyFilterLanguageOn(filter.language!),
            clearLabel: strings.historyFilterAnyLanguage,
            choices: languages,
            chosen: filter.language,
            onChosen: (value) => onChanged(filter.withLanguage(value)),
          ),
        if (providers.length > 1 || filter.provider != null)
          _Menu(
            icon: Icons.dns_outlined,
            label: filter.provider == null
                ? strings.historyFilterProvider
                : strings.historyFilterProviderOn(filter.provider!),
            clearLabel: strings.historyFilterAnyProvider,
            choices: providers,
            chosen: filter.provider,
            onChosen: (value) => onChanged(filter.withProvider(value)),
          ),
        if (!filter.isEmpty)
          TextButton(
            onPressed: () => onChanged(const SubtitleHistoryFilter()),
            child: Text(strings.historyFilterClear),
          ),
      ],
    );
  }
}

class _Menu extends StatelessWidget {
  const _Menu({
    required this.icon,
    required this.label,
    required this.clearLabel,
    required this.choices,
    required this.chosen,
    required this.onChosen,
  });

  final IconData icon;

  final String label;

  final String clearLabel;

  final List<String> choices;

  final String? chosen;

  final ValueChanged<String?> onChosen;

  @override
  Widget build(BuildContext context) => MenuAnchor(
    menuChildren: [
      MenuItemButton(onPressed: () => onChosen(null), child: Text(clearLabel)),
      for (final choice in choices)
        MenuItemButton(
          onPressed: () => onChosen(choice),
          leadingIcon: choice == chosen ? const Icon(Icons.check) : null,
          child: Text(choice),
        ),
    ],
    builder: (context, controller, _) => TextButton.icon(
      onPressed: () =>
          controller.isOpen ? controller.close() : controller.open(),
      icon: Icon(icon),
      label: Text(label),
    ),
  );
}
