library;

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:arr_client/app/app.dart';
import 'package:arr_client/app/composition.dart';
import 'package:arr_client/app/modules.dart';
import 'package:arr_client/features/home/service_tiles.dart';
import 'package:arr_client/features/search/search_notifier.dart';
import 'package:core/core.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'app/fake_library.dart';
import 'app/navigation_test.dart' show bar, open, tabs, usePhone;
import 'app/support.dart';

const _id = 'sample-service';
const _unwell = 'The sample service is unwell.';

class _SampleHealth implements HealthProvider {
  @override
  bool get providesDiskSpace => false;

  @override
  ServiceResult<List<HealthIssue>> health() async => const Ok([
    HealthIssue(source: 'Sample', level: HealthLevel.warning, message: _unwell),
  ]);

  @override
  ServiceResult<List<DiskSpace>> diskSpace() async => const Ok([]);
}

class _SampleHistory implements HistoryProvider {
  _SampleHistory(this.instanceId, this.events);

  final String instanceId;
  final List<HistoryEvent> events;

  @override
  ServiceResult<ResultPage<HistoryEvent>> history({
    MediaTarget? target,
    int page = 1,
    bool withEpisodes = false,
  }) async =>
      Ok(ResultPage(items: events.reversed.toList(), page: 1, hasMore: false));

  @override
  ServiceResult<List<HistoryEvent>> eventsSince(DateTime since) async => Ok([
    for (final event in events)
      if (event.date.isAfter(since)) event,
  ]);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _SampleLookup implements LookupProvider {
  @override
  Set<MediaKind> get itemKinds => {MediaKind.movie};

  @override
  ServiceResult<List<AddCandidate>> lookup(String term) async => Ok([
    AddCandidate(
      kind: MediaKind.movie,
      title: 'Sample $term',
      externalIds: const ExternalIds(tmdbId: 1),
    ),
  ]);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class SampleModule implements ServiceModule {
  final events = <HistoryEvent>[];

  var probeThrows = false;

  var capabilityThrows = false;

  @override
  String get id => _id;

  @override
  SessionHandler? get sessionHandler => null;

  @override
  ModuleDescriptor get descriptor => ModuleDescriptor(
    displayName: 'Sample',
    icon: Icons.science,
    category: ModuleCategory.movies,
    authKinds: const [AuthKind.apiKey],
    apiKeyHeader: const ApiKeyHeader('X-Api-Key'),
    defaultPort: 1234,
    minimumVersion: '1',
    testedVersion: '1',
  );

  static const offers = {
    CapabilityKind.library,
    CapabilityKind.lookup,
    CapabilityKind.history,
    CapabilityKind.health,
  };

  static const snapshot = ProbeSnapshot(
    product: 'Sample',
    version: '1',
    capabilities: offers,
  );

  @override
  ServiceResult<ProbeResult> probe(InstanceContext context) async {
    if (probeThrows) throw StateError('the sample probe is broken');
    return const Ok(ProbeResult(product: 'Sample', version: '1'));
  }

  @override
  Set<CapabilityKind> capabilitiesFor(
    ProbeResult probe,
    SessionInfo? session,
  ) => offers;

  @override
  T? capability<T extends Capability>(InstanceContext context) {
    if (capabilityThrows) throw StateError('the sample is broken');
    final Capability? found = switch (T) {
      const (LibraryProvider) => FakeLibrary(),
      const (LookupProvider) => _SampleLookup(),
      const (HistoryProvider) => _SampleHistory(context.instance.id, events),
      const (HealthProvider) => _SampleHealth(),
      _ => null,
    };
    return found as T?;
  }

  @override
  List<ModuleScreen> routes() => [
    ModuleScreen(
      path: '$_id/items/:itemId',
      builder: (context, instance, parameters) =>
          const Scaffold(body: Text('A sample item')),
    ),
  ];
}

Future<AppServices> _start(
  Directory directory,
  MemorySecrets secrets,
  Iterable<ServiceModule> modules,
) => AppServices.start(
  database: NativeDatabase(File('${directory.path}/db.sqlite')),
  secrets: secrets,
  connectivity: FakeConnectivity(),
  localNetwork: FakePermission(),
  cacheDirectory: () async => Directory('build/test-cache'),
  modules: modules,
);

Future<String> _add(
  AppServices services,
  ServiceModule module,
  ProbeSnapshot snapshot,
  String name, {
  String? profileId,
}) async {
  final added = await services.profiles.addInstance(
    profileId ?? (await services.preferences.read()).activeProfileId!,
    InstanceDraft(
      name: name,
      serviceType: module.id,
      url: Uri.parse('http://server.invalid/$name'),
      authKind: AuthKind.apiKey,
      probe: snapshot,
    ),
    credential: const Credential(apiKey: 'zq-key-0123456789'),
  );
  await services.registry.refresh();
  return (added as Ok<Instance, RuleViolation>).value.id;
}

Future<void> _pump(WidgetTester tester, AppServices services) async {
  await tester.pumpWidget(ArrClientApp(services: services));
  await tester.pumpAndSettle();
}

Future<void> _down(WidgetTester tester, AppServices services) async {
  await tester.pumpWidget(const SizedBox.shrink());
  var closed = false;
  unawaited(services.close().then((_) => closed = true));
  await settle(tester, until: () => closed);
  expect(closed, isTrue, reason: 'the services did not close');
}

Future<void> _until(bool Function() done) async {
  for (var i = 0; i < 1000 && !done(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 2));
  }
  expect(done(), isTrue);
}

HistoryEvent _imported(String instanceId, String title) => HistoryEvent(
  id: 1,
  eventType: HistoryEventType.imported,
  date: DateTime.now().toUtc().add(const Duration(hours: 1)),
  sourceTitle: title,
  itemRef: ItemRef(instanceId: instanceId, kind: MediaKind.movie, remoteId: 7),
);

String _code(String source) => source
    .replaceAll(RegExp(r'/\*[\s\S]*?\*/'), '')
    .replaceAll(RegExp(r'//.*'), '');

Map<String, String> _sources(String path, bool Function(String) keep) => {
  for (final entity in Directory(path).listSync(recursive: true))
    if (entity is File && entity.path.endsWith('.dart') && keep(entity.path))
      entity.path: entity.readAsStringSync(),
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late Directory directory;
  late MemorySecrets secrets;
  late SampleModule sample;
  final open_ = <AppServices>[];

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('arr_modularity');
    addTearDown(() => directory.delete(recursive: true));
    secrets = MemorySecrets();
    sample = SampleModule();
  });

  Future<void> closeAll() async {
    for (final services in [...open_]) {
      open_.remove(services);
      await services.close().timeout(const Duration(seconds: 15));
    }
  }

  tearDown(closeAll);

  void widgetTest(
    String description,
    Future<void> Function(WidgetTester tester) body,
  ) => testWidgets(description, (tester) async {
    try {
      await body(tester);
    } finally {
      await tester.runAsync(closeAll);
    }
  }, timeout: const Timeout(Duration(seconds: 60)));

  Future<AppServices> start(Iterable<ServiceModule> modules) async {
    final services = await _start(directory, secrets, modules);
    open_.add(services);
    return services;
  }

  Future<void> stop(AppServices services) async {
    open_.remove(services);
    await services.close();
  }

  group('registering', () {
    test('is done in modules.dart and nowhere else', () {
      final ids = {for (final module in serviceModules()) module.id};
      final packages = {
        for (final entity in Directory('../../packages/modules').listSync())
          if (entity is Directory)
            entity.uri.pathSegments.reversed.skip(1).first,
      };
      expect(ids, packages);

      final names = {
        ...packages,
        ...ids,
        for (final module in serviceModules()) module.descriptor.displayName,
      }.map((name) => RegExp.escape(name.toLowerCase()));
      final named = RegExp('\\b(${names.join('|')})', caseSensitive: false);
      const allowed = {
        '../../packages/core/lib/src/models/subtitle_media.dart',
      };
      final others = {
        ..._sources(
          'lib',
          (path) =>
              !path.endsWith('app/modules.dart') && !path.contains('generated'),
        ),
        ..._sources('../../packages/core/lib', (_) => true),
        ..._sources('../../packages/ui/lib', (_) => true),
      };
      expect([
        for (final MapEntry(:key, :value) in others.entries)
          if (!allowed.contains(key) && named.hasMatch(_code(value))) key,
      ], isEmpty);
    });

    test('a module id is registered once', () {
      expect(
        () => ModuleRegistry([SampleModule(), SampleModule()]),
        throwsArgumentError,
      );
    });

    test('the app starts with the real modules and the sample alike', () async {
      final real = await start(serviceModules());
      expect(
        real.modules.modules.map((module) => module.id),
        isNot(contains(_id)),
      );
      await stop(real);

      final withSample = await start([...serviceModules(), sample]);
      expect(withSample.modules[_id], same(sample));
      expect(withSample.modules.modules.length, serviceModules().length + 1);
    });
  });

  group('a module added', () {
    widgetTest('appears in navigation, search and Home, then goes', (
      tester,
    ) async {
      usePhone(tester);
      final app = await start([movies, sample]);
      await _pump(tester, app);
      expect(bar(tester), ['Home', 'More']);
      expect(find.byTooltip('Search'), findsNothing);

      final id = await _add(app, sample, SampleModule.snapshot, 'Samples');
      await tester.pumpAndSettle();

      expect(bar(tester), ['Home', 'Library', 'More']);
      await open(tester, 'Library');
      expect(tabs(tester), ['Movies']);
      await open(tester, 'Home');
      Finder inTile(String text) => find.descendant(
        of: find.byType(ServiceTile),
        matching: find.text(text),
      );
      expect(inTile('Samples'), findsOneWidget);
      expect(inTile('Warning'), findsOneWidget);
      await tester.tap(find.text('Overview'));
      await tester.pumpAndSettle();
      expect(find.text(_unwell), findsOneWidget);

      await tester.tap(find.byTooltip('Search'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'alien');
      await tester.pump(searchDebounce);
      await tester.pumpAndSettle();
      expect(find.text('Sample alien'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();

      await app.profiles.deleteInstance(id);
      await app.registry.refresh();
      await tester.pumpAndSettle();

      expect(bar(tester), ['Home', 'More']);
      expect(find.text(_unwell), findsNothing);
      open_.remove(app);
      await _down(tester, app);
    });

    test('is read for notifications, and only while it is added', () async {
      final services = await start([sample]);
      final id = await _add(services, sample, SampleModule.snapshot, 'Samples');
      await _until(
        () =>
            services.registry.scope?.instance(id)?.connection
                is ConnectionOnline,
      );
      await services.notifications.engine.subscribe(
        services.registry.scope!.instance(id)!,
        NotificationEventType.imported,
      );
      sample.events.add(_imported(id, 'A.Sample'));

      final notices = await services.notifications.engine.check(
        services.registry.scope!,
      );

      expect(notices.map((notice) => notice.instanceId), [id]);
      expect(notices.single, isA<ImportedNotice>());

      await services.profiles.deleteInstance(id);
      await services.registry.refresh();
      expect(
        await services.notifications.engine.check(services.registry.scope!),
        isEmpty,
      );
    });

    test('is exported, imported and copied with its instances', () async {
      final services = await start([movies, sample]);
      final profile = (await services.preferences.read()).activeProfileId!;
      final id = await _add(services, sample, SampleModule.snapshot, 'Samples');

      final copied = await services.profiles.copyProfile(profile, name: 'Copy');
      final copy = (copied as Ok<Profile, RuleViolation>).value;
      final copies = await services.profiles.instances(copy.id);
      expect(copies.map((copy) => (copy.serviceType, copy.name)), [
        (_id, 'Samples'),
      ]);
      expect(copies.single.id, isNot(id));

      final bytes = switch (await services.backup.export()) {
        Ok(:final value) => value,
        Err(:final error) => fail('the export failed: $error'),
      };
      await stop(services);

      final other = await Directory.systemTemp.createTemp('arr_modularity');
      addTearDown(() => other.delete(recursive: true));
      final target = await _start(other, MemorySecrets(), [sample]);
      open_.add(target);
      final file = switch (await target.backup.read(bytes)) {
        Ok(:final value) => value,
        Err(:final error) => fail('the read failed: $error'),
      };
      final preview = switch (await target.backup.preview(file)) {
        Ok(:final value) => value,
        Err(:final error) => fail('the preview failed: $error'),
      };
      expect(
        await target.backup.apply(preview),
        isA<Ok<void, BackupProblem>>(),
      );
      final names = [
        for (final profile in await target.profiles.profiles())
          for (final instance in await target.profiles.instances(profile.id))
            instance.name,
      ];
      expect(names, ['Samples', 'Samples']);
    });
  });

  group('a module absent', () {
    test('leaves its instances saved, unused and removable', () async {
      var services = await start([movies, sample]);
      final profile = (await services.preferences.read()).activeProfileId!;
      final kept = await _add(services, movies, movies.snapshot, 'Films');
      final lost = await _add(
        services,
        sample,
        SampleModule.snapshot,
        'Samples',
      );
      await stop(services);

      services = await start([movies]);

      final scope = services.registry.scope!;
      expect(scope.instance(lost), isNull);
      expect(scope.instance(kept), isNotNull);
      expect(
        (await services.profiles.instances(profile)).map((i) => i.serviceType),
        containsAll(['movies', _id]),
      );

      final copied = await services.profiles.copyProfile(profile, name: 'Copy');
      final copy = (copied as Ok<Profile, RuleViolation>).value;
      final lostCopy = (await services.profiles.instances(copy.id))
          .singleWhere((instance) => instance.serviceType == _id);

      expect(switch (await services.backup.export()) {
        Err(:final error) => error,
        Ok() => null,
      }, BackupProblem.unsupportedService);
      expect(
        (await services.backup.unsupportedInstances()).map((i) => i.name),
        ['Samples', 'Samples'],
      );

      await services.profiles.deleteInstance(lost);
      await services.profiles.deleteInstance(lostCopy.id);
      expect(
        await services.backup.export(),
        isA<Ok<Uint8List, BackupProblem>>(),
      );
      expect((await services.profiles.instances(profile)).map((i) => i.id), [
        kept,
      ]);
    });

    test('returns with its instances when it is registered again', () async {
      var services = await start([movies, sample]);
      final lost = await _add(
        services,
        sample,
        SampleModule.snapshot,
        'Samples',
      );
      await stop(services);
      services = await start([movies]);
      expect(services.registry.scope!.instance(lost), isNull);
      await stop(services);

      services = await start([movies, sample]);

      expect(services.registry.scope!.instance(lost), isNotNull);
    });

    test('is refused cleanly in an imported file', () async {
      final source = await start([sample]);
      await _add(source, sample, SampleModule.snapshot, 'Samples');
      final bytes = switch (await source.backup.export()) {
        Ok(:final value) => value,
        Err(:final error) => fail('the export failed: $error'),
      };
      await stop(source);

      final target = await start([movies]);
      final before = await target.profiles.profiles();
      final read = await target.backup.read(bytes);
      final refused = switch (read) {
        Err() => true,
        Ok(:final value) => await target.backup.preview(value) is Err,
      };

      expect(refused, isTrue);
      expect(
        (await target.profiles.profiles()).map((profile) => profile.id),
        before.map((profile) => profile.id),
      );
    });

    widgetTest('leaves the app and its other modules working', (tester) async {
      usePhone(tester);
      final first = await start([movies, sample]);
      await _add(first, movies, movies.snapshot, 'Films');
      await _add(first, sample, SampleModule.snapshot, 'Samples');
      open_.remove(first);
      await _down(tester, first);
      final services = await start([movies]);
      await _pump(tester, services);

      expect(bar(tester), ['Home', 'Library', 'Activity', 'More']);
      expect(find.text(_unwell), findsNothing);
      open_.remove(services);
      await _down(tester, services);
    });
  });

  group('a module failing', () {
    widgetTest('does not take the app or the other modules down', (
      tester,
    ) async {
      usePhone(tester);
      sample
        ..probeThrows = true
        ..capabilityThrows = true;
      final app = await start([movies, sample]);
      await _add(app, movies, movies.snapshot, 'Films');
      await _add(app, sample, SampleModule.snapshot, 'Samples');

      await _pump(tester, app);

      expect(tester.takeException(), isNull);
      expect(bar(tester), contains('Library'));
      await open(tester, 'Library');
      expect(tabs(tester), ['Movies']);
      await open(tester, 'Home');
      expect(find.text(_unwell), findsNothing);
      expect(find.byTooltip('Search'), findsOneWidget);
      open_.remove(app);
      await _down(tester, app);
    });

    test('is skipped by notifications, and the other still reports', () async {
      final services = await start([movies, sample]);
      final films = await _add(services, movies, movies.snapshot, 'Films');
      final samples = await _add(
        services,
        sample,
        SampleModule.snapshot,
        'Samples',
      );
      expect(films, isNot(samples));
      sample.capabilityThrows = true;

      final notices = await services.notifications.engine.check(
        services.registry.scope!,
      );

      expect(notices, isEmpty);
    });
  });
}
