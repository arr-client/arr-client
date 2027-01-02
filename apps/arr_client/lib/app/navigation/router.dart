import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/activity/history/item_history.dart';
import '../../features/activity/manual_import/manual_import_screen.dart';
import '../../features/activity/queue/queue_details_screen.dart';
import '../../features/calendar/calendar_screen.dart';
import '../../features/discover/discover_page.dart';
import '../../features/discover/music_genre_page.dart';
import '../../features/discover/series_discover_data.dart';
import '../../features/discover/series_facet_page.dart';
import '../../features/home/explore_data.dart';
import '../../features/home/explore_page.dart';
import '../../features/home/service_page.dart';
import '../../features/import_existing/import_screen.dart';
import '../../features/import_lists/import_lists_screen.dart';
import '../../features/library/manage/manage_pages.dart';
import '../../features/library/releases/releases_screen.dart';
import '../../features/onboarding/instance_form_screen.dart';
import '../../features/onboarding/service_picker_screen.dart';
import '../../features/onboarding/service_welcome_screen.dart';
import '../../features/search/add/add_screen.dart';
import '../../features/search/add_request.dart';
import '../../features/search/search_screen.dart';
import '../../features/settings/about/about_screen.dart';
import '../../features/settings/backup/backup_screen.dart';
import '../../features/settings/diagnostics/diagnostic_log_screen.dart';
import '../../features/settings/followed/followed_people_screen.dart';
import '../../features/settings/instances/instances_screen.dart';
import '../../features/settings/instances/links.dart';
import '../../features/settings/licenses_screen.dart';
import '../../features/settings/notifications/notification_settings_screen.dart';
import '../../features/settings/profiles/profiles_screen.dart';
import '../../features/settings/suggestions/suggestions_settings.dart';
import '../../features/statistics/statistics_screen.dart';
import '../../features/status/events_screen.dart';
import '../../features/status/service_health_screen.dart';
import '../../features/status/status_screen.dart';
import '../../features/status/tasks_screen.dart';
import '../../features/status/updates_screen.dart';
import '../../src/l10n/generated/app_localizations.dart';
import '../background/notification_open_page.dart';
import '../background/notification_target.dart';
import '../providers.dart';
import '../screens/destination_screens.dart';
import '../screens/message_page.dart';
import 'destinations.dart';
import 'instance_route.dart';
import 'locations.dart';
import 'shell.dart';

GoRouter createRouter(ModuleRegistry modules) {
  StatefulShellBranch branch(
    AppDestination destination,
    Widget screen, {
    Widget Function(GoRouterState state)? screenOf,
    List<RouteBase> routes = const [],
  }) => StatefulShellBranch(
    routes: [
      GoRoute(
        path: destinationLocation(destination),
        builder: (context, state) => screenOf?.call(state) ?? screen,
        routes: routes,
      ),
    ],
  );

  GoRoute scoped(
    String path,
    Widget Function(BuildContext, ActiveInstance, GoRouterState) builder, {
    String? serviceType,
  }) => GoRoute(
    path: '/instances/:instanceId$path',
    builder: (context, state) => InstanceRoute(
      instanceId: state.pathParameters['instanceId'] ?? '',
      serviceType: serviceType,
      builder: (context, active) => builder(context, active, state),
    ),
  );

  return GoRouter(
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => AppShell(shell: shell),
        branches: [
          branch(
            AppDestination.home,
            const HomeScreen(),
            screenOf: (state) => HomeScreen(
              tonightVisit: state.uri.queryParameters['tonight'] == '1'
                  ? state.uri.queryParameters['at'] ?? '0'
                  : null,
            ),
            routes: [
              GoRoute(
                path: servicePagePath,
                builder: (context, state) {
                  final id = state.pathParameters['instanceId'] ?? '';
                  return ServicePage(key: ValueKey(id), instanceId: id);
                },
                routes: [
                  GoRoute(
                    path: serviceDiscoverPath,
                    builder: (context, state) {
                      final id = state.pathParameters['instanceId'] ?? '';
                      return DiscoverPage(key: ValueKey(id), instanceId: id);
                    },
                    routes: [
                      GoRoute(
                        path: serviceDiscoverGenrePath,
                        builder: (context, state) => MusicGenrePage(
                          key: ValueKey((
                            state.pathParameters['instanceId'],
                            state.uri.queryParameters['name'],
                          )),
                          instanceId: state.pathParameters['instanceId'] ?? '',
                          genre: state.uri.queryParameters['name'] ?? '',
                        ),
                      ),
                      GoRoute(
                        path: serviceDiscoverFacetPath,
                        builder: (context, state) => SeriesFacetPage(
                          key: ValueKey((
                            state.pathParameters['instanceId'],
                            state.uri.queryParameters['kind'],
                            state.uri.queryParameters['name'],
                          )),
                          instanceId: state.pathParameters['instanceId'] ?? '',
                          kind:
                              SeriesFacetKind.values.asNameMap()[state
                                  .uri
                                  .queryParameters['kind']] ??
                              SeriesFacetKind.genre,
                          name: state.uri.queryParameters['name'] ?? '',
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          branch(AppDestination.library, const LibraryScreen()),
          branch(AppDestination.discover, const DiscoverScreen()),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: destinationLocation(AppDestination.activity),
                builder: (context, state) {
                  final query = state.uri.queryParameters;
                  return ActivityScreen(
                    tab: ActivityTab.values.asNameMap()[query['tab']],
                    visit: query['at'],
                  );
                },
              ),
            ],
          ),
          branch(
            AppDestination.more,
            const MoreScreen(),
            routes: [
              for (final entry in MoreEntry.values)
                GoRoute(
                  path: morePath(entry),
                  builder: (context, state) => entry == MoreEntry.services
                      ? const InstancesScreen()
                      : MorePage(entry: entry),
                  routes: [
                    if (entry == MoreEntry.settings) ...[
                      GoRoute(
                        path: backupPath,
                        builder: (context, state) => const BackupScreen(),
                      ),
                      GoRoute(
                        path: notificationSettingsPath,
                        builder: (context, state) =>
                            const NotificationSettingsScreen(),
                      ),
                      GoRoute(
                        path: suggestionsSettingsPath,
                        builder: (context, state) =>
                            const SuggestionsSettingsScreen(),
                      ),
                      GoRoute(
                        path: serviceHealthPath,
                        builder: (context, state) =>
                            const ServiceHealthScreen(),
                      ),
                      GoRoute(
                        path: followedPeoplePath,
                        builder: (context, state) =>
                            const FollowedPeopleScreen(),
                      ),
                      GoRoute(
                        path: diagnosticLogPath,
                        builder: (context, state) =>
                            const DiagnosticLogScreen(),
                      ),
                      GoRoute(
                        path: aboutPath,
                        builder: (context, state) => const AboutScreen(),
                        routes: [
                          GoRoute(
                            path: licensesPath,
                            builder: (context, state) => const LicensesScreen(),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: calendarPath,
        builder: (context, state) => MorePage(
          entry: MoreEntry.calendar,
          calendarTab: CalendarTab.values
              .asNameMap()[state.uri.queryParameters['tab']],
        ),
      ),
      GoRoute(
        path: explorePath,
        builder: (context, state) {
          final genre = state.uri.queryParameters['genre'];
          final length = ExploreLength.values
              .asNameMap()[state.uri.queryParameters['length']];
          return ExplorePage(
            key: ValueKey(state.uri.toString()),
            choice: genre != null
                ? ExploreChoice.genre(genre)
                : length != null
                ? ExploreChoice.lengthOf(length)
                : null,
          );
        },
      ),
      GoRoute(
        path: searchLocation,
        builder: (context, state) => SearchScreen(
          initialTerm: state.uri.queryParameters['term'],
          initialKind: MediaKind.values
              .asNameMap()[state.uri.queryParameters['kind']],
        ),
      ),
      GoRoute(
        path: addLocation,
        builder: (context, state) {
          final strings = AppLocalizations.of(context);
          return switch (state.extra) {
            final AddRequest request => AddScreen(
              key: ObjectKey(request),
              request: request,
            ),
            _ => MessagePage(
              title: strings.addItem,
              message: strings.pageUnknown,
            ),
          };
        },
      ),
      GoRoute(
        path: addInstanceLocation,
        builder: (context, state) => const ServicePickerScreen(),
        routes: [
          GoRoute(
            path: ':serviceType',
            builder: (context, state) => InstanceFormScreen.add(
              serviceType: state.pathParameters['serviceType'] ?? '',
            ),
          ),
        ],
      ),
      GoRoute(
        path: editInstancePath,
        builder: (context, state) => InstanceFormScreen.edit(
          instanceId: state.pathParameters['instanceId'] ?? '',
        ),
      ),
      GoRoute(
        path: serviceWelcomePath,
        builder: (context, state) {
          final id = state.pathParameters['instanceId'] ?? '';
          return ServiceWelcomeScreen(key: ValueKey(id), instanceId: id);
        },
      ),
      GoRoute(
        path: instanceStatisticsPath,
        builder: (context, state) {
          final id = state.pathParameters['instanceId'] ?? '';
          return StatisticsScreen(key: ValueKey(id), instanceId: id);
        },
      ),
      GoRoute(
        path: instanceStatusPath,
        builder: (context, state) {
          final id = state.pathParameters['instanceId'] ?? '';
          return StatusScreen(key: ValueKey(id), instanceId: id);
        },
      ),
      GoRoute(
        path: instanceImportListsPath,
        builder: (context, state) {
          final id = state.pathParameters['instanceId'] ?? '';
          return ImportListsScreen(key: ValueKey(id), instanceId: id);
        },
      ),
      GoRoute(
        path: instanceImportPath,
        builder: (context, state) {
          final id = state.pathParameters['instanceId'] ?? '';
          return ImportExistingScreen(key: ValueKey(id), instanceId: id);
        },
      ),
      GoRoute(
        path: instanceTasksPath,
        builder: (context, state) {
          final id = state.pathParameters['instanceId'] ?? '';
          return TasksScreen(key: ValueKey(id), instanceId: id);
        },
      ),
      GoRoute(
        path: instanceUpdatesPath,
        builder: (context, state) {
          final id = state.pathParameters['instanceId'] ?? '';
          return UpdatesScreen(key: ValueKey(id), instanceId: id);
        },
      ),
      GoRoute(
        path: instanceEventsPath,
        builder: (context, state) {
          final id = state.pathParameters['instanceId'] ?? '';
          return EventsScreen(key: ValueKey(id), instanceId: id);
        },
      ),
      GoRoute(
        path: instanceLinksPath,
        builder: (context, state) {
          final id = state.pathParameters['instanceId'] ?? '';
          return InstanceLinksScreen(key: ValueKey(id), instanceId: id);
        },
      ),
      for (final module in modules.modules)
        for (final screen in module.routes())
          scoped(
            '/${screen.path}',
            serviceType: module.id,
            (context, active, state) => screen.builder(
              context,
              active.context,
              {...state.pathParameters, ...state.uri.queryParameters},
            ),
          ),
      scoped('/open/:place', (context, active, state) {
        final place = NotificationPlace.values
            .asNameMap()[state.pathParameters['place']];
        if (place == null) {
          return MessagePage(message: AppLocalizations.of(context).pageUnknown);
        }
        return Consumer(
          builder: (context, ref, _) => NotificationOpenPage(
            instance: active,
            place: place,
            scope: ref.watch(scopeProvider),
            item: itemQueryRef(active.instance.id, state.uri.queryParameters),
            queueId: int.tryParse(state.uri.queryParameters['queue'] ?? ''),
          ),
        );
      }),
      scoped(
        '/queue/:queueId',
        (context, active, state) => QueueDetailsScreen(
          instanceId: active.instance.id,
          queueId: int.tryParse(state.pathParameters['queueId'] ?? ''),
        ),
      ),
      scoped(
        '/queue/:queueId/import',
        (context, active, state) => ManualImportScreen(
          key: ValueKey(state.pathParameters['queueId']),
          instance: active,
          queueId: int.tryParse(state.pathParameters['queueId'] ?? ''),
        ),
      ),
      scoped('/${InstanceFlow.releases.name}', (context, active, state) {
        final strings = AppLocalizations.of(context);
        return switch (releaseTarget(
          active.instance.id,
          state.uri.queryParameters,
        )) {
          final target? => ReleasesScreen(
            key: ValueKey(target),
            instance: active,
            target: target,
          ),
          null => MessagePage(
            title: strings.releases,
            message: strings.pageUnknown,
          ),
        };
      }),
      editItemRoute(),
      deleteItemRoute(),
      scoped('/${InstanceFlow.history.name}', (context, active, state) {
        final strings = AppLocalizations.of(context);
        return switch (itemQueryRef(
          active.instance.id,
          state.uri.queryParameters,
        )) {
          final item? => ItemHistoryScreen(
            key: ValueKey(item),
            instance: active,
            item: item,
          ),
          null => MessagePage(
            title: strings.itemHistory,
            message: strings.pageUnknown,
          ),
        };
      }),
      scoped(
        '/$itemPlaceholderPath',
        (context, active, state) =>
            PlaceholderPage(title: state.uri.queryParameters['title'] ?? ''),
      ),
      GoRoute(
        path: profilesLocation,
        builder: (context, state) => const ProfilesScreen(),
      ),
      for (final path in ['', '/:rest(.*)'])
        scoped(
          path,
          (context, active, state) =>
              MessagePage(message: AppLocalizations.of(context).pageUnknown),
        ),
    ],
    errorBuilder: (context, state) =>
        MessagePage(message: AppLocalizations.of(context).pageUnknown),
  );
}
