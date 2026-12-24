library;

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';

import '../../app/navigation_test.dart' show open, usePhone;
import '../../app/support.dart';
import '../activity/queue/support.dart' show ControlledQueue, entry;

class _Spec {
  var issues = <HealthIssue>[];
  final queue = ControlledQueue();
}

class _Health implements HealthProvider {
  _Health(this.spec);

  final _Spec spec;

  @override
  bool get providesDiskSpace => true;

  @override
  ServiceResult<List<HealthIssue>> health() async => Ok(spec.issues);

  @override
  ServiceResult<List<DiskSpace>> diskSpace() async => const Ok([]);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Films extends FakeModule {
  _Films(super.id)
    : super(offers: const {CapabilityKind.health, CapabilityKind.queue});

  final specs = <String, _Spec>{};

  _Spec spec(String name) => specs.putIfAbsent(name, _Spec.new);

  @override
  T? capability<T extends Capability>(InstanceContext context) {
    final server = spec(context.instance.name);
    final Capability? found = switch (T) {
      const (HealthProvider) => _Health(server),
      const (QueueProvider) => server.queue,
      _ => null,
    };
    return found as T?;
  }
}

String _location(WidgetTester tester) {
  final router =
      tester.widget<MaterialApp>(find.byType(MaterialApp)).routerConfig!
          as GoRouter;
  return router.routerDelegate.currentConfiguration.last.matchedLocation;
}

const _certificate = CertificateInfo(sha256: 'ab:cd');

void main() {
  late _Films films;
  late FakeModule attic;
  late FakeModule loft;
  late FakeModule cellar;
  late FakeModule vault;
  late FakeModule lock;

  setUp(() {
    films = _Films('films');
    attic = FakeModule('attic', offers: {CapabilityKind.health})
      ..failure = const Unreachable();
    loft = FakeModule('loft', offers: {CapabilityKind.health})
      ..failure = const DnsFailure();
    cellar = FakeModule('cellar', offers: {CapabilityKind.health})
      ..failure = const AuthFailed();
    vault = FakeModule('vault', offers: {CapabilityKind.health})
      ..failure = const CertificateUntrusted(_certificate);
    lock = FakeModule('lock', offers: {CapabilityKind.health})
      ..failure = const CertificateChanged(_certificate);
  });

  Future<TestApp> start(
    WidgetTester tester, {
    Size size = const Size(400, 2400),
    bool overview = false,
    List<FakeModule> extra = const [],
  }) async {
    usePhone(tester, size);
    final app = await TestApp.start(
      tester,
      modules: [films, attic, loft, cellar, vault, lock, ...extra],
    );
    await app.add(films, 'Films');
    films.spec('Films').queue.items = [
      entry(
        1,
        'Stuck one',
        severity: QueueSeverity.warning,
        trackedState: TrackedState.importBlocked,
      ),
      entry(
        2,
        'Stuck two',
        status: QueueStatus.failed,
        trackedState: TrackedState.failed,
        severity: QueueSeverity.error,
      ),
    ];
    films.spec('Films').issues = const [
      HealthIssue(
        source: 'Indexers',
        level: HealthLevel.error,
        message: 'Indexers are down',
      ),
    ];
    if (overview) {
      final profile = await app.activeProfile;
      await app.services.preferences.saveHomeView(profile, HomeView.overview);
    }
    return app;
  }

  Future<void> show(TestApp app, WidgetTester tester) async {
    await app.pump(tester);
    await settle(tester);
    await tester.pumpAndSettle();
  }

  Finder badge() => find.descendant(
    of: find.byType(NavigationBar),
    matching: find.byType(Badge),
  );

  void expectQuiet() {
    expect(find.text('Needs attention'), findsNothing);
    expect(find.textContaining('Everything is working'), findsNothing);
    expect(find.text('Checking your services'), findsNothing);
    expect(find.textContaining('need attention'), findsNothing);
    expect(find.textContaining('needs attention'), findsNothing);
    expect(find.textContaining('health error'), findsNothing);
    expect(find.textContaining('problems'), findsNothing);
    expect(find.text('Connected'), findsNothing);
    expect(find.text('Warning'), findsNothing);
    expect(find.text('Problem'), findsNothing);
    expect(find.byType(MaterialBanner), findsNothing);
    expect(find.text('Active downloads'), findsNothing);
    expect(find.text('Health'), findsNothing);
    expect(find.text('Disk space'), findsNothing);
    expect(find.text('Indexers are down'), findsNothing);
    expect(find.text('Stuck one'), findsNothing);
    expect(find.text('Stuck two'), findsNothing);
    expect(badge(), findsNothing);
  }

  group('Home, with services in trouble', () {
    testWidgets('has no band, banner, badge, trouble counter or health '
        'section on the tiles', (tester) async {
      final app = await start(tester);
      await app.add(attic, 'Attic');
      await show(app, tester);

      expect(find.text('Films'), findsWidgets);
      expectQuiet();
      await app.stop(tester);
    });

    testWidgets('has none of them on the Overview either', (tester) async {
      final app = await start(tester, overview: true);
      await app.add(attic, 'Attic');
      await show(app, tester);

      expect(find.text('Services'), findsWidgets);
      expectQuiet();
      await app.stop(tester);
    });

    testWidgets('keeps the trouble one tap away, in Activity and in Service '
        'health', (tester) async {
      final app = await start(tester);
      await app.add(attic, 'Attic');
      await show(app, tester);

      await open(tester, 'Activity');
      expect(
        find.widgetWithText(FilterChip, 'Needs a look: 2'),
        findsOneWidget,
      );
      await tester.tap(find.widgetWithText(FilterChip, 'Needs a look: 2'));
      await tester.pumpAndSettle();
      expect(find.text('Stuck one'), findsOneWidget);
      expect(find.text('Stuck two'), findsOneWidget);

      await open(tester, 'More');
      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();
      final health = find.text('Service health');
      await tester.scrollUntilVisible(
        health,
        100,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.ensureVisible(health);
      await tester.pumpAndSettle();
      await tester.tap(health);
      await tester.pumpAndSettle();

      expect(find.text('Indexers are down'), findsOneWidget);
      expect(find.text('Not reachable'), findsOneWidget);
      expect(find.text('2 downloads need attention'), findsOneWidget);
      await app.stop(tester);
    });
  });

  group('a service that is not reachable', () {
    testWidgets('has one quiet line with its reason, and says so on its '
        'tile', (tester) async {
      final app = await start(tester);
      final id = await app.add(attic, 'Attic');
      await show(app, tester);

      expect(find.text('Attic is not reachable'), findsOneWidget);
      expect(find.text('No answer'), findsOneWidget);
      expect(find.text('Not reachable'), findsOneWidget);
      expect(find.byIcon(Icons.cloud_off_outlined), findsNWidgets(2));
      expect(find.text('Review certificate'), findsNothing);

      await tester.tap(find.text('Attic is not reachable'));
      await tester.pumpAndSettle();
      expect(_location(tester), '/service/$id');
      await app.stop(tester);
    });

    testWidgets('gives the reason of each failure', (tester) async {
      final app = await start(tester);
      await app.add(attic, 'Attic');
      await app.add(loft, 'Loft');
      await show(app, tester);

      expect(find.text('No answer'), findsOneWidget);
      expect(find.text('Server name not found'), findsOneWidget);
      await app.stop(tester);
    });

    testWidgets('keeps two services of one kind apart', (tester) async {
      final app = await start(tester);
      final first = await app.add(attic, 'Attic');
      final second = await app.add(attic, 'Garret');
      await app.add(films, 'Shows');
      await show(app, tester);

      expect(find.text('Attic is not reachable'), findsOneWidget);
      expect(find.text('Garret is not reachable'), findsOneWidget);
      expect(find.text('Shows is not reachable'), findsNothing);
      expect(find.text('Films is not reachable'), findsNothing);

      await tester.tap(find.text('Garret is not reachable'));
      await tester.pumpAndSettle();
      expect(_location(tester), '/service/$second');
      expect(first, isNot(second));
      await app.stop(tester);
    });

    testWidgets('shows no line while every service answers', (tester) async {
      final app = await start(tester);
      await app.add(films, 'Shows');
      await show(app, tester);

      expect(find.textContaining('is not reachable'), findsNothing);
      expect(find.text('Not reachable'), findsNothing);
      expect(find.byIcon(Icons.cloud_off_outlined), findsNothing);
      await app.stop(tester);
    });

    testWidgets('is also said by the Overview, in the list of services', (
      tester,
    ) async {
      final app = await start(tester, overview: true);
      await app.add(attic, 'Attic');
      await show(app, tester);

      expect(find.text('Attic is not reachable'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Not reachable'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Not reachable'), findsOneWidget);
      await app.stop(tester);
    });

    testWidgets('offers another profile, only while a service cannot be '
        'reached', (tester) async {
      final app = await start(tester);
      await app.addProfile('Away');
      await show(app, tester);
      expect(find.text('Switch to Away'), findsNothing);

      await app.add(attic, 'Attic');
      await tester.pumpAndSettle();

      expect(find.text('Switch to Away'), findsOneWidget);
      final home = await app.activeProfile;
      await tester.tap(find.text('Switch to Away'));
      await tester.pumpAndSettle();
      expect(await app.activeProfile, isNot(home));
      await app.stop(tester);
    });
  });

  group('a service whose certificate is not accepted', () {
    testWidgets('says so with the way to review it', (tester) async {
      final app = await start(tester);
      final id = await app.add(vault, 'Vault');
      await show(app, tester);

      expect(find.text('Vault is not reachable'), findsOneWidget);
      expect(find.text('Certificate not trusted'), findsOneWidget);
      await tester.tap(find.text('Review certificate'));
      await tester.pumpAndSettle();
      expect(_location(tester), '/services/$id/edit');
      await app.stop(tester);
    });

    testWidgets('says a certificate changed, for the right service', (
      tester,
    ) async {
      final app = await start(tester);
      await app.add(vault, 'Vault');
      final id = await app.add(lock, 'Lock');
      await show(app, tester);

      expect(find.text('Certificate changed'), findsOneWidget);
      expect(find.text('Review certificate'), findsNWidgets(2));
      await tester.tap(
        find.bySemanticsLabel(RegExp('Review certificate, Lock')),
      );
      await tester.pumpAndSettle();
      expect(_location(tester), '/services/$id/edit');
      await app.stop(tester);
    });
  });

  group('a service that is signed out', () {
    testWidgets('keeps its row, and says so on its tile', (tester) async {
      final app = await start(tester);
      final id = await app.add(cellar, 'Cellar');
      await show(app, tester);

      expect(find.text('Sign in again to Cellar'), findsOneWidget);
      expect(find.text('Sign in again'), findsOneWidget);
      expect(find.text('Cellar is not reachable'), findsNothing);
      expect(find.text('Fix sign-in'), findsNothing);

      await tester.tap(find.text('Sign in again to Cellar'));
      await tester.pumpAndSettle();
      expect(_location(tester), '/services/$id/edit');
      await app.stop(tester);
    });
  });

  group('with third-party artwork off', () {
    testWidgets('shows the same lines and tiles', (tester) async {
      final app = await start(tester);
      await app.add(attic, 'Attic');
      await app.add(cellar, 'Cellar');
      await app.services.preferences.setLoadThirdPartyArtwork(false);
      await show(app, tester);

      expect(find.text('Attic is not reachable'), findsOneWidget);
      expect(find.text('Sign in again to Cellar'), findsOneWidget);
      expectQuiet();
      await app.stop(tester);
    });
  });

  group('reading it aloud', () {
    testWidgets('names the service, the reason and what a tap does', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final app = await start(tester);
      await app.add(attic, 'Attic');
      await app.add(cellar, 'Cellar');
      await show(app, tester);

      expect(
        find.bySemanticsLabel('Attic is not reachable. No answer'),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel('Sign in again to Cellar'), findsOneWidget);
      expect(
        find.bySemanticsLabel(RegExp('^attic, Attic, Not reachable')),
        findsOneWidget,
      );
      expect(
        tester
            .getSemantics(
              find.bySemanticsLabel('Attic is not reachable. No answer'),
            )
            .hint,
        'Opens the service',
      );
      semantics.dispose();
      await app.stop(tester);
    });

    testWidgets('does not announce itself as a live region', (tester) async {
      final semantics = tester.ensureSemantics();
      final app = await start(tester);
      await app.add(attic, 'Attic');
      await app.add(cellar, 'Cellar');
      await show(app, tester);

      for (final text in [
        'Attic is not reachable',
        'Sign in again to Cellar',
      ]) {
        final live = find.ancestor(
          of: find.text(text),
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is Semantics && widget.properties.liveRegion == true,
          ),
        );
        expect(live, findsNothing);
      }
      semantics.dispose();
      await app.stop(tester);
    });
  });

  group('at 320 dp', () {
    for (final overview in [false, true]) {
      for (final scale in [for (var step = 4; step <= 12; step++) step / 4]) {
        testWidgets(
          '${overview ? 'the Overview' : 'the tiles'} fit and read at '
          '${scale * 100}% text',
          (tester) async {
            useTextScale(tester, scale);
            final app = await start(
              tester,
              size: const Size(narrowWidth, 640),
              overview: overview,
            );
            await app.add(attic, 'Attic');
            await app.add(cellar, 'Cellar');
            await app.add(vault, 'Vault');
            await app.addProfile('Away');
            await show(app, tester);

            expect(tester.takeException(), isNull);
            await expectAccessibleThroughout(tester, pages: 150);
            await app.stop(tester);
          },
        );
      }
    }
  });
}
