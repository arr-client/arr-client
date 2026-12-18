library;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/bazarr_localizations.dart';
import '../models/poster_image.dart';
import 'bazarr_source.dart';
import 'labels.dart';
import 'poster_thumb.dart';

typedef ActionLook = ({String label, IconData icon, ItemState state});

ActionLook actionLook(BazarrLocalizations strings, SubtitleAction kind) =>
    switch (kind) {
      SubtitleAction.deleted => (
        label: strings.actionDeleted,
        icon: Icons.delete_outline,
        state: ItemState.missing,
      ),
      SubtitleAction.downloaded => (
        label: strings.actionDownloaded,
        icon: Icons.download_outlined,
        state: ItemState.downloaded,
      ),
      SubtitleAction.manuallyDownloaded => (
        label: strings.actionManuallyDownloaded,
        icon: Icons.touch_app_outlined,
        state: ItemState.downloaded,
      ),
      SubtitleAction.upgraded => (
        label: strings.actionUpgraded,
        icon: Icons.upgrade,
        state: ItemState.downloading,
      ),
      SubtitleAction.uploaded => (
        label: strings.actionUploaded,
        icon: Icons.upload_outlined,
        state: ItemState.downloaded,
      ),
      SubtitleAction.synchronized => (
        label: strings.actionSynchronized,
        icon: Icons.sync,
        state: ItemState.unreleased,
      ),
      SubtitleAction.translated => (
        label: strings.actionTranslated,
        icon: Icons.translate,
        state: ItemState.unreleased,
      ),
      SubtitleAction.other => (
        label: strings.actionOther,
        icon: Icons.help_outline,
        state: ItemState.unmonitored,
      ),
    };

class _Badge extends StatelessWidget {
  const _Badge({required this.label, required this.icon, required this.state});

  final String label;
  final IconData icon;
  final ItemState state;

  @override
  Widget build(BuildContext context) {
    final tone = ItemStateColors.ofContext(context).of(state);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: tone.container,
        border: Border.all(color: tone.accent),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: tone.accent),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                label,
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: tone.onContainer,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class HistoryEventTile extends StatelessWidget {
  const HistoryEventTile({
    required this.event,
    required this.onTap,
    this.onBlacklist,
    this.showTitle = true,
    this.byDay = false,
    this.source,
    super.key,
  });

  final BazarrSource? source;

  final SubtitleHistoryEvent event;

  final VoidCallback? onTap;

  final VoidCallback? onBlacklist;

  final bool showTitle;

  final bool byDay;

  @override
  Widget build(BuildContext context) {
    final strings = BazarrLocalizations.of(context);
    final look = actionLook(strings, event.kind);
    final tone = ItemStateColors.ofContext(context).of(look.state);
    final states = [
      look.label,
      if (event.blacklisted) strings.historyBlacklisted,
      if (event.upgradable) strings.historyUpgradable,
    ];
    final when = byDay ? event.when : null;
    final details = [
      ?serverText(event.action),
      strings.historyLanguage(languageLabel(strings, event.language)),
      if (serverText(event.provider) case final provider?)
        strings.provider(provider),
      if (serverText(event.score) case final score?) strings.score(score),
    ];
    final shown = when != null
        ? formatTime(context, when)
        : serverText(event.whenText);
    final spoken = when != null
        ? formatSpokenWhen(context, when)
        : serverText(event.whenText);
    final lines = [...details, ?spoken];
    final title = serverText(event.title) ?? strings.untitled;
    final source = this.source;
    final tile = StateAccent(
      state: look.state,
      child: Semantics(
        button: onTap != null,
        excludeSemantics: true,
        onTap: onTap,
        label: strings.historyEventLabel(
          states.join(', '),
          showTitle ? title : languageLabel(strings, event.language),
          lines.join('. '),
        ),
        child: ListTile(
          contentPadding: const EdgeInsetsDirectional.only(start: 12, end: 8),
          tileColor: tone.container.withAlpha(90),
          titleAlignment: ListTileTitleAlignment.top,
          leading: source == null
              ? null
              : PosterThumb(
                  source: source,
                  image: wantedPoster(event.mediaRef),
                  title: title,
                ),
          title: showTitle ? Text(title) : null,
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    _Badge(
                      label: look.label,
                      icon: look.icon,
                      state: look.state,
                    ),
                    if (event.blacklisted)
                      _Badge(
                        label: strings.historyBlacklisted,
                        icon: Icons.block,
                        state: ItemState.missing,
                      ),
                    if (event.upgradable)
                      _Badge(
                        label: strings.historyUpgradable,
                        icon: Icons.arrow_circle_up,
                        state: ItemState.needsAttention,
                      ),
                  ],
                ),
              ),
              for (final line in details) Text(line),
              if (shown != null) Text(shown, semanticsLabel: spoken),
            ],
          ),
          trailing: onTap == null ? null : const Icon(Icons.chevron_right),
          onTap: onTap,
        ),
      ),
    );
    final onBlacklist = this.onBlacklist;
    if (onBlacklist == null) return tile;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        tile,
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            onPressed: onBlacklist,
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
            icon: const Icon(Icons.delete_forever),
            label: Text(
              strings.blacklistAddButton,
              semanticsLabel: strings.blacklistAddFor(
                languageLabel(strings, event.language),
                title,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
