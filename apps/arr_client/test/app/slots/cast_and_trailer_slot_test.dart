library;

import 'dart:async';

import 'package:arr_client/app/localization.dart';
import 'package:arr_client/app/navigation/router.dart';
import 'package:arr_client/app/providers.dart';
import 'package:arr_client/app/slots/cast_and_trailer_slot.dart';
import 'package:arr_client/app/slots/detail_refresh.dart';
import 'package:arr_client/app/slots/detail_slots.dart';
import 'package:arr_client/features/calendar/today.dart';
import 'package:arr_client/src/l10n/generated/app_localizations.dart';
import 'package:core/core.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/testing/text_fits.dart';
import 'package:ui/ui.dart';
import 'package:url_launcher_platform_interface/link.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

import '../../features/discover/support.dart';
import '../../features/home/support.dart' show ArtworkSpy;
import '../fake_library.dart';
import '../support.dart';

const _heading = 'Cast';
const _showName = 'Breaking Bad';
final _trailer = Uri.parse('https://www.youtube.com/watch?v=zyxWVU-987');

class _Browser extends UrlLauncherPlatform with MockPlatformInterfaceMixin {
  final opened = <(String, PreferredLaunchMode)>[];
  var works = true;

  @override
  LinkDelegate? get linkDelegate => null;

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    opened.add((url, options.mode));
    return works;
  }
}

class _CastSeerr extends FakeSeerr implements TitleCast {
  final answers = <int, Result<TitleCastAndTrailer, ServiceFailure>>{};
  final reads = <DiscoveryRef>[];
  Completer<void>? castGate;
  Error? castThrows;

  @override
  ServiceResult<TitleCastAndTrailer> castAndTrailer(DiscoveryRef ref) async {
    reads.add(ref);
    final answer = answers[ref.tmdbId] ?? const Ok(TitleCastAndTrailer());
    await castGate?.future;
    if (castThrows case final error?) throw error;
    return switch (answer) {
      Err() => answer,
      Ok(:final value) => Ok(
        TitleCastAndTrailer(
          cast: [
            for (final credit in value.cast)
              CastCredit(
                name: credit.name,
                character: credit.character,
                photo: credit.photo,
                route: ModuleRoute(
                  instanceId: instanceId,
                  path: credit.route.path,
                ),
              ),
          ],
          trailer: value.trailer,
          watch: value.watch,
        ),
      ),
    };
  }
}

class _Films extends FakeModule {
  _Films(FakeLibrary library)
    : super('films', offers: {CapabilityKind.library}, library: (_) => library);

  @override
  List<ModuleScreen> routes() => [
    ModuleScreen(
      path: 'films/detail/:kind/:itemId',
      builder: (context, instance, parameters) {
        final item = ItemRef(
          instanceId: instance.instance.id,
          kind: MediaKind.values.byName(parameters['kind']!),
          remoteId: int.parse(parameters['itemId']!),
        );
        return Scaffold(
          appBar: AppBar(
            actions: [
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
            key: const Key('page'),
            children: [
              for (final name
                  in (parameters['slots'] ?? 'castAndTrailer').split(','))
                DetailSlot(
                  DetailSlotName.values.byName(name),
                  item: item,
                  tmdbId: int.tryParse(parameters['tmdb'] ?? ''),
                  title: parameters['title'],
                ),
              const SizedBox(key: Key('end'), height: 48),
            ],
          ),
        );
      },
    ),
  ];
}

class _SeerrModule extends FakeModule {
  _SeerrModule(this.seerr)
    : super(
        'seerr',
        offers: {CapabilityKind.discovery},
        category: ModuleCategory.requests,
      );

  final FakeSeerr seerr;

  @override
  T? capability<T extends Capability>(InstanceContext context) {
    final Capability? found = switch (T) {
      const (DiscoveryProvider) => seerr..instanceId = context.instance.id,
      _ => null,
    };
    return found as T?;
  }

  @override
  List<ModuleScreen> routes() => [
    ModuleScreen(
      path: 'seerr/items/:itemId',
      builder: (context, instance, parameters) =>
          Scaffold(body: Text('Seerr ${parameters['itemId']}')),
    ),
  ];
}

MediaImage _face(int id) => MediaImage(
  type: MediaImageType.headshot,
  remoteUrl: Uri.parse('https://image.tmdb.org/t/p/w185/$id.jpg'),
);

CastCredit _credit(int number, {bool photo = true, String? name}) => CastCredit(
  name: name ?? 'Actor $number',
  character: 'Role $number',
  photo: photo ? _face(number) : null,
  route: ModuleRoute(instanceId: 'seerr', path: 'seerr/items/person-$number'),
);

Result<TitleCastAndTrailer, ServiceFailure> _read(
  int cast, {
  Uri? trailer,
  bool photos = true,
}) => Ok(
  TitleCastAndTrailer(
    cast: [for (var i = 1; i <= cast; i++) _credit(i, photo: photos)],
    trailer: trailer,
  ),
);

bool _fetchesFromNetwork(Image image) {
  var provider = image.image;
  while (provider is ResizeImage) {
    provider = provider.imageProvider;
  }
  return provider is! AssetImage && provider is! MemoryImage;
}

final _networkImages = find.byWidgetPredicate(
  (widget) => widget is Image && _fetchesFromNetwork(widget),
  skipOffstage: false,
);

class _Run {
  _Run(
    this.app,
    this.seerr,
    this.router,
    this.spy,
    this.filmsId,
    this.module,
    this.seerrId,
  );

  final String seerrId;

  final FakeModule module;
  final TestApp app;
  final FakeSeerr seerr;
  _CastSeerr get cast => seerr as _CastSeerr;
  final GoRouter router;
  final ArtworkSpy spy;
  final String filmsId;
}

Future<_Run> _start(
  WidgetTester tester, {
  bool withSeerr = true,
  bool artwork = false,
  double scale = 1,
  Size size = const Size(400, 800),
  ThemeMode mode = ThemeMode.light,
  bool trueBlack = false,
  DateTime Function()? clock,
  FakeSeerr? seerr,
  void Function(_CastSeerr seerr)? setUp,
}) async {
  useScreenSize(tester, size.width, size.height);
  useTextScale(tester, scale);
  final library = FakeLibrary();
  final fake = seerr ?? _CastSeerr();
  final films = _Films(library);
  final seerrModule = _SeerrModule(fake);
  final app = await TestApp.start(tester, modules: [films, seerrModule]);
  final filmsId = await app.add(films, 'Films');
  final seerrId = withSeerr ? await app.add(seerrModule, 'Seerr') : '';
  if (!artwork) {
    await app.services.preferences.setLoadThirdPartyArtwork(false);
  }
  if (fake is _CastSeerr) setUp?.call(fake);
  final spy = ArtworkSpy();
  final router = createRouter(app.services.modules);
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appServicesProvider.overrideWithValue(app.services),
        spy.override,
        if (clock != null) clockProvider.overrideWithValue(clock),
      ],
      retry: (_, _) => null,
      child: Consumer(
        builder: (context, ref, _) => MaterialApp.router(
          theme: ArrTheme.light(),
          darkTheme: ArrTheme.dark(trueBlack: trueBlack),
          themeMode: mode,
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          routerConfig: router,
          builder: (context, child) => DetailSlotScope(
            builder: buildDetailSlot,
            onRefresh: (item) =>
                ref.read(detailRefreshProvider(item).notifier).ask(),
            child: child!,
          ),
        ),
      ),
    ),
  );
  await settle(tester);
  await _step(tester);
  return _Run(app, fake, router, spy, filmsId, seerrModule, seerrId);
}

Future<void> _stop(WidgetTester tester, _Run run) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 300)),
  );
  await tester.pump(const Duration(seconds: 11));
  await run.app.stop(tester);
}

Future<void> _step(WidgetTester tester) async {
  await tester.pump();
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 60));
  }
}

Future<void> _open(
  WidgetTester tester,
  _Run run,
  MediaKind kind,
  int id, {
  int? tmdb,
  String? title = _showName,
  String? slots,
}) async {
  final query = [
    if (slots != null) 'slots=$slots',
    if (tmdb != null) 'tmdb=$tmdb',
    if (title != null) 'title=${Uri.encodeQueryComponent(title)}',
  ].join('&');
  unawaited(
    run.router.push<void>(
      '/instances/${run.filmsId}/films/detail/${kind.name}/$id'
      '${query.isEmpty ? '' : '?$query'}',
    ),
  );
  await _step(tester);
}

Finder get _scroller => find
    .descendant(
      of: find.byKey(const Key('page')),
      matching: find.byType(Scrollable),
    )
    .first;

void _expectNothingDrawn(WidgetTester tester) {
  final slot = find.byType(CastAndTrailerSlot, skipOffstage: false);
  expect(slot, findsOneWidget);
  expect(tester.getSize(slot).height, 0);
}

Finder get _trailerButton => find.widgetWithText(OutlinedButton, 'Trailer');

void main() {
  late _Browser browser;
  late UrlLauncherPlatform before;

  setUp(() {
    before = UrlLauncherPlatform.instance;
    browser = _Browser();
    UrlLauncherPlatform.instance = browser;
  });

  tearDown(() => UrlLauncherPlatform.instance = before);

  testWidgets('shows the cast of a series and asks for it as a series', (
    tester,
  ) async {
    final run = await _start(
      tester,
      setUp: (seerr) => seerr.answers[1399] = _read(3),
    );

    await _open(tester, run, MediaKind.series, 5, tmdb: 1399);

    expect(run.cast.reads, [
      const DiscoveryRef(mediaType: DiscoveryMediaType.series, tmdbId: 1399),
    ]);
    expect(find.text(_heading), findsOneWidget);
    expect(find.text('Actor 1'), findsOneWidget);
    expect(find.text('as Role 1'), findsOneWidget);
    expect(
      find.text(
        'Cast as Seerr lists it, from TMDB. Only this title\'s TMDB id is '
        'sent, and only to your own Seerr.',
      ),
      findsOneWidget,
    );
    await _stop(tester, run);
  });

  testWidgets('asks for a movie as a movie', (tester) async {
    final run = await _start(
      tester,
      setUp: (seerr) => seerr.answers[603] = _read(2),
    );

    await _open(tester, run, MediaKind.movie, 5, tmdb: 603);

    expect(run.cast.reads, [
      const DiscoveryRef(mediaType: DiscoveryMediaType.movie, tmdbId: 603),
    ]);
    await _stop(tester, run);
  });

  testWidgets('keeps the first twelve of a longer cast, in order', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final run = await _start(
      tester,
      setUp: (seerr) => seerr.answers[1399] = _read(20),
    );

    await _open(tester, run, MediaKind.series, 5, tmdb: 1399);

    expect(tester.widget<PosterRail>(find.byType(PosterRail)).itemCount, 12);
    expect(
      find.bySemanticsLabel(RegExp('^Actor 1, as Role 1, 1 of 12')),
      findsOneWidget,
    );
    final rail = find.descendant(
      of: find.byType(PosterRail),
      matching: find.byType(Scrollable),
    );
    await tester.drag(rail.first, const Offset(-20000, 0));
    await _step(tester);
    expect(
      find.bySemanticsLabel(RegExp('^Actor 12, as Role 12, 12 of 12')),
      findsOneWidget,
    );
    expect(find.textContaining('Actor 13'), findsNothing);
    semantics.dispose();
    await _stop(tester, run);
  });

  testWidgets('a cast shorter than twelve shows all of it', (tester) async {
    final run = await _start(
      tester,
      setUp: (seerr) => seerr.answers[1399] = _read(5),
    );

    await _open(tester, run, MediaKind.series, 5, tmdb: 1399);

    expect(tester.widget<PosterRail>(find.byType(PosterRail)).itemCount, 5);
    await _stop(tester, run);
  });

  testWidgets('shows nothing and asks nothing without Seerr', (tester) async {
    final run = await _start(
      tester,
      withSeerr: false,
      setUp: (seerr) => seerr.answers[1399] = _read(3, trailer: _trailer),
    );

    await _open(tester, run, MediaKind.series, 5, tmdb: 1399);

    expect(find.text(_heading), findsNothing);
    expect(_trailerButton, findsNothing);
    expect(find.byType(PosterRail), findsNothing);
    expect(find.byKey(const Key('end')), findsOneWidget);
    _expectNothingDrawn(tester);
    expect(run.cast.reads, isEmpty);
    await _stop(tester, run);
  });

  testWidgets('asks nothing for a series without a TMDB id', (tester) async {
    final run = await _start(
      tester,
      setUp: (seerr) => seerr.answers[1399] = _read(3, trailer: _trailer),
    );

    await _open(tester, run, MediaKind.series, 5);

    expect(find.text(_heading), findsNothing);
    expect(_trailerButton, findsNothing);
    _expectNothingDrawn(tester);
    expect(run.cast.reads, isEmpty);
    await _stop(tester, run);
  });

  testWidgets('asks nothing for a TMDB id that is not positive', (
    tester,
  ) async {
    final run = await _start(tester);

    await _open(tester, run, MediaKind.series, 5, tmdb: 0);

    expect(run.cast.reads, isEmpty);
    expect(find.text(_heading), findsNothing);
    _expectNothingDrawn(tester);
    await _stop(tester, run);
  });

  testWidgets('a discovery source that offers no cast draws nothing', (
    tester,
  ) async {
    final run = await _start(tester, seerr: FakeSeerr());

    await _open(tester, run, MediaKind.series, 5, tmdb: 1399);

    expect(find.text(_heading), findsNothing);
    expect(find.byType(PosterRail), findsNothing);
    _expectNothingDrawn(tester);
    expect(run.seerr.asked.where((ask) => ask != 'trending'), isEmpty);
    expect(find.byKey(const Key('end')), findsOneWidget);
    await _stop(tester, run);
  });

  testWidgets('a failed read draws nothing at all, not a message', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final run = await _start(
      tester,
      setUp: (seerr) =>
          seerr.answers[1399] = const Err(ServerError(statusCode: 500)),
    );

    await _open(tester, run, MediaKind.series, 5, tmdb: 1399);

    expect(run.cast.reads, hasLength(1));
    expect(find.text(_heading), findsNothing);
    expect(_trailerButton, findsNothing);
    expect(find.text('Try again'), findsNothing);
    expect(find.textContaining('Read at'), findsNothing);
    expect(find.byType(PosterRail), findsNothing);
    expect(find.byKey(const Key('end')), findsOneWidget);
    _expectNothingDrawn(tester);
    semantics.dispose();
    await _stop(tester, run);
  });

  testWidgets('a read that throws is a failed read, not a crash', (
    tester,
  ) async {
    final run = await _start(
      tester,
      setUp: (seerr) {
        seerr.castThrows = ArgumentError('broken');
        seerr.answers[1399] = _read(3);
      },
    );

    await _open(tester, run, MediaKind.series, 5, tmdb: 1399);

    expect(tester.takeException(), isNull);
    expect(find.text(_heading), findsNothing);
    _expectNothingDrawn(tester);
    await _stop(tester, run);
  });

  testWidgets('while reading nothing is drawn, then the rail appears', (
    tester,
  ) async {
    final gate = Completer<void>();
    final run = await _start(
      tester,
      setUp: (seerr) {
        seerr.castGate = gate;
        seerr.answers[1399] = _read(3, trailer: _trailer);
      },
    );

    await _open(tester, run, MediaKind.series, 5, tmdb: 1399);

    expect(find.text(_heading), findsNothing);
    expect(_trailerButton, findsNothing);
    _expectNothingDrawn(tester);

    gate.complete();
    await _step(tester);

    expect(find.text(_heading), findsOneWidget);
    expect(_trailerButton, findsOneWidget);
    await _stop(tester, run);
  });

  testWidgets('no cast and no trailer draws no heading and no invitation', (
    tester,
  ) async {
    final run = await _start(
      tester,
      setUp: (seerr) => seerr.answers[1399] = const Ok(TitleCastAndTrailer()),
    );

    await _open(tester, run, MediaKind.series, 5, tmdb: 1399);

    expect(run.cast.reads, hasLength(1));
    expect(find.text(_heading), findsNothing);
    expect(_trailerButton, findsNothing);
    expect(find.byType(PosterRail), findsNothing);
    expect(find.byType(Text), findsNothing);
    _expectNothingDrawn(tester);
    await _stop(tester, run);
  });

  testWidgets('a trailer without cast shows the button and no Cast heading', (
    tester,
  ) async {
    final run = await _start(
      tester,
      setUp: (seerr) => seerr.answers[1399] = _read(0, trailer: _trailer),
    );

    await _open(tester, run, MediaKind.series, 5, tmdb: 1399);

    expect(_trailerButton, findsOneWidget);
    expect(find.text(_heading), findsNothing);
    expect(find.byType(PosterRail), findsNothing);
    await _stop(tester, run);
  });

  testWidgets('a cast without a trailer shows no Trailer button', (
    tester,
  ) async {
    final run = await _start(
      tester,
      setUp: (seerr) => seerr.answers[1399] = _read(3),
    );

    await _open(tester, run, MediaKind.series, 5, tmdb: 1399);

    expect(find.text(_heading), findsOneWidget);
    expect(_trailerButton, findsNothing);
    expect(find.byIcon(Icons.play_circle_outline), findsNothing);
    await _stop(tester, run);
  });

  testWidgets('the trailer opens outside the app at once, without asking', (
    tester,
  ) async {
    final run = await _start(
      tester,
      setUp: (seerr) => seerr.answers[1399] = _read(3, trailer: _trailer),
    );
    await _open(tester, run, MediaKind.series, 5, tmdb: 1399);

    await tester.tap(_trailerButton);
    await _step(tester);

    expect(browser.opened, [
      (
        'https://www.youtube.com/watch?v=zyxWVU-987',
        PreferredLaunchMode.externalApplication,
      ),
    ]);
    expect(find.byType(Dialog), findsNothing);
    expect(find.byType(AlertDialog), findsNothing);
    await _stop(tester, run);
  });

  testWidgets('a trailer that cannot be opened says so quietly', (
    tester,
  ) async {
    browser.works = false;
    final run = await _start(
      tester,
      setUp: (seerr) => seerr.answers[1399] = _read(3, trailer: _trailer),
    );
    await _open(tester, run, MediaKind.series, 5, tmdb: 1399);

    await tester.tap(_trailerButton);
    await _step(tester);

    expect(browser.opened, hasLength(1));
    expect(
      find.text(
        'The trailer could not be opened: '
        'https://www.youtube.com/watch?v=zyxWVU-987',
      ),
      findsOneWidget,
    );
    await _stop(tester, run);
  });

  for (final address in [
    'http://www.youtube.com/watch?v=zyxWVU-987',
    'javascript:alert(1)',
    'intent://scan/#Intent;scheme=zxing;end',
    'file:///etc/passwd',
    'https://evil.example/watch?v=zyxWVU-987',
    'https://www.youtube.com.evil.example/watch?v=zyxWVU-987',
    'https://user@www.youtube.com/watch?v=zyxWVU-987',
    'https://www.youtube.com:8443/watch?v=zyxWVU-987',
    'https://www.youtube.com/redirect?v=zyxWVU-987',
    'https://www.youtube.com/watch?v=zyxWVU-987&redirect=evil',
    'https://www.youtube.com/watch?v=a%2Fb',
    'https://www.youtube.com/watch',
    'https://www.youtube.com/watch?v=abc',
  ]) {
    testWidgets('no button and nothing opened for the address $address', (
      tester,
    ) async {
      final run = await _start(
        tester,
        setUp: (seerr) =>
            seerr.answers[1399] = _read(2, trailer: Uri.parse(address)),
      );
      await _open(tester, run, MediaKind.series, 5, tmdb: 1399);

      expect(_trailerButton, findsNothing);
      expect(find.text(_heading), findsOneWidget);
      expect(browser.opened, isEmpty);
      await _stop(tester, run);
    });
  }

  for (final address in [
    'https://youtube.com.evil.com/watch?v=abcdef',
    'https://youtube.com/watch?v=abcdef',
    'https://m.youtube.com/watch?v=abcdef',
    'https://notyoutube.com/watch?v=abcdef',
    'https://wwwyoutube.com/watch?v=abcdef',
    'https://xwww.youtube.com/watch?v=abcdef',
    'https://www.youtube.com.evil.com/watch?v=abcdef',
    'https://www.youtube.com/watch/x?v=abcdef',
    'https://www.youtube.com/watchfoo?v=abcdef',
    'https://www.youtube.com/watch/?v=abcdef',
    'https://www.youtube.com/Watch?v=abcdef',
    'https://www.youtube.com/?v=abcdef',
    'https://www.youtube.com/watch?v=abcde',
    'https://www.youtube.com/watch?v=abcdefghijklmnopqrstu',
    'https://www.youtube.com/watch?v=abcdef%0A',
    'https://www.youtube.com/watch?v=!abcdef',
    'https://www.youtube.com/watch?v=abcdef!',
    'https://www.youtube.com/watch?v=abc%20def',
    'https://www.youtube.com/watch?v=abcdef&v=ghijkl',
    'https://www.youtube.com/watch?v=abcdef&',
    'https://www.youtube.com/watch?v=abcdef&x=1',
    'https://www.youtube.com/watch?x=1&v=abcdef',
    'https://www.youtube.com/watch?V=abcdef',
    'https://www.youtube.com/watch?v=',
    'https://www.youtube.com/watch?',
    'https://www.youtube.com/watch?v=abcdef#frag',
    'https://www.youtube.com/watch?v=abcdef#',
    'https://www.youtube.com:80/watch?v=abcdef',
    'https://u:p@www.youtube.com/watch?v=abcdef',
    'http://www.youtube.com/watch?v=abcdef',
    'HTTP://WWW.YOUTUBE.COM/watch?v=abcdef',
    '//www.youtube.com/watch?v=abcdef',
    '/watch?v=abcdef',
  ]) {
    test('safeTrailer rejects $address', () {
      expect(safeTrailer(Uri.parse(address)), isNull);
    });
  }

  for (final (address, kept) in [
    (
      'https://www.youtube.com/watch?v=abcdef',
      'https://www.youtube.com/watch?v=abcdef',
    ),
    (
      'https://www.youtube.com/watch?v=abcdefghijklmnopqrst',
      'https://www.youtube.com/watch?v=abcdefghijklmnopqrst',
    ),
    (
      'https://www.youtube.com/watch?v=a-_Z09',
      'https://www.youtube.com/watch?v=a-_Z09',
    ),
    (
      'HTTPS://WWW.YOUTUBE.COM/watch?v=abcdef',
      'https://www.youtube.com/watch?v=abcdef',
    ),
    (
      'https://www.%79outube.com/watch?v=abcdef',
      'https://www.youtube.com/watch?v=abcdef',
    ),
    (
      'https://www.youtube%2ecom/watch?v=abcdef',
      'https://www.youtube.com/watch?v=abcdef',
    ),
    (
      'https://www.youtube.com/%77atch?v=abcdef',
      'https://www.youtube.com/watch?v=abcdef',
    ),
    (
      'https://www.youtube.com:443/watch?v=abcdef',
      'https://www.youtube.com/watch?v=abcdef',
    ),
  ]) {
    test('safeTrailer keeps $address', () {
      expect('${safeTrailer(Uri.parse(address))}', kept);
    });
  }

  test('safeTrailer keeps only a plain YouTube watch address', () {
    expect(safeTrailer(_trailer), _trailer);
    expect(safeTrailer(null), isNull);
    expect(
      safeTrailer(Uri.parse('http://www.youtube.com/watch?v=zyxWVU-987')),
      isNull,
    );
  });

  testWidgets('the Trailer button names the title and opens outside the '
      'app, for a screen reader', (tester) async {
    final semantics = tester.ensureSemantics();
    final run = await _start(
      tester,
      setUp: (seerr) => seerr.answers[1399] = _read(0, trailer: _trailer),
    );
    await _open(tester, run, MediaKind.series, 5, tmdb: 1399);

    expect(find.bySemanticsLabel('Trailer: $_showName'), findsOneWidget);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Trailer: $_showName')),
      isSemantics(
        label: 'Trailer: $_showName',
        isButton: true,
        hasTapAction: true,
      ),
    );
    semantics.dispose();
    await _stop(tester, run);
  });

  testWidgets('without a title the Trailer button is still named', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final run = await _start(
      tester,
      setUp: (seerr) => seerr.answers[1399] = _read(0, trailer: _trailer),
    );
    await _open(tester, run, MediaKind.series, 5, tmdb: 1399, title: null);

    expect(find.bySemanticsLabel('Trailer'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('Trailer: ')), findsNothing);
    semantics.dispose();
    await _stop(tester, run);
  });

  testWidgets('the Trailer button and every cast card are at least 48 dp', (
    tester,
  ) async {
    final run = await _start(
      tester,
      setUp: (seerr) => seerr.answers[1399] = _read(4, trailer: _trailer),
    );
    await _open(tester, run, MediaKind.series, 5, tmdb: 1399);

    final button = tester.getSize(_trailerButton);
    expect(button.height, greaterThanOrEqualTo(48));
    expect(button.width, greaterThanOrEqualTo(48));
    final cards = find.descendant(
      of: find.byType(PosterRail),
      matching: find.byType(InkWell),
    );
    expect(cards, findsNWidgets(4));
    for (final card in cards.evaluate()) {
      final size = card.size!;
      expect(size.height, greaterThanOrEqualTo(48));
      expect(size.width, greaterThanOrEqualTo(48));
    }
    await _stop(tester, run);
  });

  testWidgets('a cast card with only a name is still at least 48 dp', (
    tester,
  ) async {
    final run = await _start(
      tester,
      setUp: (seerr) => seerr.answers[1399] = Ok(
        TitleCastAndTrailer(
          cast: [
            CastCredit(
              name: 'Al',
              route: ModuleRoute(instanceId: 's', path: 'seerr/items/p-1'),
            ),
          ],
        ),
      ),
    );
    await _open(tester, run, MediaKind.series, 5, tmdb: 1399);

    final card = find.descendant(
      of: find.byType(PosterRail),
      matching: find.byType(InkWell),
    );
    expect(card, findsOneWidget);
    expect(tester.getSize(card).height, greaterThanOrEqualTo(48));
    expect(tester.getSize(card).width, greaterThanOrEqualTo(48));
    await _stop(tester, run);
  });

  testWidgets('each cast member is one stop with name, role and place', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final run = await _start(
      tester,
      setUp: (seerr) => seerr.answers[1399] = _read(2),
    );
    await _open(tester, run, MediaKind.series, 5, tmdb: 1399);

    expect(find.bySemanticsLabel('Actor 1, as Role 1, 1 of 2'), findsOneWidget);
    expect(find.bySemanticsLabel('Actor 2, as Role 2, 2 of 2'), findsOneWidget);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Actor 1, as Role 1, 1 of 2')),
      isSemantics(
        label: 'Actor 1, as Role 1, 1 of 2',
        isButton: true,
        hasTapAction: true,
      ),
    );
    semantics.dispose();
    await _stop(tester, run);
  });

  testWidgets('a member without a character is named alone', (tester) async {
    final semantics = tester.ensureSemantics();
    final run = await _start(
      tester,
      setUp: (seerr) => seerr.answers[1399] = Ok(
        TitleCastAndTrailer(
          cast: [
            CastCredit(
              name: 'Solo',
              route: ModuleRoute(instanceId: 's', path: 'seerr/items/p-1'),
            ),
          ],
        ),
      ),
    );
    await _open(tester, run, MediaKind.series, 5, tmdb: 1399);

    expect(find.bySemanticsLabel('Solo, 1 of 1'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) => widget is Text && (widget.data ?? '').startsWith('as '),
      ),
      findsNothing,
    );
    semantics.dispose();
    await _stop(tester, run);
  });

  testWidgets('a member without a photo shows initials', (tester) async {
    final run = await _start(
      tester,
      setUp: (seerr) => seerr.answers[1399] = _read(2, photos: false),
    );
    await _open(tester, run, MediaKind.series, 5, tmdb: 1399);

    expect(find.text('A1'), findsOneWidget);
    expect(find.text('A2'), findsOneWidget);
    await _stop(tester, run);
  });

  testWidgets('the photos are drawn as circles', (tester) async {
    final run = await _start(
      tester,
      setUp: (seerr) => seerr.answers[1399] = _read(2),
    );
    await _open(tester, run, MediaKind.series, 5, tmdb: 1399);

    expect(
      find.descendant(
        of: find.byType(PosterRail),
        matching: find.byType(ClipOval),
      ),
      findsNWidgets(2),
    );
    await _stop(tester, run);
  });

  testWidgets('with third-party artwork off no photo is asked for', (
    tester,
  ) async {
    final run = await _start(
      tester,
      setUp: (seerr) => seerr.answers[1399] = _read(4),
    );
    await _open(tester, run, MediaKind.series, 5, tmdb: 1399);

    expect(find.text('Actor 1'), findsOneWidget);
    expect(find.text('A1'), findsOneWidget);
    expect(run.spy.served, isEmpty);
    expect(_networkImages, findsNothing);
    await _stop(tester, run);
  });

  testWidgets('with artwork on the photos are asked for and fetched', (
    tester,
  ) async {
    final run = await _start(
      tester,
      artwork: true,
      setUp: (seerr) => seerr.answers[1399] = _read(4),
    );
    await _open(tester, run, MediaKind.series, 5, tmdb: 1399);

    expect(run.spy.served, isNotEmpty);
    expect(_networkImages, findsWidgets);
    await _stop(tester, run);
  });

  testWidgets('a tap on a cast member opens the Seerr person page', (
    tester,
  ) async {
    final run = await _start(
      tester,
      setUp: (seerr) => seerr.answers[1399] = _read(3),
    );
    await _open(tester, run, MediaKind.series, 5, tmdb: 1399);

    await tester.tap(find.text('Actor 2'));
    await _step(tester);

    expect(find.text('Seerr person-2'), findsOneWidget);
    await _stop(tester, run);
  });

  testWidgets('one read gives the cast and the trailer, and is not repeated '
      'by a rebuild or by coming back to the page', (tester) async {
    final run = await _start(
      tester,
      setUp: (seerr) => seerr.answers[1399] = _read(3, trailer: _trailer),
    );
    await _open(tester, run, MediaKind.series, 5, tmdb: 1399);
    expect(find.text(_heading), findsOneWidget);
    expect(_trailerButton, findsOneWidget);
    expect(run.cast.reads, hasLength(1));

    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(run.cast.reads, hasLength(1));
    expect(run.seerr.asked.where((ask) => ask != 'trending'), isEmpty);

    run.router.pop();
    await _step(tester);
    await _open(tester, run, MediaKind.series, 5, tmdb: 1399);

    expect(find.text(_heading), findsOneWidget);
    expect(run.cast.reads, hasLength(1));
    await _stop(tester, run);
  });

  testWidgets('a refresh reads again and shows what changed', (tester) async {
    final run = await _start(
      tester,
      setUp: (seerr) => seerr.answers[1399] = _read(2),
    );
    await _open(tester, run, MediaKind.series, 5, tmdb: 1399);
    expect(find.text('Actor 2'), findsOneWidget);
    expect(run.cast.reads, hasLength(1));

    run.cast.answers[1399] = _read(3, trailer: _trailer);
    await tester.tap(find.byIcon(Icons.refresh));
    await _step(tester);

    expect(run.cast.reads, hasLength(2));
    expect(find.text('Actor 3'), findsOneWidget);
    expect(_trailerButton, findsOneWidget);
    await _stop(tester, run);
  });

  testWidgets('a refresh that fails keeps the rail and says when it was '
      'read', (tester) async {
    final run = await _start(
      tester,
      setUp: (seerr) => seerr.answers[1399] = _read(2, trailer: _trailer),
    );
    await _open(tester, run, MediaKind.series, 5, tmdb: 1399);
    expect(find.textContaining('Read at'), findsNothing);

    run.cast.answers[1399] = const Err(ServerError(statusCode: 500));
    await tester.tap(find.byIcon(Icons.refresh));
    await _step(tester);

    expect(find.text('Actor 1'), findsOneWidget);
    expect(_trailerButton, findsOneWidget);
    expect(find.textContaining('Read at'), findsOneWidget);
    expect(find.text('Try again'), findsNothing);
    await _stop(tester, run);
  });

  testWidgets('an old successful read says when it was read', (tester) async {
    final base = DateTime(2026, 12, 26, 12);
    var calls = 0;
    final gate = Completer<void>();
    final run = await _start(
      tester,
      clock: () => base.add(Duration(minutes: calls++ == 0 ? 0 : 20)),
      setUp: (seerr) => seerr.answers[1399] = _read(2),
    );

    await _open(tester, run, MediaKind.series, 5, tmdb: 1399);
    expect(find.textContaining('Read at'), findsNothing);
    run.cast.castGate = gate;
    await tester.tap(find.byIcon(Icons.refresh));
    await _step(tester);
    calls = 0;
    gate.complete();
    await _step(tester);

    expect(find.text('Actor 1'), findsOneWidget);
    expect(find.textContaining('Read at'), findsOneWidget);
    await _stop(tester, run);
  });

  for (final (age, stamped) in [
    (const Duration(minutes: 14, seconds: 59), false),
    (const Duration(minutes: 15), false),
    (const Duration(minutes: 15, seconds: 1), true),
  ]) {
    testWidgets('a read ${age.inSeconds} s old '
        '${stamped ? 'carries' : 'does not carry'} a stamp on the cast and '
        'the strip', (tester) async {
      final base = DateTime(2026, 12, 26, 12);
      var calls = 0;
      final gate = Completer<void>();
      final run = await _start(
        tester,
        clock: () => calls++ == 0 ? base : base.add(age),
        setUp: (seerr) => seerr.answers[1399] = _watchRead(cast: 2),
      );
      await run.app.services.preferences.saveWatchRegion(
        await run.app.activeProfile,
        'AU',
      );
      await _open(
        tester,
        run,
        MediaKind.series,
        5,
        tmdb: 1399,
        slots: 'watchProviders,castAndTrailer',
      );
      run.cast.castGate = gate;
      await tester.tap(find.byIcon(Icons.refresh));
      await _step(tester);
      calls = 0;
      gate.complete();
      await _step(tester);

      expect(find.text('Netflix'), findsOneWidget);
      expect(find.text('Actor 1'), findsOneWidget);
      expect(
        find.textContaining('Read at'),
        stamped ? findsNWidgets(2) : findsNothing,
      );
      await _stop(tester, run);
    });
  }

  testWidgets('a fresh successful read carries no stamp', (tester) async {
    final run = await _start(
      tester,
      clock: () => DateTime(2026, 12, 26, 12),
      setUp: (seerr) => seerr.answers[1399] = _read(2),
    );

    await _open(tester, run, MediaKind.series, 5, tmdb: 1399);

    expect(find.text('Actor 1'), findsOneWidget);
    expect(find.textContaining('Read at'), findsNothing);
    await _stop(tester, run);
  });

  testWidgets('reads again when the profile changes', (tester) async {
    final run = await _start(
      tester,
      setUp: (seerr) => seerr.answers[1399] = _read(2),
    );
    await _open(tester, run, MediaKind.series, 5, tmdb: 1399);
    expect(run.cast.reads, hasLength(1));

    await run.app.add(run.module, 'Second Seerr');
    await _step(tester);
    await _step(tester);

    expect(run.cast.reads.length, greaterThan(1));
    await _stop(tester, run);
  });

  testWidgets('a failed read after a profile change keeps the old cast and '
      'says when it was read', (tester) async {
    final run = await _start(
      tester,
      setUp: (seerr) => seerr.answers[1399] = _read(2),
    );
    await _open(tester, run, MediaKind.series, 5, tmdb: 1399);
    expect(find.text('Actor 2'), findsOneWidget);
    expect(find.textContaining('Read at'), findsNothing);

    run.cast.answers[1399] = const Err(ServerError(statusCode: 500));
    await run.app.add(run.module, 'Second Seerr');
    await _step(tester);
    await _step(tester);

    expect(run.cast.reads.length, greaterThan(1));
    expect(find.text('Actor 1'), findsOneWidget);
    expect(find.text('Actor 2'), findsOneWidget);
    expect(find.textContaining('Read at'), findsOneWidget);
    await _stop(tester, run);
  });

  testWidgets('a slow read that ends after a newer one does not replace it', (
    tester,
  ) async {
    final slow = Completer<void>();
    final run = await _start(
      tester,
      setUp: (seerr) {
        seerr.castGate = slow;
        seerr.answers[1399] = Ok(
          TitleCastAndTrailer(cast: [_credit(1, name: 'Old')]),
        );
      },
    );
    await _open(tester, run, MediaKind.series, 5, tmdb: 1399);
    run.cast.castGate = null;
    run.cast.answers[1399] = Ok(
      TitleCastAndTrailer(cast: [_credit(2, name: 'Fresh')]),
    );
    await tester.tap(find.byIcon(Icons.refresh));
    await _step(tester);
    expect(find.text('Fresh'), findsOneWidget);

    slow.complete();
    await _step(tester);

    expect(find.text('Fresh'), findsOneWidget);
    expect(find.text('Old'), findsNothing);
    await _stop(tester, run);
  });

  testWidgets('a slow failed read that ends after a newer one does not hide '
      'it', (tester) async {
    final slow = Completer<void>();
    final run = await _start(
      tester,
      setUp: (seerr) {
        seerr.castGate = slow;
        seerr.answers[1399] = const Err(ServerError(statusCode: 500));
      },
    );
    await _open(tester, run, MediaKind.series, 5, tmdb: 1399);
    run.cast.castGate = null;
    run.cast.answers[1399] = _read(2);
    await tester.tap(find.byIcon(Icons.refresh));
    await _step(tester);
    expect(find.text('Actor 1'), findsOneWidget);

    slow.complete();
    await _step(tester);

    expect(find.text('Actor 1'), findsOneWidget);
    expect(find.textContaining('Read at'), findsNothing);
    await _stop(tester, run);
  });

  for (final (mode, trueBlack, label) in [
    (ThemeMode.light, false, 'light'),
    (ThemeMode.dark, false, 'dark'),
    (ThemeMode.dark, true, 'true black'),
  ]) {
    for (final scale in [1.0, 1.5, 2.0, 2.5, 3.0]) {
      testWidgets('is accessible at 320 dp, ${scale * 100}% text, in $label', (
        tester,
      ) async {
        final semantics = tester.ensureSemantics();
        final run = await _start(
          tester,
          scale: scale,
          size: const Size(320, 640),
          mode: mode,
          trueBlack: trueBlack,
          setUp: (seerr) => seerr.answers[1399] = Ok(
            TitleCastAndTrailer(
              cast: [
                _credit(1, name: 'Anna Gunn with a rather long name indeed'),
                _credit(2, photo: false),
                _credit(3),
              ],
              trailer: _trailer,
            ),
          ),
        );

        await _open(
          tester,
          run,
          MediaKind.series,
          5,
          tmdb: 1399,
          title: 'A series with a rather long title that must wrap',
        );

        expect(tester.takeException(), isNull);
        expect(find.text(_heading), findsOneWidget);
        expectTextFits(find.text(_heading));
        expectTextFits(find.text('Trailer'));
        expectTextFits(find.textContaining('Anna'));
        expectTextFits(find.textContaining('Role'));
        expectTextFits(find.textContaining('Cast as Seerr'));
        await expectAccessibleThroughout(
          tester,
          scrollable: _scroller,
          bothThemes: false,
        );
        semantics.dispose();
        await _stop(tester, run);
      });
    }
  }

  group('where to watch and the trailer on a library page', () {
    const strip = 'watchProviders';

    testWidgets('a missing movie shows where it streams, from the one read', (
      tester,
    ) async {
      final run = await _start(
        tester,
        setUp: (seerr) => seerr.answers[603] = _watchRead(),
      );
      await run.app.services.preferences.saveWatchRegion(
        await run.app.activeProfile,
        'AU',
      );

      await _open(tester, run, MediaKind.movie, 5, tmdb: 603, slots: strip);

      expect(find.text('Where to watch'), findsOneWidget);
      expect(find.text('Country: AU'), findsOneWidget);
      expect(find.text('Netflix'), findsOneWidget);
      expect(find.text('Stan'), findsOneWidget);
      expect(find.text('Apple TV'), findsOneWidget);
      expect(find.text('Neon'), findsNothing);
      expect(find.text(_heading), findsNothing);
      expect(run.cast.reads, hasLength(1));
      await _stop(tester, run);
    });

    testWidgets('the saved country of the profile wins over the device', (
      tester,
    ) async {
      tester.platformDispatcher.localeTestValue = const Locale('en', 'NZ');
      addTearDown(tester.platformDispatcher.clearLocaleTestValue);
      final run = await _start(
        tester,
        setUp: (seerr) => seerr.answers[603] = _watchRead(),
      );
      await _open(tester, run, MediaKind.movie, 5, tmdb: 603, slots: strip);
      expect(find.text('Country: NZ'), findsOneWidget);
      expect(find.text('Neon'), findsOneWidget);

      run.router.pop();
      await _step(tester);
      await run.app.services.preferences.saveWatchRegion(
        await run.app.activeProfile,
        'AU',
      );
      await run.app.services.preferences.saveWatchRegion(
        await run.app.addProfile('Other'),
        'NZ',
      );
      await _open(tester, run, MediaKind.movie, 6, tmdb: 603, slots: strip);

      expect(find.text('Country: AU'), findsOneWidget);
      expect(find.text('Netflix'), findsOneWidget);
      expect(find.text('Neon'), findsNothing);
      await _stop(tester, run);
    });

    testWidgets('with no saved country and no device region it asks for one', (
      tester,
    ) async {
      tester.platformDispatcher.localeTestValue = const Locale('en');
      addTearDown(tester.platformDispatcher.clearLocaleTestValue);
      final run = await _start(
        tester,
        setUp: (seerr) => seerr.answers[603] = _watchRead(),
      );

      await _open(tester, run, MediaKind.movie, 5, tmdb: 603, slots: strip);

      expect(find.text('Where to watch'), findsOneWidget);
      expect(find.text(_attribution), findsOneWidget);
      expect(
        find.text('Choose a country to see where this title is listed.'),
        findsOneWidget,
      );
      expect(find.textContaining('Country:'), findsNothing);
      expect(find.text('Netflix'), findsNothing);
      expect(find.text('Change country'), findsOneWidget);
      await _stop(tester, run);
    });

    testWidgets('a device region the title is not listed in says so', (
      tester,
    ) async {
      tester.platformDispatcher.localeTestValue = const Locale('en', 'DE');
      addTearDown(tester.platformDispatcher.clearLocaleTestValue);
      final run = await _start(
        tester,
        setUp: (seerr) => seerr.answers[603] = _watchRead(),
      );

      await _open(tester, run, MediaKind.movie, 5, tmdb: 603, slots: strip);

      expect(find.text('No streaming listing for DE'), findsOneWidget);
      expect(
        find.text('Choose a country to see where this title is listed.'),
        findsNothing,
      );
      expect(find.text('Netflix'), findsNothing);
      await _stop(tester, run);
    });

    testWidgets('an old read carries the stamp of when it was read', (
      tester,
    ) async {
      final base = DateTime(2026, 12, 26, 12);
      var calls = 0;
      final gate = Completer<void>();
      final run = await _start(
        tester,
        clock: () => base.add(Duration(minutes: calls++ == 0 ? 0 : 20)),
        setUp: (seerr) => seerr.answers[603] = _watchRead(),
      );
      await run.app.services.preferences.saveWatchRegion(
        await run.app.activeProfile,
        'AU',
      );
      await _open(
        tester,
        run,
        MediaKind.movie,
        5,
        tmdb: 603,
        slots: 'watchProviders,castAndTrailer',
      );
      expect(find.textContaining('Read at'), findsNothing);

      run.cast.castGate = gate;
      await tester.tap(find.byIcon(Icons.refresh));
      await _step(tester);
      calls = 0;
      gate.complete();
      await _step(tester);

      expect(find.text('Netflix'), findsOneWidget);
      expect(find.textContaining('Read at'), findsOneWidget);
      await _stop(tester, run);
    });

    testWidgets('a failed read keeps the strip and says when it was read', (
      tester,
    ) async {
      final run = await _start(
        tester,
        setUp: (seerr) => seerr.answers[603] = _watchRead(),
      );
      await run.app.services.preferences.saveWatchRegion(
        await run.app.activeProfile,
        'AU',
      );
      await _open(tester, run, MediaKind.movie, 5, tmdb: 603, slots: strip);
      expect(find.textContaining('Read at'), findsNothing);

      run.cast.answers[603] = const Err(ServerError(statusCode: 500));
      await run.app.add(run.module, 'Second Seerr');
      await _step(tester);
      await _step(tester);

      expect(find.text('Netflix'), findsOneWidget);
      expect(find.textContaining('Read at'), findsOneWidget);
      await _stop(tester, run);
    });

    testWidgets('a strip whose Seerr has gone is hidden, not drawn', (
      tester,
    ) async {
      final run = await _start(
        tester,
        setUp: (seerr) => seerr.answers[603] = _watchRead(),
      );
      await run.app.services.preferences.saveWatchRegion(
        await run.app.activeProfile,
        'AU',
      );
      await _open(tester, run, MediaKind.movie, 5, tmdb: 603, slots: strip);
      expect(find.text('Netflix'), findsOneWidget);

      run.cast.answers[603] = const Err(ServerError(statusCode: 500));
      await run.app.add(run.module, 'Second Seerr');
      await run.app.services.profiles.deleteInstance(run.seerrId);
      await _step(tester);
      await _step(tester);

      expect(tester.takeException(), isNull);
      expect(find.text('Netflix'), findsNothing);
      expect(find.text('Where to watch'), findsNothing);
      await _stop(tester, run);
    });

    testWidgets('shows nothing without Seerr and asks nothing', (tester) async {
      final run = await _start(
        tester,
        withSeerr: false,
        setUp: (seerr) => seerr.answers[603] = _watchRead(),
      );

      await _open(tester, run, MediaKind.movie, 5, tmdb: 603, slots: strip);

      expect(find.text('Where to watch'), findsNothing);
      expect(find.byType(Text), findsNothing);
      expect(run.cast.reads, isEmpty);
      _expectNothingDrawn(tester);
      await _stop(tester, run);
    });

    testWidgets('a failed read draws nothing, not a message', (tester) async {
      final run = await _start(
        tester,
        setUp: (seerr) =>
            seerr.answers[603] = const Err(ServerError(statusCode: 500)),
      );

      await _open(tester, run, MediaKind.movie, 5, tmdb: 603, slots: strip);

      expect(run.cast.reads, hasLength(1));
      expect(find.byType(Text), findsNothing);
      _expectNothingDrawn(tester);
      await _stop(tester, run);
    });

    testWidgets('while reading nothing is drawn, then the strip appears', (
      tester,
    ) async {
      final run = await _start(
        tester,
        setUp: (seerr) {
          seerr.answers[603] = _watchRead();
          seerr.castGate = Completer<void>();
        },
      );
      await run.app.services.preferences.saveWatchRegion(
        await run.app.activeProfile,
        'AU',
      );

      await _open(tester, run, MediaKind.movie, 5, tmdb: 603, slots: strip);
      expect(find.byType(Text), findsNothing);
      _expectNothingDrawn(tester);

      run.cast.castGate!.complete();
      await _step(tester);

      expect(find.text('Where to watch'), findsOneWidget);
      await _stop(tester, run);
    });

    testWidgets('a title with no providers draws nothing and no gap', (
      tester,
    ) async {
      final run = await _start(
        tester,
        setUp: (seerr) =>
            seerr.answers[603] = _watchRead(watch: const <WatchRegion>[]),
      );

      await _open(tester, run, MediaKind.movie, 5, tmdb: 603, slots: strip);

      expect(find.byType(Text), findsNothing);
      _expectNothingDrawn(tester);
      await _stop(tester, run);
    });

    testWidgets('the strip, the cast and the trailer share one read', (
      tester,
    ) async {
      final run = await _start(
        tester,
        setUp: (seerr) =>
            seerr.answers[1399] = _watchRead(cast: 3, trailer: _trailer),
      );
      await run.app.services.preferences.saveWatchRegion(
        await run.app.activeProfile,
        'AU',
      );

      await _open(
        tester,
        run,
        MediaKind.series,
        5,
        tmdb: 1399,
        slots: 'watchProviders,castAndTrailer',
      );

      expect(find.text('Where to watch'), findsOneWidget);
      expect(find.text(_heading), findsOneWidget);
      expect(_trailerButton, findsOneWidget);
      expect(run.cast.reads, hasLength(1));
      expect(
        tester.getTopLeft(find.text('Where to watch')).dy,
        lessThan(tester.getTopLeft(_trailerButton).dy),
      );
      expect(
        tester.getTopLeft(_trailerButton).dy,
        lessThan(tester.getTopLeft(find.text(_heading)).dy),
      );
      await _stop(tester, run);
    });

    testWidgets('a refresh reads once more however many slots listen', (
      tester,
    ) async {
      final run = await _start(
        tester,
        setUp: (seerr) => seerr.answers[1399] = _watchRead(cast: 2),
      );
      await _open(
        tester,
        run,
        MediaKind.series,
        5,
        tmdb: 1399,
        slots: 'watchProviders,castAndTrailer',
      );
      expect(run.cast.reads, hasLength(1));

      await tester.tap(find.byIcon(Icons.refresh));
      await _step(tester);

      expect(run.cast.reads, hasLength(2));
      await _stop(tester, run);
    });

    testWidgets('the trailer slot shows the button and not the cast', (
      tester,
    ) async {
      final run = await _start(
        tester,
        setUp: (seerr) =>
            seerr.answers[603] = _watchRead(cast: 3, trailer: _trailer),
      );

      await _open(tester, run, MediaKind.movie, 5, tmdb: 603, slots: 'trailer');

      expect(_trailerButton, findsOneWidget);
      expect(find.text(_heading), findsNothing);
      expect(find.byType(PosterRail), findsNothing);
      expect(find.text('Actor 1'), findsNothing);
      expect(find.text('Where to watch'), findsNothing);
      await tester.tap(_trailerButton);
      await _step(tester);
      expect(browser.opened, [
        (_trailer.toString(), PreferredLaunchMode.externalApplication),
      ]);
      await _stop(tester, run);
    });

    for (final address in [
      'http://www.youtube.com/watch?v=zyxWVU-987',
      'https://evil.example/watch?v=zyxWVU-987',
      'https://www.youtube.com.evil.example/watch?v=zyxWVU-987',
      'javascript:alert(1)',
    ]) {
      testWidgets('the trailer slot offers nothing for $address', (
        tester,
      ) async {
        final run = await _start(
          tester,
          setUp: (seerr) => seerr.answers[603] = _watchRead(
            cast: 2,
            trailer: Uri.parse(address),
          ),
        );

        await _open(
          tester,
          run,
          MediaKind.movie,
          5,
          tmdb: 603,
          slots: 'trailer',
        );

        expect(_trailerButton, findsNothing);
        expect(find.byType(Text), findsNothing);
        expect(browser.opened, isEmpty);
        await _stop(tester, run);
      });
    }

    testWidgets('the trailer slot with no trailer draws nothing', (
      tester,
    ) async {
      final run = await _start(
        tester,
        setUp: (seerr) => seerr.answers[603] = _watchRead(cast: 3),
      );

      await _open(tester, run, MediaKind.movie, 5, tmdb: 603, slots: 'trailer');

      expect(find.byType(Text), findsNothing);
      await _stop(tester, run);
    });

    testWidgets('with third-party artwork off no logo is asked for', (
      tester,
    ) async {
      final run = await _start(
        tester,
        setUp: (seerr) => seerr.answers[603] = _watchRead(cast: 0),
      );
      await run.app.services.preferences.saveWatchRegion(
        await run.app.activeProfile,
        'AU',
      );

      await _open(tester, run, MediaKind.movie, 5, tmdb: 603, slots: strip);

      expect(find.text('Netflix'), findsOneWidget);
      expect(run.spy.served, isEmpty);
      expect(_pictures, findsNothing);
      await _stop(tester, run);
    });

    testWidgets('with artwork on the logos are asked for and fetched', (
      tester,
    ) async {
      final run = await _start(
        tester,
        artwork: true,
        setUp: (seerr) => seerr.answers[603] = _watchRead(cast: 0),
      );
      await run.app.services.preferences.saveWatchRegion(
        await run.app.activeProfile,
        'AU',
      );

      await _open(tester, run, MediaKind.movie, 5, tmdb: 603, slots: strip);

      expect(run.spy.served, isNotEmpty);
      expect(_pictures, findsWidgets);
      await _stop(tester, run);
    });

    testWidgets('every control of the strip is at least 48 dp', (tester) async {
      final run = await _start(
        tester,
        setUp: (seerr) => seerr.answers[603] = _watchRead(cast: 0),
      );
      await run.app.services.preferences.saveWatchRegion(
        await run.app.activeProfile,
        'AU',
      );
      await _open(tester, run, MediaKind.movie, 5, tmdb: 603, slots: strip);

      final controls = find.descendant(
        of: find.byType(CastAndTrailerSlot),
        matching: find.byWidgetPredicate(
          (widget) => widget is ButtonStyleButton,
        ),
      );
      expect(controls, findsNWidgets(4));
      for (final control in controls.evaluate()) {
        final size = control.size!;
        expect(size.height, greaterThanOrEqualTo(48));
        expect(size.width, greaterThanOrEqualTo(48));
      }
      await _stop(tester, run);
    });

    testWidgets('the screen reader meets Where to watch, then Cast', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final run = await _start(
        tester,
        setUp: (seerr) => seerr.answers[1399] = _watchRead(cast: 3),
      );
      await run.app.services.preferences.saveWatchRegion(
        await run.app.activeProfile,
        'AU',
      );
      await _open(
        tester,
        run,
        MediaKind.series,
        5,
        tmdb: 1399,
        slots: 'watchProviders,castAndTrailer',
      );

      expect(
        _headings(tester)
            .where(['Where to watch', 'Stream', 'Buy', _heading].contains),
        ['Where to watch', 'Stream', 'Buy', _heading],
      );
      semantics.dispose();
      await _stop(tester, run);
    });

    for (final (mode, trueBlack, label) in [
      (ThemeMode.light, false, 'light'),
      (ThemeMode.dark, false, 'dark'),
      (ThemeMode.dark, true, 'true black'),
    ]) {
      for (final (chosen, scale) in [
        for (final scale in [1.0, 1.5, 2.0, 2.5, 3.0]) (true, scale),
        for (final scale in [1.0, 2.0, 3.0]) (false, scale),
      ]) {
        testWidgets('the strip fits 320 dp at ${scale * 100}% text in $label'
            '${chosen ? '' : ' while asking for a country'}', (tester) async {
          final semantics = tester.ensureSemantics();
          if (!chosen) {
            tester.platformDispatcher.localeTestValue = const Locale('en');
            addTearDown(tester.platformDispatcher.clearLocaleTestValue);
          }
          final run = await _start(
            tester,
            scale: scale,
            size: const Size(320, 640),
            mode: mode,
            trueBlack: trueBlack,
            setUp: (seerr) => seerr.answers[1399] = _watchRead(
              cast: 2,
              trailer: _trailer,
              watch: _longRegions,
            ),
          );
          if (chosen) {
            await run.app.services.preferences.saveWatchRegion(
              await run.app.activeProfile,
              'AU',
            );
          }
          await _open(
            tester,
            run,
            MediaKind.series,
            5,
            tmdb: 1399,
            slots: 'watchProviders,castAndTrailer',
          );

          expect(tester.takeException(), isNull);
          expect(find.text(_attribution), findsOneWidget);
          expect(
            find.text('Choose a country to see where this title is listed.'),
            chosen ? findsNothing : findsOneWidget,
          );
          for (final text in [
            find.text('Where to watch'),
            find.text(_attribution),
            if (!chosen)
              find.text('Choose a country to see where this title is listed.'),
            if (chosen) ...[
              find.text('Stream'),
              find.text('Buy'),
              find.textContaining('Country'),
              find.textContaining('A streaming service'),
            ],
            find.text('Change country'),
          ]) {
            expectTextFits(text);
            for (final element in text.evaluate()) {
              expect(
                (element.renderObject! as RenderParagraph).didExceedMaxLines,
                isFalse,
              );
            }
          }
          await expectAccessibleThroughout(
            tester,
            scrollable: _scroller,
            bothThemes: false,
          );
          semantics.dispose();
          await _stop(tester, run);
        });
      }
    }
  });
}

const _attribution =
    'Listed by country. Data from TMDB via Seerr (JustWatch). '
    'Not checked against your subscriptions.';

WatchProvider _provider(int id, String name) => WatchProvider(
  id: id,
  name: name,
  logo: MediaImage(
    type: MediaImageType.other,
    remoteUrl: Uri.parse('https://image.tmdb.org/t/p/w92/p$id.jpg'),
  ),
);

final _regions = [
  WatchRegion(
    code: 'AU',
    link: Uri.parse('https://www.themoviedb.org/movie/603/watch?locale=AU'),
    stream: [_provider(8, 'Netflix'), _provider(9, 'Stan')],
    buy: [_provider(2, 'Apple TV')],
  ),
  WatchRegion(code: 'NZ', stream: [_provider(10, 'Neon')]),
];

final _longRegions = [
  WatchRegion(
    code: 'AU',
    link: Uri.parse('https://www.themoviedb.org/movie/603/watch?locale=AU'),
    stream: [
      _provider(8, 'A streaming service with a very long name indeed'),
      _provider(9, 'Stan'),
    ],
    buy: [_provider(2, 'Apple TV')],
  ),
];

Result<TitleCastAndTrailer, ServiceFailure> _watchRead({
  int cast = 0,
  Uri? trailer,
  List<WatchRegion>? watch,
}) => Ok(
  TitleCastAndTrailer(
    cast: [for (var i = 1; i <= cast; i++) _credit(i)],
    trailer: trailer,
    watch: watch ?? _regions,
  ),
);

bool _decoratedWithPicture(Widget widget) =>
    widget is DecoratedBox &&
    widget.decoration is BoxDecoration &&
    (widget.decoration as BoxDecoration).image != null;

final _pictures = find.byWidgetPredicate(
  (widget) =>
      (widget is Image && _fetchesFromNetwork(widget)) ||
      widget is FadeInImage ||
      _decoratedWithPicture(widget),
  skipOffstage: false,
);

List<String> _headings(WidgetTester tester) {
  final found = <String>[];
  void visit(SemanticsNode node) {
    final data = node.getSemanticsData();
    if (data.flagsCollection.isHeader && data.label.isNotEmpty) {
      found.add(data.label);
    }
    node
        .debugListChildrenInOrder(DebugSemanticsDumpOrder.traversalOrder)
        .forEach(visit);
  }

  visit(
    tester.binding.renderViews.first.owner!.semanticsOwner!.rootSemanticsNode!,
  );
  return found;
}
