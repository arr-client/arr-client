library;

import 'dart:io';

import 'package:arr_client/app/navigation/destinations.dart';
import 'package:arr_client/app/navigation/locations.dart';
import 'package:arr_client/app/providers.dart';
import 'package:arr_client/features/discover/discover_browse.dart';
import 'package:arr_client/features/settings/suggestions/suggestions_settings.dart';
import 'package:core/core.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../../../app/support.dart' show FakeModule, settle;
import '../../../text_fits.dart';
import '../../discover/tab_support.dart';
import '../../home/support.dart' show ArtworkSpy;

const _poster = 'https://images.invalid/kept.jpg';

class _TaggedLoader implements ArtworkLoader {
  _TaggedLoader(this.instanceId, this.asked, this.inner);

  final String instanceId;
  final List<(String, Uri)> asked;
  final ArtworkLoader inner;

  @override
  ImageProvider<Object>? image(MediaImage image) {
    final url = image.remoteUrl;
    if (url != null) asked.add((instanceId, url));
    return inner.image(image);
  }
}

class _TaggedScope extends ScopeNotifier {
  _TaggedScope(this.asked);

  final List<(String, Uri)> asked;

  @override
  ProfileScope? build() {
    final services = ref.watch(appServicesProvider);
    final changes = services.registry.changes.listen(
      (scope) => state = _tagged(scope, services.log),
    );
    ref.onDispose(changes.cancel);
    return _tagged(services.registry.scope, services.log);
  }

  ProfileScope? _tagged(ProfileScope? scope, Logger log) => scope == null
      ? null
      : ProfileScope(
          profileId: scope.profileId,
          isCurrent: () => scope.isCurrent,
          log: log,
          instances: [
            for (final active in scope.instances)
              ActiveInstance(
                module: active.module,
                isCurrent: () => active.isCurrent,
                connection: active.connection,
                context: InstanceContext(
                  instance: active.context.instance,
                  http: active.context.http,
                  artwork: _TaggedLoader(
                    active.instance.id,
                    asked,
                    active.context.artwork,
                  ),
                  navigator: active.context.navigator,
                  cache: active.context.cache,
                  logger: active.context.logger,
                  session: active.context.session,
                  seen: active.context.seen,
                  episodeColumns: active.context.episodeColumns,
                  discoverLayout: active.context.discoverLayout,
                  files: active.context.files,
                  watchRegion: active.context.watchRegion,
                ),
              ),
          ],
        );
}

class _CountingHttp extends HttpOverrides {
  var clients = 0;

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    clients++;
    return super.createHttpClient(context);
  }
}

int _realImages(WidgetTester tester) {
  var found = 0;
  for (final image in tester.widgetList<Image>(
    find.byType(Image, skipOffstage: false),
  )) {
    var provider = image.image;
    while (provider is ResizeImage) {
      provider = provider.imageProvider;
    }
    if (provider is! AssetImage && provider is! MemoryImage) found++;
  }
  return found;
}

void _expectWhole(Finder text) {
  expectTextFits(text);
  for (final element in text.evaluate()) {
    final paragraph = element.renderObject;
    if (paragraph is! RenderParagraph) continue;
    expect(paragraph.didExceedMaxLines, isFalse);
  }
}

void _seed(TabSeerr seerr) {
  seerr.pages[DiscoveryCategory.trending] = tabPage([
    entry(4, 'Plain Film'),
    entry(5, 'Plain Show', type: DiscoveryMediaType.series),
    entry(6, 'Third Film'),
  ]);
}

Future<TabHarness> _open(
  WidgetTester tester, {
  List<(int, String, DiscoveryMediaType)> hidden = const [],
  Size size = const Size(400, 900),
  double textScale = 1,
  bool trueBlack = false,
  bool artwork = true,
  bool rtl = false,
  String? poster,
  String at = '',
  List<Override> overrides = const [],
}) async {
  final home = await TabHarness.start(tester, size: size, seed: _seed);
  if (!artwork) {
    await home.app.services.preferences.setLoadThirdPartyArtwork(false);
  }
  final profile = await home.app.activeProfile;
  await home.app.services.preferences.saveHiddenTitles(profile, [
    for (final (id, name, type) in hidden)
      HiddenTitle(
        serviceId: home.instanceId,
        mediaType: type,
        tmdbId: id,
        title: name,
        year: 2024,
        poster: poster,
      ),
  ]);
  await home.pump(
    tester,
    at: at.isEmpty ? suggestionsSettingsLocation : at,
    overrides: overrides,
    textScale: textScale,
    trueBlack: trueBlack,
    rtl: rtl,
  );
  return home;
}

const _film = DiscoveryMediaType.movie;
const _series = DiscoveryMediaType.series;

Future<void> _reveal(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(finder, 100);
  await tester.pump();
}

Finder _showAgain() => find.widgetWithText(TextButton, 'Show again');

void main() {
  testWidgets('is a Suggestions entry in Settings that opens the page', (
    tester,
  ) async {
    final home = await _open(tester, at: moreLocation(MoreEntry.settings));

    await tester.scrollUntilVisible(
      find.text('Suggestions'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Suggestions'), findsOneWidget);
    expect(
      find.text('Titles you hid from Discover, Search and Home'),
      findsOneWidget,
    );
    await tester.ensureVisible(find.text('Suggestions'));
    await tester.tap(find.text('Suggestions'));
    await settle(tester);

    expect(find.byType(SuggestionsSettingsScreen), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('says nothing is hidden and where to start', (tester) async {
    final home = await _open(tester);

    expect(find.textContaining('Nothing is hidden'), findsOneWidget);
    expect(find.text('Show again'), findsNothing);
    expect(find.textContaining('Never sent anywhere'), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('lists each hidden title with its kind and year, and a count', (
    tester,
  ) async {
    final home = await _open(
      tester,
      hidden: [(4, 'Plain Film', _film), (5, 'Plain Show', _series)],
    );

    expect(find.text('2 hidden titles'), findsOneWidget);
    expect(find.text('Plain Film'), findsOneWidget);
    expect(find.text('Plain Show'), findsOneWidget);
    expect(find.text('Show again'), findsNWidgets(2));
    expect(find.textContaining('Movie'), findsOneWidget);
    expect(find.textContaining('Series'), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('counts one title in the singular', (tester) async {
    final home = await _open(tester, hidden: [(4, 'Plain Film', _film)]);

    expect(find.text('1 hidden title'), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('Show again takes the title off the list and the count follows '
      'and the choice is forgotten', (tester) async {
    final home = await _open(
      tester,
      hidden: [(4, 'Plain Film', _film), (5, 'Plain Show', _series)],
    );

    await tester.tap(_showAgain().first);
    await settle(tester);

    expect(find.text('Plain Film'), findsNothing);
    expect(find.text('Plain Show'), findsOneWidget);
    expect(find.text('1 hidden title'), findsOneWidget);
    final kept = await home.app.services.preferences.hiddenTitles(
      await home.app.activeProfile,
    );
    expect([for (final title in kept) title.tmdbId], [5]);
    await tester.tap(_showAgain().first);
    await settle(tester);
    expect(find.textContaining('Nothing is hidden'), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('a title let back in is on Discover again', (tester) async {
    final home = await _open(
      tester,
      hidden: [(4, 'Plain Film', _film)],
      size: const Size(400, 3200),
    );

    await tester.tap(_showAgain().first);
    await settle(tester);
    home.router.go('/discover');
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(DiscoverBrowse), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(PosterRail),
        matching: find.text('Plain Film'),
      ),
      findsWidgets,
    );
    await home.stop(tester);
  });

  testWidgets('the Show again button is named for its title and is 48 dp', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final home = await _open(tester, hidden: [(4, 'Plain Film', _film)]);

    expect(
      find.bySemanticsLabel(RegExp('Show Plain Film again')),
      findsOneWidget,
    );
    final size = tester.getSize(_showAgain());
    expect(size.height, greaterThanOrEqualTo(48));
    expect(size.width, greaterThanOrEqualTo(48));
    final button = tester.widget<TextButton>(_showAgain());
    expect(button.style?.minimumSize?.resolve({}), const Size(48, 48));
    semantics.dispose();
    await home.stop(tester);
  });

  testWidgets('is reachable with the keyboard', (tester) async {
    final home = await _open(tester, hidden: [(4, 'Plain Film', _film)]);

    final node = Focus.of(tester.element(find.text('Show again')));
    expect(node.canRequestFocus, isTrue);
    node.requestFocus();
    await tester.pump();
    expect(node.hasPrimaryFocus, isTrue);
    await home.stop(tester);
  });

  group('artwork', () {
    testWidgets('each poster is asked for through the loader of its own '
        'service', (tester) async {
      final asked = <(String, Uri)>[];
      final other = FakeModule(
        'other',
        offers: const {CapabilityKind.discovery},
        category: ModuleCategory.requests,
      );
      final home = await TabHarness.start(
        tester,
        size: const Size(400, 900),
        seed: _seed,
        extra: [other],
      );
      final otherId = await home.app.add(other, 'Other');
      await home.app.services.preferences.saveHiddenTitles(
        await home.app.activeProfile,
        [
          HiddenTitle(
            serviceId: otherId,
            mediaType: _film,
            tmdbId: 4,
            title: 'Plain Film',
            poster: 'https://images.invalid/other.jpg',
          ),
          HiddenTitle(
            serviceId: home.instanceId,
            mediaType: _series,
            tmdbId: 5,
            title: 'Plain Show',
            poster: 'https://images.invalid/first.jpg',
          ),
        ],
      );
      await home.pump(
        tester,
        at: suggestionsSettingsLocation,
        overrides: [scopeProvider.overrideWith(() => _TaggedScope(asked))],
      );

      expect(
        asked,
        containsAll([
          (otherId, Uri.parse('https://images.invalid/other.jpg')),
          (home.instanceId, Uri.parse('https://images.invalid/first.jpg')),
        ]),
      );
      expect(home.instanceId, isNot(otherId));
      await home.stop(tester);
    });

    testWidgets('off asks for no picture at all', (tester) async {
      final counter = _CountingHttp();
      final previous = HttpOverrides.current;
      HttpOverrides.global = counter;
      addTearDown(() => HttpOverrides.global = previous);
      final spy = ArtworkSpy();
      final home = await _open(
        tester,
        artwork: false,
        poster: _poster,
        hidden: [(4, 'Plain Film', _film), (5, 'Plain Show', _series)],
        overrides: [spy.override],
      );

      expect(find.text('Plain Film'), findsOneWidget);
      expect(_realImages(tester), 0);
      expect(spy.served, isEmpty);
      expect(counter.clients, 0);
      await home.stop(tester);
    });

    testWidgets('on does ask for the picture, so the check above can fail', (
      tester,
    ) async {
      final spy = ArtworkSpy();
      final home = await _open(
        tester,
        poster: _poster,
        hidden: [(4, 'Plain Film', _film)],
        overrides: [spy.override],
      );

      expect(spy.asked, contains(Uri.parse(_poster)));
      expect(_realImages(tester), greaterThan(0));
      await home.stop(tester);
    });
  });

  group('sizes', () {
    for (final scale in [1.0, 1.5, 2.0, 3.0]) {
      for (final mode in ['light and dark', 'true black']) {
        testWidgets('the page at 320 dp and ${scale * 100}% text in $mode '
            'fits and is accessible', (tester) async {
          final semantics = tester.ensureSemantics();
          final home = await _open(
            tester,
            size: const Size(320, 640),
            textScale: scale,
            trueBlack: mode == 'true black',
            hidden: [
              (4, 'A Very Long Title That Needs Several Lines', _film),
              (5, 'Plain Show', _series),
            ],
          );

          expect(tester.takeException(), isNull);
          await _reveal(tester, find.text('2 hidden titles'));
          _expectWhole(find.text('2 hidden titles'));
          await _reveal(
            tester,
            find.text('A Very Long Title That Needs Several Lines'),
          );
          _expectWhole(find.text('A Very Long Title That Needs Several Lines'));
          await _reveal(tester, _showAgain().first);
          final size = tester.getSize(_showAgain().first);
          expect(size.height, greaterThanOrEqualTo(48));
          await expectAccessibleThroughout(
            tester,
            bothThemes: mode != 'true black',
          );
          semantics.dispose();
          await home.stop(tester);
        });
      }
    }

    testWidgets('works right to left, with the poster on the right', (
      tester,
    ) async {
      final home = await _open(
        tester,
        size: const Size(320, 640),
        textScale: 2,
        rtl: true,
        hidden: [(4, 'Plain Film', _film)],
      );

      expect(tester.takeException(), isNull);
      await _reveal(tester, find.text('Plain Film'));
      final text = tester.getRect(find.text('Plain Film'));
      final poster = tester.getRect(find.byType(ArtworkPoster));
      expect(poster.center.dx, greaterThan(text.center.dx));
      await home.stop(tester);
    });
  });
}
