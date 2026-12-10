import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/generated/bazarr_localizations.dart';
import '../subtitles_route.dart';
import 'bazarr_source.dart';
import 'subtitle_tabs.dart';

class SubtitlesScreen extends StatelessWidget {
  const SubtitlesScreen({
    required this.source,
    required this.name,
    this.initial,
    super.key,
  });

  final BazarrSource source;

  final String name;

  final SubtitleTab? initial;

  @override
  Widget build(BuildContext context) {
    final strings = BazarrLocalizations.of(context);
    return DefaultTabController(
      length: SubtitleTab.values.length,
      initialIndex: initial?.index ?? 0,
      child: Scaffold(
        appBar: AppBar(
          title: Text(name),
          actions: [
            IconButton(
              tooltip: strings.seeProfiles,
              icon: const Icon(Icons.translate),
              onPressed: () => unawaited(
                context.push<void>(profilesRoute(source.instanceId).location),
              ),
            ),
            IconButton(
              tooltip: strings.seeProviders,
              icon: const Icon(Icons.dns_outlined),
              onPressed: () => unawaited(
                context.push<void>(providersRoute(source.instanceId).location),
              ),
            ),
          ],
          bottom: TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              for (final tab in SubtitleTab.values)
                Tab(
                  text: switch (tab) {
                    SubtitleTab.wanted => strings.wantedTab,
                    SubtitleTab.history => strings.historyTab,
                    SubtitleTab.blacklist => strings.blacklistTab,
                    SubtitleTab.browse => strings.browseTab,
                  },
                ),
            ],
          ),
        ),
        body: SafeArea(
          top: false,
          child: TabBarView(
            children: [
              for (final tab in SubtitleTab.values)
                SubtitleTabView(source: source, name: name, tab: tab),
            ],
          ),
        ),
      ),
    );
  }
}
