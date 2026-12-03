/// The subtitles on a detail screen (spec story 10, scenario 3).
library;

import 'dart:async';

import 'package:arr_client/app/providers.dart';
import 'package:arr_client/app/slots/subtitles_slot.dart';
import 'package:arr_client/features/settings/instances/change_instance.dart';
import 'package:arr_client/src/l10n/generated/app_localizations.dart';
import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../../features/activity/queue/support.dart';
import '../support.dart';

const heading = 'Subtitles';
const manage = 'Manage in Bazarr';

/// A subtitle service that answers what the test says. It can only be read.
class FakeSubtitles implements SubtitleProvider {
  /// Set by the module once the instance is known.
  var instanceId = '';

  var missing = const <SubtitleLanguage>[];
  var files = const <SubtitleLanguage>[];
  var missingCount = 0;
  ServiceFailure? failure;
  Error? error;
  Completer<void>? readGate;

  /// What was asked about, in order.
  final reads = <SubtitleMedia>[];

  @override
  ServiceResult<SubtitleTitle> forMedia(SubtitleMedia media) async {
    reads.add(media);
    final answer = _answer(media);
    await readGate?.future;
    if (error case final error?) throw error;
    return answer;
  }

  Result<SubtitleTitle, ServiceFailure> _answer(SubtitleMedia media) {
    if (failure case final failure?) return Err(failure);
    return Ok(
      SubtitleTitle(
        media: media,
        title: 'A title',
        missing: missing,
        missingCount: missingCount,
        files: [
          for (final language in files)
            SubtitleFile(
              mediaType: SubtitleMediaType.movie,
              mediaId: media.radarrId ?? media.episodeId ?? 0,
              path: '/media/file.${language.code}.srt',
              language: language,
            ),
        ],
      ),
    );
  }

  @override
  ModuleRoute detailRoute(SubtitleMedia media) => ModuleRoute(
    instanceId: instanceId,
    path:
        'subs/${media.kind.name}/'
        '${media.radarrId ?? media.seriesId}-${media.episodeId}',
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// A subtitle service for each of its instances.
class SubtitlesModule extends FakeModule {
  SubtitlesModule()
    : super(
        'subs',
        offers: {CapabilityKind.subtitle},
        category: ModuleCategory.subtitles,
      );

  /// By the instance's name.
  final services = <String, FakeSubtitles>{};

  FakeSubtitles of(String name) =>
      services.putIfAbsent(name, FakeSubtitles.new);

  @override
  T? capability<T extends Capability>(InstanceContext context) {
    final Capability? found = switch (T) {
      const (SubtitleProvider) => of(
        context.instance.name,
      )..instanceId = context.instance.id,
      _ => null,
    };
    return found as T?;
  }

  @override
  List<ModuleScreen> routes() => [
    ModuleScreen(
      path: 'subs/:kind/:ids',
      builder: (context, instance, parameters) => Scaffold(
        appBar: AppBar(),
        body: Text(
          '${instance.instance.name}: ${parameters['kind']} '
          '${parameters['ids']}',
        ),
      ),
    ),
  ];
}

/// A movie and series service whose detail screens are nothing but the slot, as
/// a module places it.
class DetailModule extends FakeModule {
  DetailModule() : super('films', offers: {CapabilityKind.library});

  @override
  List<ModuleScreen> routes() => [
    ModuleScreen(
      path: 'films/detail/:kind/:itemId',
      builder: (context, instance, parameters) {
        ItemRef refTo(MediaKind kind, String id) => ItemRef(
          instanceId: instance.instance.id,
          kind: kind,
          remoteId: int.parse(id),
        );
        var id = int.parse(parameters['itemId']!);
        return StatefulBuilder(
          builder: (context, setState) {
            final item = refTo(
              MediaKind.values.byName(parameters['kind']!),
              '$id',
            );
            return Scaffold(
              appBar: AppBar(
                actions: [
                  IconButton(
                    icon: const Icon(Icons.skip_next),
                    tooltip: 'Next',
                    onPressed: () => setState(() => id++),
                  ),
                  Builder(
                    builder: (context) => IconButton(
                      icon: const Icon(Icons.refresh),
                      tooltip: 'Refresh',
                      onPressed: () => DetailSlotScope.refresh(context, item),
                    ),
                  ),
                ],
              ),
              body: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  DetailSlot(
                    DetailSlotName.subtitles,
                    item: item,
                    parent: switch (parameters['kind']) {
                      'episode' => refTo(MediaKind.series, '5'),
                      _ => null,
                    },
                  ),
                  // So that the slot can be scrolled well out of sight.
                  const SizedBox(height: 3000),
                  const Text('The end'),
                ],
              ),
            );
          },
        );
      },
    ),
  ];
}

void main() {
  late DetailModule films;
  late SubtitlesModule subs;
  late TestApp app;
  late FakeSubtitles bazarr;

  /// The app with "Films", "Others" and the subtitle service "Bazarr", linked
  /// to "Films" unless told.
  Future<void> start(
    WidgetTester tester, {
    bool link = true,
    Size size = const Size(400, 800),
  }) async {
    useScreen(tester, size);
    films = DetailModule();
    subs = SubtitlesModule();
    bazarr = subs.of('Bazarr');
    app = await TestApp.start(tester, modules: [films, subs]);
    await app.add(films, 'Films');
    await app.add(films, 'Others');
    await app.add(subs, 'Bazarr');
    await app.pump(tester);
    await go(tester, 'More');
    if (link) await _link(tester, app, 'Bazarr', 'Films');
  }

  Future<void> open(
    WidgetTester tester,
    MediaKind kind,
    int id, {
    String instance = 'Films',
  }) async {
    unawaited(
      app.services.navigator.router!.push<void>(
        '/instances/${_idOf(app, instance)}/films/detail/${kind.name}/$id',
      ),
    );
    await step(tester);
  }

  testWidgets("shows a movie's subtitles and opens the service's screen of "
      'it, reading again on return', (tester) async {
    await start(tester);
    bazarr
      ..missing = const [
        SubtitleLanguage(code: 'fr'),
        SubtitleLanguage(code: 'de', forced: true),
        SubtitleLanguage(code: 'es', forced: true, hi: true),
      ]
      ..files = const [SubtitleLanguage(code: 'en', hi: true)];

    await open(tester, MediaKind.movie, 7);

    expect(find.text(heading), findsOneWidget);
    expect(
      find.text('Missing: fr, de (forced), es (forced, hearing impaired)'),
      findsOneWidget,
    );
    expect(find.text('Subtitle files: en (hearing impaired)'), findsOneWidget);
    expect(bazarr.reads, const [SubtitleMedia.movie(7)]);

    bazarr.missing = const [];
    await tester.tap(find.text(manage));
    await step(tester);
    expect(find.text('Bazarr: movie 7-null'), findsOneWidget);
    expect(bazarr.reads, hasLength(1), reason: 'covered');

    app.services.navigator.router!.pop();
    await step(tester);
    expect(find.text('No subtitles are missing.'), findsOneWidget);
    expect(bazarr.reads, hasLength(2));
    await app.stop(tester);
  });

  testWidgets('shows how many a series lacks, and asks for an episode by its '
      'series', (tester) async {
    await start(tester);
    bazarr.missingCount = 3;

    await open(tester, MediaKind.series, 5);

    expect(find.text('3 subtitles missing'), findsOneWidget);
    expect(find.textContaining('Subtitle files'), findsNothing);
    expect(find.textContaining('No subtitle files'), findsNothing);
    expect(bazarr.reads, const [SubtitleMedia.series(5)]);

    app.services.navigator.router!.pop();
    await step(tester);
    bazarr.reads.clear();
    await open(tester, MediaKind.episode, 12);

    expect(
      find.text('No subtitle files. Tracks inside the video are not listed.'),
      findsOneWidget,
    );
    expect(bazarr.reads, const [
      SubtitleMedia.episode(seriesId: 5, episodeId: 12),
    ]);
    await tester.tap(find.text(manage));
    await step(tester);
    expect(find.text('Bazarr: episode 5-12'), findsOneWidget);
    await app.stop(tester);
  });

  testWidgets('without a link it is empty and reads nothing, and the link '
      'chosen or taken back shows at once', (tester) async {
    await start(tester, link: false);

    await open(tester, MediaKind.movie, 7);

    expect(find.text(heading), findsNothing);
    expect(bazarr.reads, isEmpty);

    await _link(tester, app, 'Bazarr', 'Films');
    expect(find.text(manage), findsOneWidget);
    expect(bazarr.reads, hasLength(1));

    await _link(tester, app, 'Bazarr', null);
    expect(find.text(heading), findsNothing);
    await app.stop(tester);
  });

  testWidgets('shows only what is linked to the instance of the item', (
    tester,
  ) async {
    await start(tester);

    await open(tester, MediaKind.movie, 7, instance: 'Others');

    expect(find.text(heading), findsNothing);
    expect(bazarr.reads, isEmpty);
    await app.stop(tester);
  });

  testWidgets('keeps apart the services linked to one instance', (
    tester,
  ) async {
    await start(tester);
    final second = subs.of('Second')..failure = const Unreachable();
    await app.add(subs, 'Second');
    await _link(tester, app, 'Second', 'Films');

    await open(tester, MediaKind.movie, 7);

    expect(find.text(heading), findsOneWidget);
    expect(find.text(manage), findsOneWidget);
    expect(find.text('Manage in Second'), findsNothing);
    expect(find.widgetWithText(TextButton, 'Retry'), findsOneWidget);

    second.failure = null;
    await tester.tap(find.widgetWithText(TextButton, 'Retry'));
    await step(tester);
    expect(find.text('Manage in Second'), findsOneWidget);
    expect(bazarr.reads, hasLength(1));
    await app.stop(tester);
  });

  testWidgets('shows nothing of a disabled subtitle service, nor of one whose '
      'linked target is disabled', (tester) async {
    await start(tester);
    await open(tester, MediaKind.movie, 7);
    expect(find.text(heading), findsOneWidget);

    await _enable(tester, app, 'Bazarr', false);
    expect(find.text(heading), findsNothing);

    await _enable(tester, app, 'Bazarr', true);
    expect(find.text(heading), findsOneWidget);

    app.services.navigator.router!.pop();
    await step(tester);
    final films = _idOf(app, 'Films');
    await _enable(tester, app, 'Films', false);
    bazarr.reads.clear();
    unawaited(
      app.services.navigator.router!.push<void>(
        '/instances/$films/films/detail/movie/7',
      ),
    );
    await step(tester);
    expect(find.text(heading), findsNothing);
    expect(bazarr.reads, isEmpty);
    expect(tester.takeException(), isNull);
    await app.stop(tester);
  });

  testWidgets('says when the service does not list the title', (tester) async {
    await start(tester);
    bazarr.failure = const NotFound();

    await open(tester, MediaKind.movie, 7);

    expect(find.text('Bazarr does not list this title.'), findsOneWidget);
    expect(find.text(manage), findsNothing);
    await app.stop(tester);
  });

  testWidgets('a read that throws is a failure that can be retried', (
    tester,
  ) async {
    await start(tester);
    bazarr.error = StateError('secret address');

    await open(tester, MediaKind.movie, 7);

    expect(find.widgetWithText(TextButton, 'Retry'), findsOneWidget);
    expect(find.textContaining('secret'), findsNothing);
    expect(
      app.services.log.entries.map((entry) => entry.message),
      allOf(
        contains('Subtitles could not be read (StateError)'),
        everyElement(isNot(contains('secret'))),
      ),
    );
    await app.stop(tester);
  });

  testWidgets('keeps what was read, marked old, when reading again fails', (
    tester,
  ) async {
    await start(tester);
    bazarr.missing = const [SubtitleLanguage(code: 'fr')];
    await open(tester, MediaKind.movie, 7);

    bazarr.failure = const Unreachable();
    await tester.tap(find.text(manage));
    await step(tester);
    app.services.navigator.router!.pop();
    await step(tester);

    expect(find.text('Missing: fr'), findsOneWidget);
    expect(find.widgetWithText(TextButton, 'Retry'), findsOneWidget);

    bazarr.failure = null;
    await tester.tap(find.widgetWithText(TextButton, 'Retry'));
    await step(tester);
    expect(find.widgetWithText(TextButton, 'Retry'), findsNothing);
    await app.stop(tester);
  });

  testWidgets('marks what is shown old while it is read again on return', (
    tester,
  ) async {
    await start(tester);
    bazarr.missing = const [SubtitleLanguage(code: 'fr')];
    await open(tester, MediaKind.movie, 7);
    await tester.tap(find.text(manage));
    await step(tester);

    bazarr.readGate = Completer<void>();
    app.services.navigator.router!.pop();
    await step(tester);

    expect(find.text('Missing: fr'), findsOneWidget);
    expect(find.byType(StaleNotice), findsOneWidget);
    bazarr.readGate!.complete();
    await step(tester);
    expect(find.byType(StaleNotice), findsNothing);
    await app.stop(tester);
  });

  testWidgets('does not read again when only the look of the page changes', (
    tester,
  ) async {
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await start(tester);
    await open(tester, MediaKind.movie, 7);
    Brightness shown() =>
        Theme.of(tester.element(find.text(manage))).brightness;
    expect(shown(), Brightness.light);

    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await step(tester);

    expect(shown(), Brightness.dark);
    expect(bazarr.reads, hasLength(1));
    await app.stop(tester);
  });

  testWidgets('drops an answer that arrives after the page was left', (
    tester,
  ) async {
    await start(tester);
    bazarr.readGate = Completer<void>();
    await open(tester, MediaKind.movie, 7);
    app.services.navigator.router!.pop();
    // The page is gone once its transition is over.
    await step(tester);
    await step(tester);
    expect(find.byType(SubtitlesSlot, skipOffstage: false), findsNothing);

    bazarr.readGate!.complete();
    await step(tester);

    expect(tester.takeException(), isNull);
    await app.stop(tester);
  });

  testWidgets('starts afresh for another item in the same place', (
    tester,
  ) async {
    await start(tester);
    bazarr.missing = const [SubtitleLanguage(code: 'fr')];
    await open(tester, MediaKind.movie, 7);

    bazarr.missing = const [SubtitleLanguage(code: 'de')];
    await tester.tap(find.byTooltip('Next'));
    await step(tester);

    expect(find.text('Missing: de'), findsOneWidget);
    expect(find.text('Missing: fr'), findsNothing);
    expect(bazarr.reads, const [
      SubtitleMedia.movie(7),
      SubtitleMedia.movie(8),
    ]);
    await app.stop(tester);
  });

  testWidgets('does not read again for being scrolled away and back', (
    tester,
  ) async {
    await start(tester);
    await open(tester, MediaKind.movie, 7);
    final list = find.byType(Scrollable).last;

    await tester.scrollUntilVisible(
      find.text('The end'),
      500,
      scrollable: list,
    );
    await step(tester);
    expect(find.text(manage), findsNothing);
    await tester.scrollUntilVisible(find.text(manage), -500, scrollable: list);
    await step(tester);

    expect(bazarr.reads, hasLength(1));
    await app.stop(tester);
  });

  testWidgets('a refresh of the page reads again, marking what is shown '
      'old meanwhile, also when scrolled away', (tester) async {
    await start(tester);
    bazarr.missing = const [SubtitleLanguage(code: 'fr')];
    bazarr.readGate = Completer<void>();
    await open(tester, MediaKind.movie, 7);
    expect(
      tester
          .widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator))
          .semanticsLabel,
      'Reading subtitles from Bazarr',
    );
    expect(find.text(manage), findsNothing);
    bazarr.readGate!.complete();
    await step(tester);
    expect(find.text('Missing: fr'), findsOneWidget);

    bazarr.missing = const [];
    bazarr.readGate = Completer<void>();
    await tester.tap(find.byTooltip('Refresh'));
    await step(tester);
    expect(find.text('Missing: fr'), findsOneWidget);
    expect(find.byType(StaleNotice), findsOneWidget);
    bazarr.readGate!.complete();
    await step(tester);
    expect(find.text('No subtitles are missing.'), findsOneWidget);
    expect(find.byType(StaleNotice), findsNothing);
    expect(bazarr.reads, hasLength(2));

    bazarr.readGate = null;
    await tester.scrollUntilVisible(
      find.text('The end'),
      500,
      scrollable: find.byType(Scrollable).last,
    );
    await step(tester);
    await tester.tap(find.byTooltip('Refresh'));
    await step(tester);
    expect(bazarr.reads, hasLength(3));
    await app.stop(tester);
  });

  testWidgets('believes only the newest read', (tester) async {
    await start(tester);
    bazarr.missing = const [SubtitleLanguage(code: 'fr')];
    final first = bazarr.readGate = Completer<void>();
    await open(tester, MediaKind.movie, 7);

    bazarr
      ..readGate = null
      ..missing = const [SubtitleLanguage(code: 'de')];
    await tester.tap(find.byTooltip('Refresh'));
    await step(tester);
    expect(find.text('Missing: de'), findsOneWidget);

    first.complete();
    await step(tester);
    expect(find.text('Missing: de'), findsOneWidget);
    expect(find.text('Missing: fr'), findsNothing);
    await app.stop(tester);
  });

  testWidgets('drops what was shown when the title is no longer listed', (
    tester,
  ) async {
    await start(tester);
    bazarr.missing = const [SubtitleLanguage(code: 'fr')];
    await open(tester, MediaKind.movie, 7);

    bazarr.failure = const NotFound();
    await tester.tap(find.byTooltip('Refresh'));
    await step(tester);

    expect(find.text('Bazarr does not list this title.'), findsOneWidget);
    expect(find.text('Missing: fr'), findsNothing);
    expect(find.text(manage), findsNothing);
    await app.stop(tester);
  });

  testWidgets('reads an edited subtitle service anew', (tester) async {
    await start(tester);
    bazarr.missing = const [SubtitleLanguage(code: 'fr')];
    await open(tester, MediaKind.movie, 7);

    // The module gives the edited instance another provider.
    final renamed = subs.of('Renamed')
      ..missing = const [SubtitleLanguage(code: 'de')];
    await _change(tester, app, _idOf(app, 'Bazarr'), name: 'Renamed');

    expect(find.text('Missing: de'), findsOneWidget);
    expect(find.text('Missing: fr'), findsNothing);
    expect(renamed.reads, hasLength(1));
    await app.stop(tester);
  });

  // The app's routes do not show the screen of a disabled instance, and take a
  // replaced instance's slot down with the next frame: these two are of the
  // slot alone.

  testWidgets('is empty for an item of a disabled instance, which a link '
      'outlives', (tester) async {
    await start(tester);
    final films = _idOf(app, 'Films');
    await _enable(tester, app, 'Films', false);
    expect(
      app.services.registry.scope!.instances
          .firstWhere((active) => active.instance.name == 'Bazarr')
          .instance
          .links
          .single
          .instanceId,
      films,
    );

    await _pumpSlot(tester, app, films);

    expect(find.text(heading), findsNothing);
    expect(bazarr.reads, isEmpty);
    await app.stop(tester);
  });

  testWidgets('shows nothing of an answer from an instance no longer current', (
    tester,
  ) async {
    await start(tester);
    var current = true;
    final real = app.services.registry.scope!;
    final scope = ProfileScope(
      profileId: real.profileId,
      instances: [
        for (final active in real.instances)
          ActiveInstance(
            module: active.module,
            context: active.context,
            isCurrent: () => current,
          ),
      ],
      isCurrent: () => true,
      log: app.services.log,
    );
    bazarr.readGate = Completer<void>();
    await _pumpSlot(tester, app, _idOf(app, 'Films'), scope: scope);
    expect(bazarr.reads, hasLength(1));

    current = false;
    bazarr.readGate!.complete();
    await step(tester);

    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    expect(find.text(manage), findsNothing);
    await app.stop(tester);
  });

  testWidgets('fits large text', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final semantics = tester.ensureSemantics();
    await start(tester, size: const Size(320, 640));
    bazarr
      ..missing = const [
        SubtitleLanguage(code: 'pt-BR', forced: true, hi: true),
      ]
      ..files = const [SubtitleLanguage(code: 'en')];

    await open(tester, MediaKind.movie, 7);

    expect(find.text(heading), findsOneWidget);
    await expectAccessibleThroughout(tester);
    semantics.dispose();
    await app.stop(tester);
  });
}

/// The slot of a movie of the instance [instanceId] by itself, over the app's
/// scope unless given another.
Future<void> _pumpSlot(
  WidgetTester tester,
  TestApp app,
  String instanceId, {
  ProfileScope? scope,
}) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appServicesProvider.overrideWithValue(app.services),
        if (scope != null) scopeProvider.overrideWith(() => _Scope(scope)),
      ],
      child: MaterialApp(
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...uiLocalizationsDelegates,
        ],
        home: Scaffold(
          body: SubtitlesSlot(
            item: ItemRef(
              instanceId: instanceId,
              kind: MediaKind.movie,
              remoteId: 7,
            ),
          ),
        ),
      ),
    ),
  );
  await step(tester);
}

class _Scope extends ScopeNotifier {
  _Scope(this.scope);

  final ProfileScope scope;

  @override
  ProfileScope? build() => scope;
}

String _idOf(TestApp app, String name) => app.services.registry.scope!.instances
    .firstWhere((active) => active.instance.name == name)
    .instance
    .id;

/// Links the subtitle service [name] to the instance [target], or to nothing.
Future<void> _link(
  WidgetTester tester,
  TestApp app,
  String name,
  String? target,
) => _change(
  tester,
  app,
  _idOf(app, name),
  links: [
    if (target != null)
      InstanceLink(
        type: InstanceLinkType.subtitlesFor,
        instanceId: _idOf(app, target),
      ),
  ],
);

final _disabled = <String, String>{};

Future<void> _enable(
  WidgetTester tester,
  TestApp app,
  String name,
  bool enabled,
) {
  // A disabled instance is not in the scope, where its id is looked up.
  final id = enabled ? _disabled[name]! : (_disabled[name] = _idOf(app, name));
  return _change(tester, app, id, enabled: enabled);
}

Future<void> _change(
  WidgetTester tester,
  TestApp app,
  String id, {
  String? name,
  bool? enabled,
  List<InstanceLink>? links,
}) async {
  var done = false;
  unawaited(
    changeInstance(
      app.services.profiles,
      id,
      name: name,
      enabled: enabled,
      links: links,
    ).then((refused) async {
      expect(refused, isNull);
      await app.services.registry.refresh();
      done = true;
    }),
  );
  await settle(tester, until: () => done);
  expect(done, isTrue);
  await step(tester);
}
