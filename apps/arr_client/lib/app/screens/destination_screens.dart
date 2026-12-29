library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../features/activity/history/blocklist_screen.dart';
import '../../features/activity/history/history_tab.dart';
import '../../features/activity/queue/queue_tab.dart';
import '../../features/calendar/calendar_screen.dart';
import '../../features/discover/discover_browse.dart';
import '../../features/discover/discover_waiting.dart';
import '../../features/home/home_body.dart';
import '../../features/home/profile_switcher.dart';
import '../../features/home/refresh_home.dart';
import '../../features/library/books_section.dart';
import '../../features/library/library_controller.dart';
import '../../features/library/library_request.dart';
import '../../features/library/library_view_body.dart';
import '../../features/onboarding/empty_home.dart';
import '../../features/onboarding/shared_link_note.dart';
import '../../features/settings/settings_screen.dart';
import '../../features/wanted/wanted_screen.dart';
import '../../src/l10n/generated/app_localizations.dart';
import '../navigation/destination_panes.dart';
import '../navigation/destinations.dart';
import '../navigation/locations.dart';
import '../providers.dart';
import 'message_page.dart';
import 'read_failed.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({this.tonightVisit, super.key});

  final String? tonightVisit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final saved = ref.watch(profileInstancesProvider);
    return Scaffold(
      appBar: AppBar(
        title: switch (saved) {
          AsyncData(value: final active?) => ProfileSwitcher(
            active: active.profile,
          ),
          _ => Text(strings.navHome),
        },
        actions: [
          if (saved.value?.instances.isNotEmpty ?? false)
            IconButton(
              icon: const Icon(Icons.refresh),
              tooltip: strings.homeRefresh,
              onPressed: () => unawaited(refreshHome(ref)),
            ),
          ..._searchActions(context, ref),
        ],
      ),
      body: switch (saved) {
        AsyncData(value: final active?) when active.instances.isNotEmpty =>
          SharedLinkHold(
            hasServices: true,
            child: HomeBody(
              instances: active.instances,
              tonightVisit: tonightVisit,
            ),
          ),
        AsyncData() => const SharedLinkHold(
          hasServices: false,
          child: EmptyHome(),
        ),
        AsyncError(isLoading: false) => ReadFailedMessage(
          onRetry: () => ref.invalidate(profileInstancesProvider),
        ),
        _ => const _Loading(),
      },
    );
  }
}

class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key});

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  MediaKind? _requested;
  String? _visit;
  var _seen = 0;
  var _ready = false;

  @override
  void initState() {
    super.initState();
    ref.listenManual(libraryRequestProvider, (_, request) {
      if (request == null || request.consumed || request.serial <= _seen) {
        return;
      }
      _seen = request.serial;
      void take() {
        _requested = request.kind == MediaKind.book
            ? MediaKind.author
            : request.kind;
        _visit = '${request.serial}';
      }

      if (_ready) {
        setState(take);
      } else {
        take();
      }
    }, fireImmediately: true);
    _ready = true;
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final tabs = Navigation.of(ref.watch(scopeProvider)).libraryTabs;
    final kinds = [
      for (final tab in tabs)
        switch (tab) {
          LibraryTab.movies => MediaKind.movie,
          LibraryTab.series => MediaKind.series,
          LibraryTab.music => MediaKind.artist,
          LibraryTab.books => MediaKind.author,
        },
    ];
    final list = _Tabbed(
      title: strings.navLibrary,
      initialIndex: _requested == null
          ? 0
          : kinds.indexOf(_requested!).clamp(0, kinds.length),
      visit: _visit,
      actions: [
        if (kinds.isNotEmpty)
          Builder(
            builder: (context) => IconButton(
              icon: const Icon(Icons.refresh),
              tooltip: strings.libraryRefresh,
              onPressed: () {
                final kind = kinds[DefaultTabController.of(context).index];
                final shown = kind == MediaKind.author
                    ? ref.read(booksSectionProvider)
                    : kind;
                unawaited(ref.read(libraryProvider(shown).notifier).refresh());
              },
            ),
          ),
        ..._searchActions(context, ref),
      ],
      tabs: [
        for (final tab in tabs)
          switch (tab) {
            LibraryTab.movies => strings.tabMovies,
            LibraryTab.series => strings.tabSeries,
            LibraryTab.music => strings.tabMusic,
            LibraryTab.books => strings.tabBooks,
          },
      ],
      views: [
        for (final kind in kinds)
          kind == MediaKind.author
              ? const BooksLibrary()
              : LibraryViewBody(kind: kind),
      ],
    );
    return DestinationPanes(destination: AppDestination.library, list: list);
  }
}

class DiscoverScreen extends ConsumerWidget {
  const DiscoverScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final tabs = Navigation.of(ref.watch(scopeProvider)).discoverTabs;
    return _Tabbed(
      title: strings.navDiscover,
      actions: _searchActions(context, ref),
      tabs: [
        for (final tab in tabs)
          switch (tab) {
            DiscoverTab.browse => strings.tabBrowse,
            DiscoverTab.requests => strings.tabRequests,
            DiscoverTab.issues => strings.tabIssues,
          },
      ],
      views: [
        for (final tab in tabs)
          switch (tab) {
            DiscoverTab.browse => const DiscoverBrowse(),
            DiscoverTab.requests ||
            DiscoverTab.issues => _RequestServicesTab(tab: tab),
          },
      ],
    );
  }
}

class _RequestServicesTab extends ConsumerWidget {
  const _RequestServicesTab({required this.tab});

  final DiscoverTab tab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scope = ref.watch(scopeProvider);
    return ListView(
      children: [
        if (scope != null)
          for (final (active, provider) in scope.providers(
            CapabilityKind.request,
          ))
            if (offersTab(tab, active.permissions))
              ListTile(
                minTileHeight: 48,
                title: Text(active.instance.name),
                subtitle: tab == DiscoverTab.requests
                    ? _waitingNote(context, ref, active.instance.id)
                    : null,
                trailing: const Icon(Icons.chevron_right),
                onTap: () => unawaited(() async {
                  await context.push<void>(
                    (tab == DiscoverTab.issues
                            ? provider.issuesRoute()
                            : provider.requestsRoute())
                        .location,
                  );
                  if (context.mounted) {
                    await reloadWaiting(ref, active.instance.id);
                  }
                }()),
              ),
      ],
    );
  }
}

Widget? _waitingNote(BuildContext context, WidgetRef ref, String instanceId) {
  final strings = AppLocalizations.of(context);
  final pending = waitingApprovals(ref, instanceId);
  final unread = waitingUnread(ref, instanceId);
  if (pending == null && unread == null) return null;
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (pending != null) Text(strings.requestBoardNeedsApproval(pending)),
      if (unread != null) Text(strings.discoverWaitingUnread),
    ],
  );
}

class ActivityScreen extends ConsumerWidget {
  const ActivityScreen({this.tab, this.visit, super.key});

  final ActivityTab? tab;

  final String? visit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final tabs = Navigation.of(ref.watch(scopeProvider)).activityTabs;
    final chosen = tabs.indexWhere((offered) => offered == tab);
    final list = _Tabbed(
      title: strings.navActivity,
      initialIndex: chosen < 0 ? 0 : chosen,
      visit: visit,
      tabs: [
        for (final tab in tabs)
          switch (tab) {
            ActivityTab.queue => strings.tabQueue,
            ActivityTab.history => strings.tabHistory,
          },
      ],
      views: [
        for (final tab in tabs)
          switch (tab) {
            ActivityTab.queue => const QueueTab(),
            ActivityTab.history => const HistoryTab(),
          },
      ],
    );
    return DestinationPanes(
      destination: AppDestination.activity,
      visit: visit,
      list: list,
    );
  }
}

class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(strings.navMore)),
      body: ListView(
        children: [
          for (final entry in Navigation.of(
            ref.watch(scopeProvider),
          ).moreEntries)
            ListTile(
              leading: Icon(_moreIcon(entry)),
              title: Text(_moreTitle(strings, entry)),
              onTap: () => context.go(moreLocation(entry)),
            ),
        ],
      ),
    );
  }
}

class MorePage extends ConsumerWidget {
  const MorePage({required this.entry, this.calendarTab, super.key});

  final MoreEntry entry;

  final CalendarTab? calendarTab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final scope = ref.watch(scopeProvider);
    final title = _moreTitle(strings, entry);
    if (scope != null && !Navigation.of(scope).moreEntries.contains(entry)) {
      return MessagePage(title: title, message: strings.notOffered);
    }
    if (entry == MoreEntry.calendar) {
      return CalendarScreen(initialTab: calendarTab);
    }
    if (entry == MoreEntry.wanted) return const WantedScreen();
    if (entry == MoreEntry.blocklist) return const BlocklistScreen();
    if (entry == MoreEntry.settings) return const SettingsScreen();
    final owned = switch (entry) {
      MoreEntry.subtitles => [
        if (scope != null)
          for (final (active, provider) in scope.providers(
            CapabilityKind.subtitle,
          ))
            (active.instance.name, provider.entryRoute()),
      ],
      MoreEntry.indexerSearch => [
        if (scope != null)
          for (final (active, provider) in scope.providers(
            CapabilityKind.indexerSearch,
          ))
            (active.instance.name, provider.entryRoute()),
      ],
      _ => null,
    };
    if (owned == null) return PlaceholderPage(title: title);
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: ListView(
        children: [
          for (final (name, route) in owned)
            ListTile(
              title: Text(name),
              onTap: () => context.push(route.location),
            ),
        ],
      ),
    );
  }
}

IconData _moreIcon(MoreEntry entry) => switch (entry) {
  MoreEntry.calendar => Icons.calendar_month_outlined,
  MoreEntry.wanted => Icons.bookmark_border_outlined,
  MoreEntry.blocklist => Icons.block_outlined,
  MoreEntry.subtitles => Icons.subtitles_outlined,
  MoreEntry.indexerSearch => Icons.manage_search_outlined,
  MoreEntry.services => Icons.dns_outlined,
  MoreEntry.settings => Icons.settings_outlined,
};

String _moreTitle(AppLocalizations strings, MoreEntry entry) => switch (entry) {
  MoreEntry.calendar => strings.moreCalendar,
  MoreEntry.wanted => strings.moreWanted,
  MoreEntry.blocklist => strings.moreBlocklist,
  MoreEntry.subtitles => strings.moreSubtitles,
  MoreEntry.indexerSearch => strings.moreIndexerSearch,
  MoreEntry.services => strings.moreServices,
  MoreEntry.settings => strings.moreSettings,
};

List<Widget> _searchActions(BuildContext context, WidgetRef ref) => [
  if (Navigation.of(ref.watch(scopeProvider)).canSearch)
    IconButton(
      icon: const Icon(Icons.search),
      tooltip: AppLocalizations.of(context).search,
      onPressed: () => context.push(searchLocation),
    ),
];

class _Tabbed extends StatelessWidget {
  const _Tabbed({
    required this.title,
    required this.tabs,
    required this.views,
    this.actions = const [],
    this.initialIndex = 0,
    this.visit,
  });

  final int initialIndex;

  final String? visit;

  final String title;
  final List<String> tabs;

  final List<Widget> views;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    if (tabs.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: Text(title)),
        body: const _Loading(),
      );
    }
    return DefaultTabController(
      key: ValueKey('${tabs.join('\n')}\n$visit'),
      initialIndex: initialIndex,
      length: tabs.length,
      child: Scaffold(
        appBar: AppBar(
          title: Text(title),
          actions: actions,
          bottom: TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [for (final tab in tabs) Tab(text: tab)],
          ),
        ),
        body: TabBarView(children: views),
      ),
    );
  }
}

class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) => Center(
    child: CircularProgressIndicator(
      semanticsLabel: UiLocalizations.of(context).loading,
    ),
  );
}
