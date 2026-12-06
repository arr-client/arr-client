library;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../../src/l10n/generated/app_localizations.dart';
import 'history_event_tile.dart';
import 'history_kinds.dart';

Future<void> showHistoryDetails(
  BuildContext context,
  HistoryEvent event, {
  String? instanceName,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useRootNavigator: true,
  useSafeArea: true,
  showDragHandle: true,
  builder: (context) => HistoryDetails(event, instanceName: instanceName),
);

class HistoryDetails extends StatelessWidget {
  const HistoryDetails(this.event, {this.instanceName, super.key});

  final HistoryEvent event;

  final String? instanceName;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final style = historyKindStyle(strings, event.eventType);
    final tone = switch (style.state) {
      final state? => ItemStateColors.ofContext(context).of(state),
      null => null,
    };
    String? detail(String key) => serverText(event.details[key]);
    final episode = event.episode;
    final lines = [
      if (serverText(event.seriesTitle) case final name?)
        event.itemRef?.kind == MediaKind.movie
            ? strings.historyDetailMovie(name)
            : strings.historyDetailSeries(name),
      if (episode != null)
        strings.historyDetailEpisode(
          historyEventEpisodeLabel(context, strings, episode),
        ),
      if (serverText(event.sourceTitle) case final name?)
        strings.historyDetailRelease(name),
      strings.historyDetailDate(
        strings.historyDateAndTime(
          formatDay(context, event.date),
          formatTime(context, event.date),
        ),
      ),
      if (serverText(event.quality?.name) case final name?)
        strings.historyDetailQuality(name),
      if (event.languages.isNotEmpty)
        strings.historyDetailLanguages(event.languages.join(', ')),
      if (event.customFormats.isNotEmpty)
        strings.historyDetailFormats(event.customFormats.join(', ')),
      if (event.customFormatScore case final score?)
        strings.historyDetailScore(score),
      if (detail('indexer') case final value?) strings.historyIndexer(value),
      if (detail('downloadClientName') ?? detail('downloadClient')
          case final value?)
        strings.historyDownloadClient(value),
      if (detail('releaseGroup') case final value?)
        strings.historyReleaseGroup(value),
      if (detail('message') case final value?) strings.historyMessage(value),
      if (detail('reason') case final value?) strings.historyReason(value),
      if (detail('importedPath') case final value?)
        strings.historyDetailImportedTo(value),
      if (detail('droppedPath') case final value?)
        strings.historyDetailSource(value),
      if (instanceName case final name?) strings.historyDetailService(name),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final margin = screenMargin(constraints.maxWidth);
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
              children: [
                Semantics(
                  header: true,
                  child: Row(
                    children: [
                      Icon(style.icon, color: tone?.accent),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          style.label,
                          style: theme.textTheme.titleLarge,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                for (final line in lines)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Text(line),
                  ),
                const SizedBox(height: 8),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: FilledButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(strings.historyDetailClose),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
