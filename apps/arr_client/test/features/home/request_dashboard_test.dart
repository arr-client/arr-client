library;

import 'package:arr_client/app/localization.dart';
import 'package:arr_client/app/providers.dart';
import 'package:arr_client/features/calendar/today.dart';
import 'package:arr_client/features/home/service_page.dart';
import 'package:arr_client/features/home/service_tiles.dart';
import 'package:arr_client/src/l10n/generated/app_localizations.dart';
import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../../app/support.dart';
import '../../text_fits.dart';

final _noon = DateTime(2026, 11, 26, 12);

const _counts = RequestCounts(
  pending: 3,
  processing: 2,
  available: 7,
  declined: 1,
  failed: 2,
);

const _quota = Quota(
  movies: QuotaUsage(used: 2, limit: 5, days: 7),
  series: QuotaUsage(used: 1),
);

RequestBoard _board({
  RequestCounts counts = _counts,
  RequestScope scope = RequestScope.everyone,
  Quota? quota = _quota,
  OpenIssues? issues,
}) => RequestBoard(counts: counts, scope: scope, quota: quota, issues: issues);

class _Server implements RequestOverview {
  var answer = _board();
  ServiceFailure? failure;
  var reads = 0;

  @override
  ServiceResult<RequestBoard> board() async {
    reads++;
    final failed = failure;
    return failed == null ? Ok(answer) : Err(failed);
  }

  @override
  Stream<RequestSend> get sends => const Stream.empty();

  @override
  ServiceResult<ResultPage<MediaRequest>> list({
    int page = 1,
    bool pendingOnly = false,
    bool ownOnly = false,
    bool failedOnly = false,
  }) async => Ok(ResultPage(items: const [], page: page, hasMore: false));

  @override
  ModuleRoute requestsRoute({
    RequestStateFilter? state,
    RequestScope? scope,
    int? counted,
  }) => ModuleRoute(
    instanceId: 'i',
    path: 'seerr/requests',
    query: {
      if (state != null) 'state': state.name,
      if (state != null && scope != null) 'scope': scope.name,
      if (state != null && counted != null) 'counted': '$counted',
    },
  );

  @override
  ModuleRoute issuesRoute({bool openOnly = false}) => ModuleRoute(
    instanceId: 'i',
    path: 'seerr/issues',
    query: {if (openOnly) 'state': 'open'},
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Health implements HealthProvider {
  var issues = <HealthIssue>[];

  @override
  bool get providesDiskSpace => false;

  @override
  ServiceResult<List<HealthIssue>> health() async => Ok(issues);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Module extends FakeModule {
  _Module(this.server, this.health, Set<ServicePermission> permissions)
    : super(
        'seerr',
        offers: const {CapabilityKind.request, CapabilityKind.health},
        category: ModuleCategory.requests,
        permissions: permissions,
      );

  final _Server server;
  final _Health health;

  @override
  T? capability<T extends Capability>(InstanceContext context) {
    final Capability? found = switch (T) {
      const (RequestProvider) => server,
      const (HealthProvider) => health,
      _ => null,
    };
    return found as T?;
  }
}

const _manager = {
  ServicePermission.manageRequests,
  ServicePermission.viewIssues,
};

class _Harness {
  _Harness._(this.app, this.server, this.health, this.id, this.tiles);

  final TestApp app;
  final _Server server;
  final _Health health;
  final String id;
  final bool tiles;

  static Future<_Harness> start(
    WidgetTester tester, {
    required Size size,
    bool tiles = false,
    Set<ServicePermission> permissions = _manager,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final server = _Server();
    final health = _Health();
    final module = _Module(server, health, permissions);
    final app = await TestApp.start(tester, modules: [module]);
    final id = await app.add(module, 'Requests');
    return _Harness._(app, server, health, id, tiles);
  }

  Future<void> pump(
    WidgetTester tester, {
    double textScale = 1,
    ThemeMode mode = ThemeMode.system,
    bool trueBlack = false,
    void Function(String location)? onOpen,
  }) async {
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => tiles
              ? Scaffold(
                  body: Consumer(
                    builder: (context, ref, _) => ServiceTiles(
                      instances: [
                        for (final active
                            in ref.watch(scopeProvider)?.instances ??
                                const <ActiveInstance>[])
                          active.instance,
                      ],
                    ),
                  ),
                )
              : ServicePage(instanceId: id),
        ),
        GoRoute(
          path: '/instances/:id/:path(.*)',
          builder: (context, state) {
            onOpen?.call(state.uri.toString());
            return ServicePage(instanceId: id);
          },
        ),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appServicesProvider.overrideWithValue(app.services),
          clockProvider.overrideWithValue(() => _noon),
        ],
        retry: (_, _) => null,
        child: MaterialApp.router(
          routerConfig: router,
          theme: ArrTheme.light(),
          darkTheme: ArrTheme.dark(trueBlack: trueBlack),
          themeMode: mode,
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
        ),
      ),
    );
    await settle(tester);
    await tester.pumpAndSettle();
  }

  Future<void> stop(WidgetTester tester) => app.stop(tester);
}

Color? _colourOf(WidgetTester tester, String label) {
  final box = tester.widget<DecoratedBox>(
    find
        .ancestor(of: find.text(label), matching: find.byType(DecoratedBox))
        .first,
  );
  return (box.decoration as BoxDecoration).color;
}

ItemStateColors _states(WidgetTester tester, String label) =>
    ItemStateColors.ofContext(tester.element(find.text(label)));

void main() {
  testWidgets('the page counts the requests by state, in words and icons', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final harness = await _Harness.start(tester, size: const Size(400, 2400));
    await harness.pump(tester);

    expect(find.text('Requests'), findsWidgets);
    for (final (label, count) in [
      ('Waiting for approval', 3),
      ('Approved or processing', 2),
      ('Available', 7),
      ('Declined', 1),
      ('Failed', 2),
    ]) {
      expect(
        find.bySemanticsLabel(RegExp('^$count\\s+$label')),
        findsOneWidget,
        reason: label,
      );
    }
    expect(find.byIcon(Icons.schedule), findsOneWidget);
    expect(find.byIcon(Icons.downloading), findsOneWidget);
    expect(find.byIcon(Icons.check_circle_outline), findsWidgets);
    expect(find.byIcon(Icons.block), findsOneWidget);
    expect(find.byIcon(Icons.error_outline), findsOneWidget);
    expect(find.text('Counts of every request on this server'), findsOneWidget);
    semantics.dispose();
    await harness.stop(tester);
  });

  testWidgets('waiting is orange, processing purple, available green, '
      'declined and failed red', (tester) async {
    final harness = await _Harness.start(tester, size: const Size(400, 2400));
    await harness.pump(tester);
    final colors = _states(tester, 'Declined');

    expect(
      _colourOf(tester, 'Waiting for approval'),
      colors.needsAttention.container,
    );
    expect(
      _colourOf(tester, 'Approved or processing'),
      colors.downloading.container,
    );
    expect(_colourOf(tester, 'Available'), colors.downloaded.container);
    expect(_colourOf(tester, 'Declined'), colors.missing.container);
    expect(_colourOf(tester, 'Failed'), colors.missing.container);
    await harness.stop(tester);
  });

  testWidgets('a count of nothing is not coloured', (tester) async {
    final harness = await _Harness.start(tester, size: const Size(400, 2400));
    harness.server.answer = _board(
      counts: const RequestCounts(
        pending: 0,
        processing: 0,
        available: 4,
        declined: 0,
        failed: 0,
      ),
    );
    await harness.pump(tester);
    final colors = _states(tester, 'Declined');

    expect(
      _colourOf(tester, 'Waiting for approval'),
      isNot(colors.needsAttention.container),
    );
    expect(_colourOf(tester, 'Declined'), isNot(colors.missing.container));
    expect(_colourOf(tester, 'Failed'), isNot(colors.missing.container));
    expect(_colourOf(tester, 'Available'), colors.downloaded.container);
    await harness.stop(tester);
  });

  testWidgets('a manager is warned that requests wait for approval', (
    tester,
  ) async {
    final harness = await _Harness.start(tester, size: const Size(400, 2400));
    await harness.pump(tester);

    expect(
      find.text('3 requests are waiting for your approval'),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.warning_amber_outlined), findsOneWidget);
    await harness.stop(tester);
  });

  testWidgets('one waiting request is worded in the singular', (tester) async {
    final harness = await _Harness.start(tester, size: const Size(400, 2400));
    harness.server.answer = _board(
      counts: const RequestCounts(
        pending: 1,
        processing: 0,
        available: 0,
        declined: 0,
        failed: 0,
      ),
    );
    await harness.pump(tester);

    expect(find.text('1 request is waiting for your approval'), findsOneWidget);
    await harness.stop(tester);
  });

  testWidgets('a member is not asked to approve and sees their own counts', (
    tester,
  ) async {
    final harness = await _Harness.start(
      tester,
      size: const Size(400, 2400),
      permissions: const {},
    );
    harness.server.answer = _board(scope: RequestScope.own);
    await harness.pump(tester);

    expect(find.textContaining('waiting for your approval'), findsNothing);
    expect(find.text('Counts of your own requests'), findsOneWidget);
    expect(find.text('Counts of every request on this server'), findsNothing);
    expect(find.text('Waiting for approval'), findsOneWidget);
    await harness.stop(tester);
  });

  testWidgets('the page shows the own quota in words', (tester) async {
    final harness = await _Harness.start(tester, size: const Size(400, 2400));
    await harness.pump(tester);

    expect(
      find.text('Movie requests: 2 of 5 used in the last 7 days'),
      findsOneWidget,
    );
    expect(
      find.text('Series requests, counted by season: no limit'),
      findsOneWidget,
    );
    await harness.stop(tester);
  });

  testWidgets('says no quota where the server reports none', (tester) async {
    final harness = await _Harness.start(tester, size: const Size(400, 2400));
    harness.server.answer = _board(quota: null);
    await harness.pump(tester);

    expect(find.textContaining('Movie requests:'), findsNothing);
    expect(find.textContaining('Series requests'), findsNothing);
    await harness.stop(tester);
  });

  testWidgets('an empty Seerr says so and still shows the states', (
    tester,
  ) async {
    final harness = await _Harness.start(tester, size: const Size(400, 2400));
    harness.server.answer = _board(
      counts: const RequestCounts(
        pending: 0,
        processing: 0,
        available: 0,
        declined: 0,
        failed: 0,
      ),
    );
    await harness.pump(tester);

    expect(find.text('Nothing has been requested yet.'), findsOneWidget);
    expect(find.text('Waiting for approval'), findsOneWidget);
    expect(find.textContaining('waiting for your approval'), findsNothing);
    await harness.stop(tester);
  });

  testWidgets('opening the page reads the board once', (tester) async {
    final harness = await _Harness.start(tester, size: const Size(400, 2400));
    await harness.pump(tester);

    expect(harness.server.reads, 1);
    await harness.stop(tester);
  });

  testWidgets('shows no count that could not be read, and offers a retry', (
    tester,
  ) async {
    final harness = await _Harness.start(tester, size: const Size(400, 2400));
    harness.server.failure = const Unreachable();
    await harness.pump(tester);

    expect(find.text('Waiting for approval'), findsNothing);
    expect(find.text('Retry'), findsOneWidget);
    await harness.stop(tester);
  });

  testWidgets('keeps the last counts with their age when a read fails', (
    tester,
  ) async {
    final harness = await _Harness.start(tester, size: const Size(400, 2400));
    await harness.pump(tester);
    harness.server.failure = const Unreachable();
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 400));
    await tester.pumpAndSettle();

    expect(find.text('Waiting for approval'), findsOneWidget);
    expect(find.textContaining('Saved data from'), findsWidgets);
    await harness.stop(tester);
  });

  testWidgets('a server Seerr cannot reach is a warning on the page', (
    tester,
  ) async {
    final harness = await _Harness.start(tester, size: const Size(400, 2400));
    harness.health.issues = const [
      HealthIssue(
        source: 'Seerr',
        level: HealthLevel.warning,
        message: 'Seerr cannot reach Radarr Main',
      ),
    ];
    await harness.pump(tester);

    expect(
      find.textContaining('Seerr cannot reach Radarr Main'),
      findsOneWidget,
    );
    await harness.stop(tester);
  });

  testWidgets('the Requests shortcut opens the request list', (tester) async {
    final harness = await _Harness.start(tester, size: const Size(400, 2400));
    final opened = <String>[];
    await harness.pump(tester, onOpen: opened.add);

    await tester.ensureVisible(find.byKey(const ValueKey('Requests')));
    await tester.tap(find.byKey(const ValueKey('Requests')));
    await tester.pumpAndSettle();

    expect(opened.last, '/instances/i/seerr/requests');
    await harness.stop(tester);
  });

  group('the counts open the list on their state', () {
    Future<List<String>> tap(
      WidgetTester tester,
      _Harness harness,
      String label,
    ) async {
      final opened = <String>[];
      await harness.pump(tester, onOpen: opened.add);
      await tester.ensureVisible(find.text(label).last);
      await tester.tap(find.text(label).last);
      await tester.pumpAndSettle();
      return opened;
    }

    for (final (label, location) in [
      (
        'Waiting for approval',
        '/instances/i/seerr/requests?state=pending&scope=everyone&counted=3',
      ),
      (
        'Approved or processing',
        '/instances/i/seerr/requests?state=processing&scope=everyone&counted=2',
      ),
      (
        'Available',
        '/instances/i/seerr/requests?state=available&scope=everyone&counted=7',
      ),
      (
        'Failed',
        '/instances/i/seerr/requests?state=failed&scope=everyone&counted=2',
      ),
    ]) {
      testWidgets('$label opens that state', (tester) async {
        final harness = await _Harness.start(
          tester,
          size: const Size(400, 2400),
        );

        final opened = await tap(tester, harness, label);

        expect(opened.last, location);
        await harness.stop(tester);
      });
    }

    testWidgets('the line about approval opens the waiting ones', (
      tester,
    ) async {
      final harness = await _Harness.start(tester, size: const Size(400, 2400));

      final opened = await tap(
        tester,
        harness,
        '3 requests are waiting for your approval',
      );

      expect(
        opened.last,
        '/instances/i/seerr/requests?state=pending&scope=everyone&counted=3',
      );
      await harness.stop(tester);
    });

    testWidgets('the open issues line opens the open issues', (tester) async {
      final harness = await _Harness.start(tester, size: const Size(400, 2400));
      harness.server.answer = _board(
        issues: const OpenIssues(open: 4, scope: RequestScope.everyone),
      );

      final opened = await tap(
        tester,
        harness,
        '4 issues are open on this server',
      );

      expect(opened.last, '/instances/i/seerr/issues?state=open');
      await harness.stop(tester);
    });

    testWidgets('an own count opens the list of the own requests', (
      tester,
    ) async {
      final harness = await _Harness.start(
        tester,
        size: const Size(400, 2400),
        permissions: const {},
      );
      harness.server.answer = _board(scope: RequestScope.own);

      final opened = await tap(tester, harness, 'Failed');

      expect(
        opened.last,
        '/instances/i/seerr/requests?state=failed&scope=own&counted=2',
      );
      await harness.stop(tester);
    });

    testWidgets('a count of nothing is not a button', (tester) async {
      final semantics = tester.ensureSemantics();
      final harness = await _Harness.start(tester, size: const Size(400, 2400));
      harness.server.answer = _board(
        counts: const RequestCounts(
          pending: 0,
          processing: 0,
          available: 4,
          declined: 0,
          failed: 0,
        ),
        issues: const OpenIssues(open: 0, scope: RequestScope.everyone),
      );
      final opened = <String>[];
      await harness.pump(tester, onOpen: opened.add);

      for (final label in [
        'Waiting for approval',
        'Approved or processing',
        'Failed',
        'No open issues on this server',
      ]) {
        final node = tester.getSemantics(find.text(label));
        expect(node.getSemanticsData().flagsCollection.isButton, isFalse);
        expect(
          find.ancestor(of: find.text(label), matching: find.byType(InkWell)),
          findsNothing,
          reason: label,
        );
      }
      await tester.tap(find.text('Failed'));
      await tester.pumpAndSettle();
      expect(opened, isEmpty);
      semantics.dispose();
      await harness.stop(tester);
    });

    testWidgets('Declined has no list to open and is not a button', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final harness = await _Harness.start(tester, size: const Size(400, 2400));
      final opened = <String>[];
      await harness.pump(tester, onOpen: opened.add);

      expect(
        tester
            .getSemantics(find.text('Declined'))
            .getSemanticsData()
            .flagsCollection
            .isButton,
        isFalse,
      );
      await tester.tap(find.text('Declined'));
      await tester.pumpAndSettle();

      expect(opened, isEmpty);
      semantics.dispose();
      await harness.stop(tester);
    });

    testWidgets('a count is a button that says it opens the list', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final harness = await _Harness.start(tester, size: const Size(320, 2400));
      await harness.pump(tester);

      final node = tester.getSemantics(find.text('Failed'));
      final data = node.getSemanticsData();

      expect(data.flagsCollection.isButton, isTrue);
      expect(data.label, contains('2'));
      expect(data.label, contains('Failed'));
      expect(node.hintOverrides?.onTapHint, 'Opens the list');
      expect(
        tester
            .getSize(
              find.ancestor(
                of: find.text('Failed'),
                matching: find.byType(InkWell),
              ),
            )
            .height,
        greaterThanOrEqualTo(48),
      );
      expect(find.byIcon(Icons.chevron_right), findsWidgets);
      semantics.dispose();
      await harness.stop(tester);
    });

    testWidgets('coming back reads the counts again', (tester) async {
      final harness = await _Harness.start(tester, size: const Size(400, 2400));
      await harness.pump(tester);
      expect(harness.server.reads, 1);
      harness.server.answer = _board(
        counts: const RequestCounts(
          pending: 3,
          processing: 2,
          available: 7,
          declined: 1,
          failed: 5,
        ),
      );

      await tester.ensureVisible(find.text('Failed').last);
      await tester.tap(find.text('Failed').last);
      await tester.pumpAndSettle();
      expect(harness.server.reads, 1);

      final context = tester.element(find.byType(Scaffold).last);
      GoRouter.of(context).pop();
      await tester.pumpAndSettle();

      expect(harness.server.reads, 2);
      expect(find.text('5'), findsOneWidget);
      await harness.stop(tester);
    });

    for (var step = 0; step <= 8; step++) {
      final scale = 1 + step * 0.25;
      for (final (name, trueBlack) in [
        ('light and dark', false),
        ('light and true black', true),
      ]) {
        testWidgets('are accessible at 320 dp, text x$scale, $name', (
          tester,
        ) async {
          final semantics = tester.ensureSemantics();
          final harness = await _Harness.start(
            tester,
            size: const Size(320, 640),
          );
          await harness.pump(tester, textScale: scale, trueBlack: trueBlack);

          expect(tester.takeException(), isNull);
          await expectAccessibleThroughout(tester, pages: 200);
          semantics.dispose();
          await harness.stop(tester);
        });
      }
    }
  });

  testWidgets('the Issues shortcut opens the issue list', (tester) async {
    final harness = await _Harness.start(tester, size: const Size(400, 2400));
    final opened = <String>[];
    await harness.pump(tester, onOpen: opened.add);

    await tester.ensureVisible(find.byKey(const ValueKey('Issues')));
    await tester.tap(find.byKey(const ValueKey('Issues')));
    await tester.pumpAndSettle();

    expect(opened.last, '/instances/i/seerr/issues');
    await harness.stop(tester);
  });

  testWidgets('an account that may not view issues gets no Issues shortcut', (
    tester,
  ) async {
    final harness = await _Harness.start(
      tester,
      size: const Size(400, 2400),
      permissions: const {},
    );
    await harness.pump(tester);

    expect(find.byKey(const ValueKey('Requests')), findsOneWidget);
    expect(find.byKey(const ValueKey('Issues')), findsNothing);
    await harness.stop(tester);
  });

  testWidgets('the page offers no way to change a request', (tester) async {
    final harness = await _Harness.start(tester, size: const Size(400, 2400));
    await harness.pump(tester);

    expect(find.byType(Switch), findsNothing);
    expect(find.byType(Checkbox), findsNothing);
    expect(find.text('Approve'), findsNothing);
    expect(find.text('Decline'), findsNothing);
    await harness.stop(tester);
  });

  testWidgets('the Home tile shows the counts in words with icons', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final harness = await _Harness.start(
      tester,
      size: const Size(400, 1400),
      tiles: true,
    );
    await harness.pump(tester);

    expect(find.text('3 pending'), findsOneWidget);
    expect(find.text('2 approved or processing'), findsOneWidget);
    expect(find.text('7 available'), findsOneWidget);
    expect(find.text('1 declined'), findsOneWidget);
    expect(find.text('2 failed'), findsOneWidget);
    expect(find.byIcon(Icons.schedule), findsOneWidget);
    expect(find.byIcon(Icons.downloading), findsOneWidget);
    expect(find.byIcon(Icons.check_circle_outline), findsWidgets);
    expect(find.byIcon(Icons.block), findsOneWidget);
    expect(find.byIcon(Icons.error_outline), findsOneWidget);
    expect(
      find.bySemanticsLabel(
        RegExp(
          r'^seerr, Requests, Warning, 3 pending, 2 approved or processing, '
          r'7 available, 1 declined, 2 failed$',
        ),
      ),
      findsOneWidget,
    );
    expect(harness.server.reads, 1);
    semantics.dispose();
    await harness.stop(tester);
  });

  testWidgets('the Home tile counts each state on its own', (tester) async {
    final harness = await _Harness.start(
      tester,
      size: const Size(400, 1400),
      tiles: true,
    );
    harness.server.answer = _board(
      counts: const RequestCounts(
        pending: 9,
        processing: 2,
        available: 0,
        declined: 0,
        failed: 0,
      ),
    );
    await harness.pump(tester);

    expect(find.text('9 pending'), findsOneWidget);
    expect(find.text('2 approved or processing'), findsOneWidget);
    expect(find.text('0 available'), findsOneWidget);
    await harness.stop(tester);
  });

  testWidgets('the Home tile hides orange and red counts of nothing', (
    tester,
  ) async {
    final harness = await _Harness.start(
      tester,
      size: const Size(400, 1400),
      tiles: true,
    );
    harness.server.answer = _board(
      counts: const RequestCounts(
        pending: 0,
        processing: 1,
        available: 4,
        declined: 0,
        failed: 0,
      ),
    );
    await harness.pump(tester);

    expect(find.textContaining('pending'), findsNothing);
    expect(find.textContaining('declined'), findsNothing);
    expect(find.textContaining('failed'), findsNothing);
    expect(find.text('1 approved or processing'), findsOneWidget);
    expect(find.text('4 available'), findsOneWidget);
    expect(find.text('Connected'), findsOneWidget);
    await harness.stop(tester);
  });

  testWidgets('the Home tile turns amber while requests wait for a manager', (
    tester,
  ) async {
    final harness = await _Harness.start(
      tester,
      size: const Size(400, 1400),
      tiles: true,
    );
    await harness.pump(tester);

    expect(find.text('Warning'), findsOneWidget);
    expect(find.text('Connected'), findsNothing);
    await harness.stop(tester);
  });

  testWidgets('the Home tile stays calm for a member with waiting requests', (
    tester,
  ) async {
    final harness = await _Harness.start(
      tester,
      size: const Size(400, 1400),
      tiles: true,
      permissions: const {},
    );
    harness.server.answer = _board(scope: RequestScope.own);
    await harness.pump(tester);

    expect(find.text('3 pending'), findsOneWidget);
    expect(find.text('Connected'), findsOneWidget);
    expect(find.text('Warning'), findsNothing);
    await harness.stop(tester);
  });

  testWidgets('the Home tile turns amber for a server Seerr cannot reach', (
    tester,
  ) async {
    final harness = await _Harness.start(
      tester,
      size: const Size(400, 1400),
      tiles: true,
      permissions: const {},
    );
    harness.server.answer = _board(scope: RequestScope.own);
    harness.health.issues = const [
      HealthIssue(
        source: 'Seerr',
        level: HealthLevel.warning,
        message: 'Seerr cannot reach Radarr Main',
      ),
    ];
    await harness.pump(tester);

    expect(find.text('Warning'), findsOneWidget);
    expect(find.text('1 problem'), findsOneWidget);
    await harness.stop(tester);
  });

  testWidgets('the Home tile shows no count that could not be read', (
    tester,
  ) async {
    final harness = await _Harness.start(
      tester,
      size: const Size(400, 1400),
      tiles: true,
    );
    harness.server.failure = const Unreachable();
    await harness.pump(tester);

    expect(find.textContaining('pending'), findsNothing);
    expect(find.textContaining('available'), findsNothing);
    expect(find.text('Problem'), findsOneWidget);
    await harness.stop(tester);
  });

  testWidgets('wraps long text on a small phone at 300% text', (tester) async {
    final harness = await _Harness.start(tester, size: const Size(320, 2400));
    await harness.pump(tester, textScale: 3);

    expectTextFits(find.text('Approved or processing'));
    expectTextFits(find.text('3 requests are waiting for your approval'));
    expectTextFits(find.text('Movie requests: 2 of 5 used in the last 7 days'));
    expect(tester.takeException(), isNull);
    await harness.stop(tester);
  });

  group('the open issues', () {
    const everyone = OpenIssues(open: 4, scope: RequestScope.everyone);
    const own = OpenIssues(open: 2, scope: RequestScope.own);

    testWidgets('the page counts the server issues in words and orange', (
      tester,
    ) async {
      final harness = await _Harness.start(tester, size: const Size(400, 2400));
      harness.server.answer = _board(issues: everyone);
      await harness.pump(tester);

      expect(find.text('4 issues are open on this server'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('request-open-issues')),
          matching: find.byIcon(Icons.error_outline),
        ),
        findsOneWidget,
      );
      expect(
        _colourOf(tester, '4 issues are open on this server'),
        _states(tester, 'Declined').needsAttention.container,
      );
      await harness.stop(tester);
    });

    testWidgets('a member is told the count is of their own issues', (
      tester,
    ) async {
      final harness = await _Harness.start(
        tester,
        size: const Size(400, 2400),
        permissions: const {ServicePermission.viewIssues},
      );
      harness.server.answer = _board(scope: RequestScope.own, issues: own);
      await harness.pump(tester);

      expect(find.text('2 of your issues are open'), findsOneWidget);
      expect(find.textContaining('on this server'), findsNothing);
      expect(find.textContaining('4'), findsNothing);
      await harness.stop(tester);
    });

    testWidgets('one open issue is worded in the singular', (tester) async {
      final harness = await _Harness.start(tester, size: const Size(400, 2400));
      harness.server.answer = _board(
        issues: const OpenIssues(open: 1, scope: RequestScope.everyone),
      );
      await harness.pump(tester);

      expect(find.text('1 issue is open on this server'), findsOneWidget);
      await harness.stop(tester);
    });

    testWidgets('no open issue is said in words and not coloured', (
      tester,
    ) async {
      final harness = await _Harness.start(tester, size: const Size(400, 2400));
      harness.server.answer = _board(
        issues: const OpenIssues(open: 0, scope: RequestScope.everyone),
      );
      await harness.pump(tester);

      expect(find.text('No open issues on this server'), findsOneWidget);
      expect(
        _colourOf(tester, 'No open issues on this server'),
        isNot(_states(tester, 'Declined').needsAttention.container),
      );
      await harness.stop(tester);
    });

    testWidgets('an account without issue rights is shown no count', (
      tester,
    ) async {
      final harness = await _Harness.start(
        tester,
        size: const Size(400, 2400),
        permissions: const {},
      );
      harness.server.answer = _board(scope: RequestScope.own);
      await harness.pump(tester);

      expect(find.byKey(const ValueKey('request-open-issues')), findsNothing);
      expect(find.textContaining('open'), findsNothing);
      await harness.stop(tester);
    });

    testWidgets('a count that could not be read leaves the rest of the page', (
      tester,
    ) async {
      final harness = await _Harness.start(tester, size: const Size(400, 2400));
      await harness.pump(tester);

      expect(find.byKey(const ValueKey('request-open-issues')), findsNothing);
      expect(find.text('Waiting for approval'), findsOneWidget);
      expect(find.text('Retry'), findsNothing);
      expect(
        find.text('Movie requests: 2 of 5 used in the last 7 days'),
        findsOneWidget,
      );
      await harness.stop(tester);
    });

    testWidgets('the Home tile shows the server count in words and orange', (
      tester,
    ) async {
      final harness = await _Harness.start(
        tester,
        size: const Size(400, 1400),
        tiles: true,
      );
      harness.server.answer = _board(issues: everyone);
      await harness.pump(tester);

      expect(find.text('4 open issues'), findsOneWidget);
      expect(find.byIcon(Icons.error_outline), findsNWidgets(2));
      expect(harness.server.reads, 1);
      await harness.stop(tester);
    });

    testWidgets('the Home tile of a member says the issues are their own', (
      tester,
    ) async {
      final harness = await _Harness.start(
        tester,
        size: const Size(400, 1400),
        tiles: true,
        permissions: const {ServicePermission.viewIssues},
      );
      harness.server.answer = _board(scope: RequestScope.own, issues: own);
      await harness.pump(tester);

      expect(find.text('2 of your issues open'), findsOneWidget);
      expect(find.textContaining('open issues'), findsNothing);
      await harness.stop(tester);
    });

    testWidgets('the Home tile hides a count of nothing and an unread one', (
      tester,
    ) async {
      final harness = await _Harness.start(
        tester,
        size: const Size(400, 1400),
        tiles: true,
      );
      harness.server.answer = _board(
        issues: const OpenIssues(open: 0, scope: RequestScope.everyone),
      );
      await harness.pump(tester);

      expect(find.textContaining('issue'), findsNothing);
      expect(find.text('7 available'), findsOneWidget);
      await harness.stop(tester);
    });

    for (final tiles in [false, true]) {
      for (final (name, trueBlack) in [
        ('light and dark', false),
        ('light and true black', true),
      ]) {
        for (final scale in [1.0, 2.0, 3.0]) {
          testWidgets('is accessible at 320 dp and ${scale * 100}% text, '
              '${tiles ? 'Home tile' : 'service page'}, $name theme', (
            tester,
          ) async {
            final semantics = tester.ensureSemantics();
            final harness = await _Harness.start(
              tester,
              size: const Size(320, 640),
              tiles: tiles,
              permissions: const {ServicePermission.viewIssues},
            );
            harness.server.answer = _board(
              scope: RequestScope.own,
              issues: own,
            );
            await harness.pump(tester, textScale: scale, trueBlack: trueBlack);

            expect(tester.takeException(), isNull);
            if (!tiles) {
              expectTextFits(find.text('2 of your issues are open'));
            }
            await expectAccessibleThroughout(tester, pages: 200);
            semantics.dispose();
            await harness.stop(tester);
          });
        }
      }
    }
  });

  for (final tiles in [false, true]) {
    for (final trueBlack in [false, true]) {
      for (final scale in [2.0, 3.0]) {
        testWidgets('is accessible at 320 dp and ${scale * 100}% text, '
            '${tiles ? 'Home tile' : 'service page'}, '
            '${trueBlack ? 'true black' : 'regular'} themes', (tester) async {
          final semantics = tester.ensureSemantics();
          final harness = await _Harness.start(
            tester,
            size: const Size(320, 640),
            tiles: tiles,
          );
          await harness.pump(tester, textScale: scale, trueBlack: trueBlack);

          expect(tester.takeException(), isNull);
          await expectAccessibleThroughout(tester, pages: 200);
          semantics.dispose();
          await harness.stop(tester);
        });
      }
    }
  }
}
