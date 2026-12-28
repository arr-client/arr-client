library;

import 'dart:async';

import 'package:arr_client/app/localization.dart';
import 'package:arr_client/app/navigation/locations.dart';
import 'package:arr_client/app/providers.dart';
import 'package:arr_client/features/calendar/calendar_screen.dart';
import 'package:arr_client/features/calendar/today.dart';
import 'package:arr_client/src/l10n/generated/app_localizations.dart';
import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/support.dart';

class FakeServer {
  final releases = <CalendarEvent>[];

  final unmonitoredReleases = <CalendarEvent>[];

  final imports = <DateTime, List<ImportedItem>>{};

  ServiceFailure? failure;

  Completer<void>? held;

  var hasDetails = false;

  final ranges = <(DateTime, DateTime)>[];

  final unmonitoredAsked = <bool>[];
  final days = <DateTime>[];

  final options = <ServerOption>[];

  var kind = MediaKind.movie;
}

class FakeUpcoming {
  final pages = <DiscoveryCategory, List<List<DiscoveryTitle>>>{};

  final asks = <(DiscoveryCategory, int)>[];

  ServiceFailure? failure;

  Completer<void>? held;

  var permissions = <ServicePermission>{
    ServicePermission.requestMovies,
    ServicePermission.requestSeries,
    ServicePermission.autoApproveMovies,
    ServicePermission.autoApproveSeries,
  };

  void movies(List<DiscoveryTitle> titles) =>
      pages[DiscoveryCategory.upcomingMovies] = [titles];

  void series(List<DiscoveryTitle> titles) =>
      pages[DiscoveryCategory.upcomingSeries] = [titles];

  int get reads => asks.length;
}

DiscoveryTitle upcoming(
  int tmdbId,
  String name,
  DateTime day, {
  DiscoveryMediaType type = DiscoveryMediaType.movie,
  Availability availability = Availability.unknown,
  Availability availability4k = Availability.unknown,
  RequestStatus? requestStatus,
  RequestStatus? requestStatus4k,
  bool hasActiveRequest = false,
  List<ExistingRequest> requests = const [],
  bool poster = false,
}) => DiscoveryTitle(
  tmdbId: tmdbId,
  mediaType: type,
  title: name,
  year: day.year,
  releaseDate: day,
  availability: availability,
  availability4k: availability4k,
  requestStatus: requestStatus,
  requestStatus4k: requestStatus4k,
  hasActiveRequest: hasActiveRequest,
  requests: requests,
  poster: poster
      ? MediaImage(
          type: MediaImageType.poster,
          remoteUrl: Uri.parse('https://images.invalid/$tmdbId.jpg'),
        )
      : null,
);

class _Seerr implements DiscoveryProvider, RequestProvider {
  _Seerr(this.server, this.instanceId);

  final FakeUpcoming server;
  final String instanceId;

  @override
  ServiceResult<ResultPage<DiscoveryTitle>> discover(
    DiscoveryCategory category, {
    int page = 1,
  }) async {
    server.asks.add((category, page));
    await server.held?.future;
    if (server.failure case final failure?) return Err(failure);
    final pages = server.pages[category] ?? const <List<DiscoveryTitle>>[];
    return Ok(
      ResultPage(
        items: page <= pages.length ? pages[page - 1] : const [],
        page: page,
        hasMore: page < pages.length,
      ),
    );
  }

  @override
  ModuleRoute detailRoute(DiscoveryTitle title) =>
      ModuleRoute(instanceId: instanceId, path: 'items/title-${title.tmdbId}');

  @override
  ModuleRoute requestRoute(DiscoveryTitle title, {required bool is4k}) =>
      ModuleRoute(
        instanceId: instanceId,
        path: 'items/request-${title.tmdbId}',
      );

  @override
  ServiceResult<SessionUser> session() async =>
      Ok(SessionUser(id: 1, name: 'Me', permissions: server.permissions));

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _SeerrModule extends FakeModule {
  _SeerrModule(this.server, {required bool requests})
    : super(
        'seerr-calendar',
        offers: {
          CapabilityKind.discovery,
          if (requests) CapabilityKind.request,
        },
      );

  final FakeUpcoming server;

  @override
  T? capability<T extends Capability>(InstanceContext context) {
    final _Seerr seerr = _Seerr(server, context.instance.id);
    final Capability? found = switch (T) {
      const (DiscoveryProvider) => seerr,
      const (RequestProvider) => seerr,
      _ => null,
    };
    return found as T?;
  }
}

class _Calendar implements CalendarProvider {
  _Calendar(this.server);

  final FakeServer server;

  Future<Result<List<T>, ServiceFailure>> _answer<T>(List<T> value) async {
    await server.held?.future;
    final failure = server.failure;
    return failure == null ? Ok(value) : Err(failure);
  }

  @override
  ServiceResult<List<CalendarEvent>> events(
    DateTime from,
    DateTime to, {
    bool unmonitored = false,
  }) {
    server.ranges.add((from, to));
    server.unmonitoredAsked.add(unmonitored);
    return _answer([
      for (final event in [
        ...server.releases,
        if (unmonitored) ...server.unmonitoredReleases,
      ])
        if (!event.date.isBefore(from) && event.date.isBefore(to)) event,
    ]);
  }

  @override
  ServiceResult<List<ImportedItem>> importedOn(DateTime day) {
    server.days.add(day);
    return _answer(server.imports[day] ?? []);
  }

  @override
  ServiceResult<List<ImportedItem>> recentlyAdded() async => const Ok([]);
}

class _Details implements LibraryProvider {
  _Details(this.server, this.instanceId);

  final FakeServer server;
  final String instanceId;

  @override
  MediaKind get itemKind => server.kind;

  @override
  ServiceResult<List<ServerOption>> options() async => Ok(server.options);

  @override
  ModuleRoute detailRoute(ItemRef ref) => server.hasDetails
      ? ModuleRoute(instanceId: instanceId, path: 'items/${ref.remoteId}')
      : throw UnimplementedError();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _CalendarModule extends FakeModule {
  _CalendarModule(this.commands)
    : super(
        'calendar',
        offers: {
          CapabilityKind.calendar,
          CapabilityKind.library,
          if (commands.isNotEmpty) CapabilityKind.command,
        },
      );

  final Map<String, LibraryCommands> commands;

  final servers = <String, FakeServer>{};

  @override
  T? capability<T extends Capability>(InstanceContext context) {
    final server = servers.putIfAbsent(context.instance.name, FakeServer.new);
    final Capability? found = switch (T) {
      const (CalendarProvider) => _Calendar(server),
      const (LibraryProvider) => _Details(server, context.instance.id),
      const (CommandProvider) => commands[context.instance.name],
      _ => null,
    };
    return found as T?;
  }
}

class CalendarHarness {
  CalendarHarness._(this.app, this._module, this.ids, this.now, this.seerr);

  final FakeUpcoming? seerr;

  final TestApp app;
  final _CalendarModule _module;

  final Map<String, String> ids;

  DateTime now;

  FakeServer server(String name) =>
      _module.servers.putIfAbsent(name, FakeServer.new);

  static Future<CalendarHarness> start(
    WidgetTester tester, {
    required DateTime now,
    List<String> names = const ['Films', 'Shows'],
    Size size = const Size(400, 800),
    Map<String, LibraryCommands> commands = const {},
    bool withSeerr = false,
    bool seerrRequests = true,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final module = _CalendarModule(commands);
    final upcoming = withSeerr ? FakeUpcoming() : null;
    final seerrModule = upcoming == null
        ? null
        : _SeerrModule(upcoming, requests: seerrRequests);
    final app = await TestApp.start(tester, modules: [module, ?seerrModule]);
    final ids = {for (final name in names) name: await app.add(module, name)};
    if (seerrModule != null) ids['Seerr'] = await app.add(seerrModule, 'Seerr');
    return CalendarHarness._(app, module, ids, now, upcoming);
  }

  void release(
    String name,
    String title,
    DateTime date, {
    int id = 1,
    CalendarDateKind kind = CalendarDateKind.digitalRelease,
    ItemState state = ItemState.missing,
    String? group,
    MediaKind mediaKind = MediaKind.movie,
    EpisodeSlot? slot,
    Set<int>? tags,
    bool onlyWhenUnmonitored = false,
    List<MediaImage> images = const [],
  }) =>
      (onlyWhenUnmonitored
              ? server(name).unmonitoredReleases
              : server(name).releases)
          .add(
            CalendarEvent(
              itemRef: ItemRef(
                instanceId: ids[name]!,
                kind: mediaKind,
                remoteId: id,
              ),
              title: title,
              groupTitle: group,
              date: date,
              dateKind: kind,
              state: state,
              slot: slot,
              tagIds: tags,
              images: images,
            ),
          );

  void imported(
    String name,
    String title,
    DateTime at, {
    int? id = 1,
    MediaKind mediaKind = MediaKind.movie,
    List<MediaImage> images = const [],
  }) {
    final local = at.toLocal();
    (server(
      name,
    ).imports[DateTime(local.year, local.month, local.day)] ??= []).add(
      ImportedItem(
        title: title,
        importedAt: at.toUtc(),
        itemRef: id == null
            ? null
            : ItemRef(instanceId: ids[name]!, kind: mediaKind, remoteId: id),
        quality: const Quality(id: 7, name: 'WEBDL-1080p'),
        images: images,
      ),
    );
  }

  Future<void> pump(
    WidgetTester tester, {
    CalendarTab? tab = CalendarTab.agenda,
    double textScale = 1,
    bool settle = true,
    int? firstWeekday,
    bool trueBlack = false,
    DisplayPreferences display = const DisplayPreferences(),
    TextDirection? direction,
  }) async {
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => CalendarScreen(initialTab: tab),
        ),
        GoRoute(
          path: '/service/:instanceId/discover',
          builder: (context, state) => Scaffold(
            body: Text('discover ${state.pathParameters['instanceId']}'),
          ),
        ),
        GoRoute(
          path: '/instances/:instanceId/$itemPlaceholderPath',
          builder: (context, state) => Scaffold(
            body: Text('placeholder of ${state.uri.queryParameters['title']}'),
          ),
        ),
        GoRoute(
          path: '/instances/:instanceId/releases',
          builder: (context, state) => Scaffold(
            body: Text(
              'releases of ${state.uri.queryParameters['kind']} ${state.uri.queryParameters['item']}'
              ' on ${state.pathParameters['instanceId']}',
            ),
          ),
        ),
        GoRoute(
          path: '/instances/:instanceId/items/:itemId',
          builder: (context, state) => Scaffold(
            body: Text('details of ${state.pathParameters['itemId']}'),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appServicesProvider.overrideWithValue(app.services),
          clockProvider.overrideWithValue(() => now),
        ],
        retry: (_, _) => null,
        child: MaterialApp.router(
          theme: ArrTheme.light(),
          darkTheme: ArrTheme.dark(trueBlack: trueBlack),
          localizationsDelegates: [
            if (firstWeekday != null) _FirstWeekday(firstWeekday),
            ...appLocalizationsDelegates,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) {
            final scoped = DisplayFormatsScope(
              preferences: display,
              child: MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(textScale)),
                child: child!,
              ),
            );
            return direction == null
                ? scoped
                : Directionality(textDirection: direction, child: scoped);
          },
          routerConfig: router,
        ),
      ),
    );
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 10));
      }
    }
  }

  Future<void> stop(WidgetTester tester) => app.stop(tester);
}

class _FirstWeekday extends LocalizationsDelegate<MaterialLocalizations> {
  const _FirstWeekday(this.index);

  final int index;

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<MaterialLocalizations> load(Locale locale) async => _Material(index);

  @override
  bool shouldReload(_FirstWeekday old) => old.index != index;
}

class _Material extends DefaultMaterialLocalizations {
  const _Material(this.index);

  final int index;

  @override
  int get firstDayOfWeekIndex => index;
}
