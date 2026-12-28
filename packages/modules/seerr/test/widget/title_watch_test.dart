import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:core/core.dart';
import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:seerr/src/screens/title_watch.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/testing/text_fits.dart';
import 'package:ui/ui.dart';
import 'package:url_launcher_platform_interface/link.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

import '../contract/support.dart';
import 'support.dart';

const _movie = 'seerr/titles/movie/155';

typedef _Wire = Map<String, Object?>;

class _Browser extends UrlLauncherPlatform with MockPlatformInterfaceMixin {
  final opened = <(String, PreferredLaunchMode)>[];

  @override
  LinkDelegate? get linkDelegate => null;

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    opened.add((url, options.mode));
    return true;
  }
}

_Browser _browser() {
  final browser = _Browser();
  final before = UrlLauncherPlatform.instance;
  UrlLauncherPlatform.instance = browser;
  addTearDown(() => UrlLauncherPlatform.instance = before);
  return browser;
}

class _CountingHttp extends HttpOverrides {
  var clients = 0;

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    clients++;
    return super.createHttpClient(context);
  }
}

class _Scope implements WatchRegionScope {
  _Scope({this.saved, this.failing = false});

  String? saved;

  final bool failing;

  final writes = <String>[];

  @override
  Future<String?> read() async {
    if (failing) throw StateError('unreadable');
    return saved;
  }

  @override
  Future<void> save(String region) async {
    if (failing) throw StateError('unwritable');
    writes.add(region);
    saved = region;
  }
}

List<_Wire> _regions(_Wire wire) => [
  for (final entry in wire['watchProviders']! as List<Object?>) entry! as _Wire,
];

_Wire _region(_Wire wire, String code) =>
    _regions(wire).firstWhere((entry) => entry['iso_3166_1'] == code);

List<_Wire> _group(_Wire region, String key) => [
  for (final entry in (region[key] as List<Object?>?) ?? const [])
    entry! as _Wire,
];

List<String> _names(_Wire region, String key) {
  final entries = _group(region, key);
  final order = [for (var i = 0; i < entries.length; i++) (i, entries[i])]
    ..sort((a, b) {
      final byPriority = (a.$2['displayPriority']! as int).compareTo(
        b.$2['displayPriority']! as int,
      );
      return byPriority != 0 ? byPriority : a.$1.compareTo(b.$1);
    });
  return [for (final (_, entry) in order) entry['name']! as String];
}

List<String> _listedCodes(_Wire wire) => [
  for (final entry in _regions(wire))
    if (_group(entry, 'flatrate').isNotEmpty || _group(entry, 'buy').isNotEmpty)
      entry['iso_3166_1']! as String,
];

String _absent(_Wire wire) {
  final listed = _listedCodes(wire);
  const letters = 'ABCDEFGHIJKLMNOPQRSTUVWXY';
  return [
    for (final first in letters.split(''))
      for (final second in letters.split('')) '$first$second',
  ].firstWhere((code) => !listed.contains(code));
}

FakeSeerr _server({
  Product product = Product.seerr,
  _Wire Function(_Wire wire)? movie,
  Answer? answer,
}) {
  final film = _tmdbLinks(recorded('movie_credits', product));
  final server = HeldServer(product: product)
    ..set('GET api/v1/auth/me', ok(fixture('auth_me_admin', product)))
    ..set('GET api/v1/user/1/quota', ok(fixture('quota_used', product)))
    ..set(
      'GET api/v1/movie/155',
      answer ?? json(movie == null ? film : movie(film)),
    );
  return server;
}

String _link(Object? code) =>
    'https://www.themoviedb.org/movie/155/watch?locale=$code';

List<_Wire> _tmdbRegions(List<_Wire> regions) => [
  for (final region in regions)
    '${region['link']}'.startsWith('https://redacted.invalid/')
        ? {...region, 'link': _link(region['iso_3166_1'])}
        : region,
];

_Wire _tmdbLinks(_Wire wire) => {
  ...wire,
  'watchProviders': _tmdbRegions(_regions(wire)),
};

_Wire _with(_Wire wire, List<_Wire> regions) => {
  ...wire,
  'watchProviders': _tmdbRegions(regions),
};

_Wire _service(int id, int priority) => {
  'id': id,
  'displayPriority': priority,
  'logoPath': '/redacted/$id.png',
  'name': 'Service $id',
};

Future<void> _open(
  WidgetTester tester,
  FakeSeerr server, {
  Locale? locale = const Locale('en', 'AU'),
  WatchRegionScope? scope,
  ArtworkLoader? artwork,
  Size size = const Size(400, 6000),
  double textScale = 1,
  Brightness brightness = Brightness.light,
  bool trueBlack = false,
  Widget Function(Widget child)? wrap,
}) async {
  if (locale != null) {
    tester.platformDispatcher.localeTestValue = locale;
    addTearDown(tester.platformDispatcher.clearLocaleTestValue);
  }
  await openSeerr(
    tester,
    server,
    at: _movie,
    size: size,
    textScale: textScale,
    brightness: brightness,
    trueBlack: trueBlack,
    artwork: artwork,
    watchRegion: scope,
    wrap: wrap ?? (child) => child,
  );
}

Finder _section() => find.byType(WhereToWatch);

Finder _inSection(Finder finder) =>
    find.descendant(of: _section(), matching: finder);

Finder _provider(String name) => find.widgetWithText(OutlinedButton, name);

Finder _change() => find.widgetWithText(TextButton, 'Change country');

Finder _row(String code) =>
    find.ancestor(of: find.text(code), matching: find.byType(InkWell)).first;

Finder _sheet() => find.byType(BottomSheet);

Future<void> _reach(WidgetTester tester, String code) async {
  await tester.scrollUntilVisible(
    find.descendant(of: _sheet(), matching: find.text(code)),
    200,
    scrollable: find
        .descendant(of: _sheet(), matching: find.byType(Scrollable))
        .first,
  );
  await settle(tester);
}

Future<void> _pick(WidgetTester tester, String code) async {
  await _reach(tester, code);
  await tapOn(tester, _row(code));
}

bool _above(WidgetTester tester, Finder first, Finder second) =>
    tester.getTopLeft(first).dy < tester.getTopLeft(second).dy;

bool _before(WidgetTester tester, Finder first, Finder second) {
  final one = tester.getTopLeft(first);
  final two = tester.getTopLeft(second);
  return one.dy < two.dy || (one.dy == two.dy && one.dx < two.dx);
}

ImageProvider<Object> _unwrap(ImageProvider<Object> provider) =>
    provider is ResizeImage ? _unwrap(provider.imageProvider) : provider;

void main() {
  for (final product in [Product.seerr, Product.jellyseerr]) {
    group('on ${product.label} ${product.version}', () {
      testWidgets(
        'the title page lists the services of the device country by group',
        (tester) async {
          final wire = recorded('movie_credits', product);
          final au = _region(wire, 'AU');
          await _open(tester, _server(product: product));

          expect(find.text('Where to watch'), findsOneWidget);
          expect(find.text('Country: AU'), findsOneWidget);
          expect(find.text('Stream'), findsOneWidget);
          expect(find.text('Buy'), findsOneWidget);
          expect(find.text('Rent'), findsNothing);
          final stream = _names(au, 'flatrate');
          final buy = _names(au, 'buy');
          expect(stream, isNotEmpty);
          expect(buy, isNotEmpty);
          for (final name in [...stream, ...buy]) {
            expect(_provider(name), findsOneWidget, reason: name);
          }
          for (var i = 1; i < stream.length; i++) {
            expect(
              _before(tester, _provider(stream[i - 1]), _provider(stream[i])),
              isTrue,
            );
          }
          for (var i = 1; i < buy.length; i++) {
            expect(
              _before(tester, _provider(buy[i - 1]), _provider(buy[i])),
              isTrue,
            );
          }
          expect(
            _above(tester, find.text('Stream'), _provider(stream.first)),
            isTrue,
          );
          expect(
            _above(tester, _provider(stream.last), find.text('Buy')),
            isTrue,
          );
          expect(
            _above(tester, find.text('Buy'), _provider(buy.first)),
            isTrue,
          );
          expect(
            _above(tester, find.text('Where to watch'), find.text('Stream')),
            isTrue,
          );
        },
      );

      testWidgets('the section comes after the facts of the title', (
        tester,
      ) async {
        await _open(tester, _server(product: product));

        expect(
          _above(tester, find.text('Synopsis'), find.text('Where to watch')),
          isTrue,
        );
      });

      testWidgets('follows the device country', (tester) async {
        final wire = recorded('movie_credits', product);
        final gb = _region(wire, 'GB');
        final au = _region(wire, 'AU');
        await _open(
          tester,
          _server(product: product),
          locale: const Locale('en', 'GB'),
        );

        expect(find.text('Country: GB'), findsOneWidget);
        expect(find.text('Country: AU'), findsNothing);
        for (final name in _names(gb, 'flatrate')) {
          expect(_provider(name), findsOneWidget);
        }
        final onlyAu = {
          ..._names(au, 'flatrate'),
          ..._names(au, 'buy'),
        }.difference({..._names(gb, 'flatrate'), ..._names(gb, 'buy')});
        expect(onlyAu, isNotEmpty);
        for (final name in onlyAu) {
          expect(find.text(name), findsNothing);
        }
      });

      testWidgets('names the section a listing by country from TMDB', (
        tester,
      ) async {
        await _open(tester, _server(product: product));

        expect(
          find.text(
            'Listed by country. Data from TMDB via Seerr (JustWatch). '
            'Not checked against your subscriptions.',
          ),
          findsOneWidget,
        );
      });

      testWidgets('asks for no more than the title the page already reads', (
        tester,
      ) async {
        final server = _server(product: product);
        await _open(tester, server);

        expect(server.reads('movie/155'), hasLength(1));
        for (final request in server.requests) {
          expect(request.path, isNot(contains('watch')));
          expect(request.path, isNot(contains('provider')));
        }
        expect(server.writes, isEmpty);
      });
    });
  }

  testWidgets('a series lists its services the same way', (tester) async {
    final wire = recorded('tv_credits');
    final au = _region(wire, 'AU');
    final server = FakeSeerr()
      ..set('GET api/v1/auth/me', ok(fixture('auth_me_admin')))
      ..set('GET api/v1/user/1/quota', ok(fixture('quota_used')))
      ..set('GET api/v1/tv/${wire['id']}', json(_tmdbLinks(wire)));
    tester.platformDispatcher.localeTestValue = const Locale('en', 'AU');
    addTearDown(tester.platformDispatcher.clearLocaleTestValue);
    await openSeerr(
      tester,
      server,
      at: 'seerr/titles/series/${wire['id']}',
      size: const Size(400, 6000),
    );

    expect(find.text('Where to watch'), findsOneWidget);
    for (final name in [..._names(au, 'flatrate'), ..._names(au, 'buy')]) {
      expect(_provider(name), findsOneWidget, reason: name);
    }
  });

  group('the country', () {
    testWidgets('that the title is not listed in is said plainly', (
      tester,
    ) async {
      final wire = recorded('movie_credits');
      final code = _absent(wire);
      await _open(tester, _server(), locale: Locale('en', code));

      expect(find.text('No streaming listing for $code'), findsOneWidget);
      expect(find.text('Where to watch'), findsOneWidget);
      expect(_change(), findsOneWidget);
      expect(_inSection(find.byType(OutlinedButton)), findsNothing);
      expect(find.text('Stream'), findsNothing);
      expect(find.text('Buy'), findsNothing);
      expect(find.textContaining('Country:'), findsNothing);
    });

    testWidgets('that the device does not name asks to choose one', (
      tester,
    ) async {
      await _open(tester, _server(), locale: const Locale('en'));

      expect(
        find.text('Choose a country to see where this title is listed.'),
        findsOneWidget,
      );
      expect(_inSection(find.byType(OutlinedButton)), findsNothing);
      expect(_change(), findsOneWidget);
    });

    for (final code in ['419', 'A1', 'AUS', '1', 'a-']) {
      testWidgets(
        'of the device that is not two letters asks to choose, $code',
        (tester) async {
          await _open(
            tester,
            _server(),
            locale: Locale.fromSubtags(languageCode: 'es', countryCode: code),
          );

          expect(
            find.text('Choose a country to see where this title is listed.'),
            findsOneWidget,
          );
          expect(find.textContaining('No streaming listing'), findsNothing);
          expect(find.textContaining('Country:'), findsNothing);
        },
      );
    }

    testWidgets('of the device is read in capitals', (tester) async {
      await _open(
        tester,
        _server(),
        locale: Locale.fromSubtags(languageCode: 'en', countryCode: 'au'),
      );

      expect(find.text('Country: AU'), findsOneWidget);
    });

    testWidgets('picked from a list of only the countries of the title', (
      tester,
    ) async {
      final wire = recorded('movie_credits');
      final scope = _Scope();
      await _open(
        tester,
        _server(),
        locale: Locale('en', _absent(wire)),
        scope: scope,
      );

      await tapOn(tester, _change());

      expect(_sheet(), findsOneWidget);
      expect(find.text('Countries this title is listed in'), findsOneWidget);
      final wanted = _listedCodes(wire)..sort();
      final seen = <String>{};
      final list = find
          .descendant(of: _sheet(), matching: find.byType(Scrollable))
          .first;
      for (var step = 0; step < 100; step++) {
        for (final element
            in find
                .descendant(of: _sheet(), matching: find.byType(Text))
                .evaluate()) {
          final text = (element.widget as Text).data!;
          if (text != 'Countries this title is listed in') seen.add(text);
        }
        await tester.drag(list, const Offset(0, -400));
        await tester.pump();
      }
      expect(seen.toList()..sort(), wanted);
      expect(seen, isNot(contains(_absent(wire))));

      await _pick(tester, 'NZ');

      expect(_sheet(), findsNothing);
      expect(scope.writes, ['NZ']);
      expect(find.text('Country: NZ'), findsOneWidget);
      for (final name in _names(_region(wire, 'NZ'), 'flatrate')) {
        expect(_provider(name), findsOneWidget);
      }
    });

    testWidgets('are listed in the order of their codes', (tester) async {
      final wire = recorded('movie_credits');
      await _open(tester, _server());
      await tapOn(tester, _change());

      final rows = [
        for (final element
            in find
                .descendant(of: _sheet(), matching: find.byType(Text))
                .evaluate())
          if ((element.widget as Text).data case final text?
              when text.length == 2)
            (tester.getTopLeft(find.byWidget(element.widget)).dy, text),
      ]..sort((a, b) => a.$1.compareTo(b.$1));
      final shown = [for (final (_, text) in rows) text];
      expect(shown.length, greaterThan(5));
      expect(shown, (_listedCodes(wire)..sort()).take(shown.length).toList());
    });

    testWidgets('are sorted even when the answer lists them out of order', (
      tester,
    ) async {
      await _open(
        tester,
        _server(
          movie: (wire) => _with(wire, [
            for (final code in ['NZ', 'GB', 'AU', 'US'])
              {
                'iso_3166_1': code,
                'link': 'https://redacted.invalid/$code',
                'flatrate': [_service(1, 1)],
              },
          ]),
        ),
      );
      await tapOn(tester, _change());

      final rows = [
        for (final element
            in find
                .descendant(of: _sheet(), matching: find.byType(Text))
                .evaluate())
          if ((element.widget as Text).data case final text?
              when text.length == 2)
            (tester.getTopLeft(find.byWidget(element.widget)).dy, text),
      ]..sort((a, b) => a.$1.compareTo(b.$1));
      expect([for (final (_, text) in rows) text], ['AU', 'GB', 'NZ', 'US']);
    });

    testWidgets('chosen is remembered for the next title page', (tester) async {
      final scope = _Scope();
      await _open(tester, _server(), scope: scope);
      await tapOn(tester, _change());
      await _pick(tester, 'GB');
      expect(find.text('Country: GB'), findsOneWidget);

      await _open(tester, _server(), scope: scope);

      expect(find.text('Country: GB'), findsOneWidget);
    });

    testWidgets('chosen beats the country of the device', (tester) async {
      await _open(tester, _server(), scope: _Scope(saved: 'NZ'));

      expect(find.text('Country: NZ'), findsOneWidget);
    });

    testWidgets(
      'chosen but not listed here is said, not swapped for the device',
      (tester) async {
        final wire = recorded('movie_credits');
        final absent = _absent(wire);
        await _open(tester, _server(), scope: _Scope(saved: absent));

        expect(find.text('No streaming listing for $absent'), findsOneWidget);
        expect(find.text('Country: AU'), findsNothing);
        expect(find.textContaining('Country:'), findsNothing);
        for (final name in _names(_region(wire, 'AU'), 'flatrate')) {
          expect(find.text(name), findsNothing);
        }
        expect(_change(), findsOneWidget);

        await tapOn(tester, _change());
        await _pick(tester, 'AU');

        expect(find.text('Country: AU'), findsOneWidget);
        expect(find.textContaining('No streaming listing'), findsNothing);
      },
    );

    testWidgets('chosen and the device both not listed names the chosen', (
      tester,
    ) async {
      final wire = recorded('movie_credits');
      final absent = _absent(wire);
      await _open(
        tester,
        _server(),
        locale: const Locale('en', 'ZZ'),
        scope: _Scope(saved: absent),
      );

      expect(find.text('No streaming listing for $absent'), findsOneWidget);
    });

    testWidgets('that is saved and no code is not trusted', (tester) async {
      await _open(tester, _server(), scope: _Scope(saved: 'zz'));

      expect(find.text('Country: AU'), findsOneWidget);
    });

    testWidgets('that is saved and no code is not named either', (
      tester,
    ) async {
      await _open(
        tester,
        _server(),
        locale: const Locale('en', 'ZZ'),
        scope: _Scope(saved: 'not a code'),
      );

      expect(find.text('No streaming listing for ZZ'), findsOneWidget);
      expect(find.textContaining('not a code'), findsNothing);
    });

    testWidgets('still works when the saved choice cannot be read or kept', (
      tester,
    ) async {
      await _open(tester, _server(), scope: _Scope(failing: true));

      expect(find.text('Country: AU'), findsOneWidget);
      await tapOn(tester, _change());
      await _pick(tester, 'NZ');

      expect(find.text('Country: NZ'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('works without a place to keep the choice', (tester) async {
      await _open(tester, _server());
      await tapOn(tester, _change());
      await _pick(tester, 'NZ');

      expect(find.text('Country: NZ'), findsOneWidget);
    });

    testWidgets('chosen while the saved one is still being read wins', (
      tester,
    ) async {
      final gate = Completer<String?>();
      final scope = _Slow(gate.future);
      await _open(tester, _server(), scope: scope);
      await tapOn(tester, _change());
      await _pick(tester, 'GB');
      gate.complete('NZ');
      await settle(tester);

      expect(find.text('Country: GB'), findsOneWidget);
    });

    testWidgets('the sheet marks the country in use', (tester) async {
      final handle = tester.ensureSemantics();
      await _open(tester, _server());
      await tapOn(tester, _change());

      expect(tester.getSemantics(_row('AU')).label, 'AU, chosen');
      expect(tester.getSemantics(_row('NZ')).label, 'NZ');
      bool chosen(String code) =>
          tester.getSemantics(_row(code)).flagsCollection.isSelected ==
          ui.Tristate.isTrue;
      expect(chosen('AU'), isTrue);
      expect(chosen('NZ'), isFalse);
      expect(
        find.descendant(of: _row('AU'), matching: find.byIcon(Icons.check)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: _row('NZ'), matching: find.byIcon(Icons.check)),
        findsNothing,
      );
      handle.dispose();
    });
  });

  group('a region with one group only', () {
    testWidgets('shows that group and no heading for the other', (
      tester,
    ) async {
      await _open(
        tester,
        _server(
          movie: (wire) => _with(wire, [
            {
              'iso_3166_1': 'AU',
              'link': 'https://redacted.invalid/1',
              'buy': [_service(1, 1), _service(2, 2)],
            },
          ]),
        ),
      );
      expect(find.text('Buy'), findsOneWidget);
      expect(find.text('Stream'), findsNothing);
      expect(find.text('Service 1'), findsOneWidget);

      await _open(
        tester,
        _server(
          movie: (wire) => _with(wire, [
            {
              'iso_3166_1': 'AU',
              'link': 'https://redacted.invalid/1',
              'flatrate': [_service(3, 1)],
              'buy': <Object?>[],
            },
          ]),
        ),
      );
      expect(find.text('Stream'), findsOneWidget);
      expect(find.text('Buy'), findsNothing);
      expect(find.text('Service 3'), findsOneWidget);
    });
  });

  group('is not drawn', () {
    for (final (label, change) in <(String, _Wire Function(_Wire))>[
      ('with no field', (wire) => {...wire}..remove('watchProviders')),
      ('with a null field', (wire) => {...wire, 'watchProviders': null}),
      (
        'with an empty list',
        (wire) => {...wire, 'watchProviders': <Object?>[]},
      ),
      (
        'with regions that list nothing',
        (wire) => _with(wire, [
          {
            'iso_3166_1': 'AU',
            'link': 'https://redacted.invalid/1',
            'buy': <Object?>[],
            'flatrate': <Object?>[],
          },
        ]),
      ),
      (
        'with a field that is no list',
        (wire) => {...wire, 'watchProviders': 7},
      ),
    ]) {
      testWidgets(label, (tester) async {
        await _open(tester, _server(movie: change));

        expect(find.text('Where to watch'), findsNothing);
        expect(_change(), findsNothing);
        expect(find.textContaining('No streaming listing'), findsNothing);
        expect(find.textContaining('Choose a country'), findsNothing);
        expect(find.textContaining('TMDB'), findsNothing);
        expect(_section(), findsOneWidget);
        expect(tester.getSize(_section()).height, 0);
      });
    }

    testWidgets('on the older answer, which does not carry it', (tester) async {
      final server = FakeSeerr(product: Product.overseerr)
        ..set(
          'GET api/v1/auth/me',
          ok(fixture('auth_me_admin', Product.overseerr)),
        )
        ..set(
          'GET api/v1/movie/10331',
          ok(fixture('movie_requested', Product.overseerr)),
        );
      tester.platformDispatcher.localeTestValue = const Locale('en', 'AU');
      addTearDown(tester.platformDispatcher.clearLocaleTestValue);
      await openSeerr(tester, server, at: 'seerr/titles/movie/10331');

      expect(find.text('Where to watch'), findsNothing);
      expect(_change(), findsNothing);
    });
  });

  group('the page around it', () {
    testWidgets('shows nothing of it while the title is being read', (
      tester,
    ) async {
      final server = _server() as HeldServer;
      server.held['GET api/v1/movie/155'] = Completer<void>();
      tester.platformDispatcher.localeTestValue = const Locale('en', 'AU');
      addTearDown(tester.platformDispatcher.clearLocaleTestValue);
      try {
        await openSeerr(
          tester,
          server,
          at: _movie,
          size: const Size(400, 6000),
        );
      } on FlutterError {
        await tester.pump();
      }

      expect(find.text('Where to watch'), findsNothing);
      expect(_change(), findsNothing);

      server.held['GET api/v1/movie/155']!.complete();
      await settle(tester);

      expect(find.text('Where to watch'), findsOneWidget);
    });

    testWidgets('shows nothing of it when the title cannot be read', (
      tester,
    ) async {
      await _open(tester, _server(answer: answered(500, '{"message":"x"}')));

      expect(find.text('Where to watch'), findsNothing);
      expect(_change(), findsNothing);
      expect(_inSection(find.byType(OutlinedButton)), findsNothing);
    });

    testWidgets('keeps the last listing when a read fails, and says so', (
      tester,
    ) async {
      final wire = recorded('movie_credits');
      final server = _server();
      await _open(tester, server);
      final name = _names(_region(wire, 'AU'), 'flatrate').first;
      expect(_provider(name), findsOneWidget);
      server.set('GET api/v1/movie/155', answered(500, '{"message":"x"}'));

      await tapOn(tester, find.byTooltip('Refresh'));

      expect(find.byType(StaleNotice), findsOneWidget);
      expect(find.text('Where to watch'), findsOneWidget);
      expect(_provider(name), findsOneWidget);
      expect(_change(), findsOneWidget);
    });

    testWidgets('is read again by refresh and follows the new answer', (
      tester,
    ) async {
      final wire = recorded('movie_credits');
      final server = _server();
      await _open(tester, server);
      final au = _region(wire, 'AU');
      final gone = _names(au, 'flatrate').first;
      expect(_provider(gone), findsOneWidget);
      expect(server.reads('movie/155'), hasLength(1));
      server.set(
        'GET api/v1/movie/155',
        json(
          _with(wire, [
            {
              'iso_3166_1': 'AU',
              'link': 'https://redacted.invalid/1',
              'flatrate': [_service(7, 1)],
            },
          ]),
        ),
      );

      await tapOn(tester, find.byTooltip('Refresh'));

      expect(server.reads('movie/155'), hasLength(2));
      expect(_provider(gone), findsNothing);
      expect(_provider('Service 7'), findsOneWidget);
      expect(find.text('Buy'), findsNothing);
    });

    testWidgets('goes when a refresh brings no listing', (tester) async {
      final wire = recorded('movie_credits');
      final server = _server();
      await _open(tester, server);
      server.set(
        'GET api/v1/movie/155',
        json({...wire}..remove('watchProviders')),
      );

      await tapOn(tester, find.byTooltip('Refresh'));

      expect(find.text('Where to watch'), findsNothing);
    });
  });

  group('a service', () {
    testWidgets('asks first and then opens the TMDB listing outside the app', (
      tester,
    ) async {
      final browser = _browser();
      final wire = recorded('movie_credits');
      final au = _region(wire, 'AU');
      final name = _names(au, 'buy').first;
      await _open(tester, _server());

      await tapOn(tester, _provider(name));
      expect(find.text('Open TMDB?'), findsOneWidget);
      expect(
        find.text('TMDB listing for AU on www.themoviedb.org'),
        findsOneWidget,
      );
      expect(browser.opened, isEmpty);

      await tapOn(tester, find.text('Cancel'));
      expect(browser.opened, isEmpty);

      await tapOn(tester, _provider(name));
      await tapOn(tester, find.widgetWithText(FilledButton, 'Open'));

      expect(browser.opened, [
        (_link('AU'), PreferredLaunchMode.externalApplication),
      ]);
    });

    testWidgets('opens the listing of the country in view', (tester) async {
      final browser = _browser();
      final wire = recorded('movie_credits');
      final gb = _region(wire, 'GB');
      await _open(tester, _server(), locale: const Locale('en', 'GB'));

      await tapOn(tester, _provider(_names(gb, 'flatrate').first));
      await tapOn(tester, find.widgetWithText(FilledButton, 'Open'));

      expect(browser.opened.single.$1, _link('GB'));
    });

    testWidgets('on the apex host names that host in the question', (
      tester,
    ) async {
      final browser = _browser();
      await _open(
        tester,
        _server(
          movie: (wire) => _with(wire, [
            {
              'iso_3166_1': 'AU',
              'link': 'https://themoviedb.org/movie/155/watch',
              'flatrate': [_service(1, 1)],
            },
          ]),
        ),
      );

      await tapOn(tester, _provider('Service 1'));
      expect(
        find.text('TMDB listing for AU on themoviedb.org'),
        findsOneWidget,
      );
      await tapOn(tester, find.widgetWithText(FilledButton, 'Open'));
      expect(
        browser.opened.single.$1,
        'https://themoviedb.org/movie/155/watch',
      );
    });

    testWidgets('without an https link is shown but cannot be opened', (
      tester,
    ) async {
      await _open(
        tester,
        _server(
          movie: (wire) => _with(wire, [
            {
              'iso_3166_1': 'AU',
              'link': 'http://redacted.invalid/1',
              'flatrate': [_service(1, 1)],
            },
          ]),
        ),
      );

      expect(find.text('Service 1'), findsOneWidget);
      expect(_inSection(find.byType(OutlinedButton)), findsNothing);
    });

    for (final link in [
      'https://evil.example/movie/1',
      'https://themoviedb.org.evil.example/movie/1',
      'https://evilthemoviedb.org/movie/1',
      'https://www.themoviedb.org@evil.example/movie/1',
      'https://user:pass@www.themoviedb.org/movie/1',
      'https://www.themoviedb.org:8443/movie/1',
    ]) {
      testWidgets('with a link off TMDB is shown but cannot be opened, $link', (
        tester,
      ) async {
        final browser = _browser();
        await _open(
          tester,
          _server(
            movie: (wire) => _with(wire, [
              {
                'iso_3166_1': 'AU',
                'link': link,
                'flatrate': [_service(1, 1)],
              },
            ]),
          ),
        );

        expect(find.text('Service 1'), findsOneWidget);
        expect(_inSection(find.byType(OutlinedButton)), findsNothing);
        expect(browser.opened, isEmpty);
      });
    }

    testWidgets('is named for the screen reader with where it goes', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final wire = recorded('movie_credits');
      final name = _names(_region(wire, 'AU'), 'flatrate').first;
      await _open(tester, _server());

      final node = tester.getSemantics(_provider(name));
      expect(node.label, contains(name));
      expect(node.hint, 'Opens the TMDB listing for AU');
      expect(node.getSemanticsData().hasAction(ui.SemanticsAction.tap), isTrue);
      final headers = <String>[];
      void collect(SemanticsNode node) {
        if (node.getSemanticsData().flagsCollection.isHeader) {
          headers.add(node.label);
        }
        node.visitChildren((child) {
          collect(child);
          return true;
        });
      }

      collect(tester.getSemantics(find.byType(Scaffold).first));
      expect(headers, contains('Where to watch'));
      expect(headers, contains('Stream'));
      expect(headers, contains('Buy'));
      expect(find.bySemanticsLabel('Stream'), findsWidgets);
      expect(find.bySemanticsLabel('Buy'), findsWidgets);
      expect(
        tester.getSemantics(find.text('Country: AU')).label,
        contains('Country: AU'),
      );
      handle.dispose();
    });
  });

  group('the groups', () {
    testWidgets('are labelled for the screen reader around their services', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final wire = recorded('movie_credits');
      final au = _region(wire, 'AU');
      await _open(tester, _server());

      String? groupOf(String name) {
        SemanticsNode? node = tester.getSemantics(_provider(name)).parent;
        while (node != null) {
          if (!node.getSemanticsData().flagsCollection.isHeader &&
              (node.label == 'Stream' || node.label == 'Buy')) {
            return node.label;
          }
          node = node.parent;
        }
        return null;
      }

      for (final name in _names(au, 'flatrate')) {
        expect(groupOf(name), 'Stream', reason: name);
      }
      for (final name in _names(au, 'buy')) {
        expect(groupOf(name), 'Buy', reason: name);
      }
      handle.dispose();
    });
  });

  group('the logos', () {
    testWidgets('are asked of the artwork loader and shown beside the names', (
      tester,
    ) async {
      final wire = recorded('movie_credits');
      final au = _region(wire, 'AU');
      final loader = RecordingArtwork(on: true);
      await _open(tester, _server(), artwork: loader);

      final shown = [..._group(au, 'flatrate'), ..._group(au, 'buy')];
      final images = _inSection(find.byType(Image));
      expect(images, findsNWidgets(shown.length));
      final asked = [
        for (final image in loader.asked)
          '${image.remoteUrl?.path ?? image.instancePath}',
      ];
      for (final entry in shown) {
        expect(
          asked.where((path) => path.endsWith('/t/p/w92${entry['logoPath']}')),
          isNotEmpty,
          reason: '${entry['name']}',
        );
      }
      for (final element in images.evaluate()) {
        final image = element.widget as Image;
        expect(image.image, isA<ResizeImage>());
        expect((image.image as ResizeImage).width, 96);
        expect(_unwrap(image.image), isA<MemoryImage>());
        expect(tester.getSize(find.byWidget(image)), const Size(32, 32));
      }
      for (final entry in shown) {
        expect(find.text('${entry['name']}'), findsWidgets);
      }
    });

    testWidgets('are decoration: the screen reader gets the names only', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final wire = recorded('movie_credits');
      final name = _names(_region(wire, 'AU'), 'flatrate').first;
      await _open(tester, _server(), artwork: RecordingArtwork(on: true));

      expect(_inSection(find.byType(Image)), findsWidgets);
      bool isImage(SemanticsNode node) =>
          node.getSemanticsData().flagsCollection.isImage;
      final root = tester.getSemantics(_provider(name));
      var found = false;
      void walk(SemanticsNode node) {
        if (isImage(node)) found = true;
        node.visitChildren((child) {
          walk(child);
          return true;
        });
      }

      walk(root);
      expect(found, isFalse);
      handle.dispose();
    });

    testWidgets('are not shown, asked for or fetched with artwork off', (
      tester,
    ) async {
      final counter = _CountingHttp();
      final previous = HttpOverrides.current;
      HttpOverrides.global = counter;
      addTearDown(() => HttpOverrides.global = previous);
      final wire = recorded('movie_credits');
      final au = _region(wire, 'AU');
      final loader = RecordingArtwork(on: false);
      await _open(
        tester,
        _server(),
        artwork: loader,
        wrap: (child) => ThirdPartyArtworkScope(allowed: false, child: child),
      );

      expect(_inSection(find.byType(Image)), findsNothing);
      expect(_inSection(find.byType(RawImage)), findsNothing);
      expect(_inSection(find.byType(ClipRRect)), findsNothing);
      expect(_inSection(find.byType(Icon)), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (widget) => widget is Image && _unwrap(widget.image) is NetworkImage,
          skipOffstage: false,
        ),
        findsNothing,
      );
      expect(counter.clients, 0);
      for (final name in [..._names(au, 'flatrate'), ..._names(au, 'buy')]) {
        expect(_provider(name), findsOneWidget);
      }
    });

    testWidgets('go once the setting is turned off', (tester) async {
      final allowed = ValueNotifier(true);
      addTearDown(allowed.dispose);
      final loader = _Switch();
      await _open(
        tester,
        _server(),
        artwork: loader,
        wrap: (child) => ValueListenableBuilder(
          valueListenable: allowed,
          child: child,
          builder: (context, value, child) =>
              ThirdPartyArtworkScope(allowed: value, child: child!),
        ),
      );
      expect(_inSection(find.byType(Image)), findsWidgets);

      loader.on = false;
      allowed.value = false;
      await settle(tester);

      expect(_inSection(find.byType(Image)), findsNothing);
    });

    testWidgets('that fail to load leave the name and no broken box', (
      tester,
    ) async {
      final wire = recorded('movie_credits');
      final name = _names(_region(wire, 'AU'), 'flatrate').first;
      await _open(tester, _server(), artwork: _Broken());
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await settle(tester);

      expect(_inSection(find.byType(RawImage)), findsNothing);
      expect(_provider(name), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('every tappable is 48 dp', () {
    for (final artwork in [false, true]) {
      for (final scale in [1.0, 2.0, 3.0]) {
        testWidgets('with artwork $artwork at text $scale', (tester) async {
          final wire = recorded('movie_credits');
          final au = _region(wire, 'AU');
          await _open(
            tester,
            _server(),
            artwork: RecordingArtwork(on: artwork),
            size: const Size(320, 30000),
            textScale: scale,
          );

          for (final name in [
            ..._names(au, 'flatrate'),
            ..._names(au, 'buy'),
          ]) {
            final size = tester.getSize(_provider(name));
            expect(size.height, greaterThanOrEqualTo(48), reason: name);
            expect(size.width, greaterThanOrEqualTo(48), reason: name);
          }
          final change = tester.getSize(_change());
          expect(change.height, greaterThanOrEqualTo(48));
          expect(change.width, greaterThanOrEqualTo(48));

          await tapOn(tester, _change());
          for (final code in (_listedCodes(wire)..sort()).take(6)) {
            expect(
              tester.getSize(_row(code)).height,
              greaterThanOrEqualTo(48),
              reason: code,
            );
          }
        });
      }
    }

    for (final scale in [1.0, 3.0]) {
      testWidgets('by their own size when the theme shrinks every target, '
          'text $scale', (tester) async {
        final wire = recorded('movie_credits');
        final au = _region(wire, 'AU');
        await _open(
          tester,
          _server(),
          size: const Size(320, 30000),
          textScale: scale,
          wrap: (child) => Builder(
            builder: (context) => Theme(
              data: Theme.of(context).copyWith(
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                visualDensity: const VisualDensity(),
                outlinedButtonTheme: OutlinedButtonThemeData(
                  style: OutlinedButton.styleFrom(
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
                textButtonTheme: TextButtonThemeData(
                  style: TextButton.styleFrom(
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
              ),
              child: child,
            ),
          ),
        );

        for (final name in [..._names(au, 'flatrate'), ..._names(au, 'buy')]) {
          final size = tester.getSize(_provider(name));
          expect(size.height, greaterThanOrEqualTo(48), reason: name);
          expect(size.width, greaterThanOrEqualTo(48), reason: name);
        }
        final change = tester.getSize(_change());
        expect(change.height, greaterThanOrEqualTo(48));
        expect(change.width, greaterThanOrEqualTo(48));

        await tapOn(tester, _change());
        for (final code in (_listedCodes(wire)..sort()).take(6)) {
          expect(
            tester.getSize(_row(code)).height,
            greaterThanOrEqualTo(48),
            reason: code,
          );
        }
      });
    }

    testWidgets('and the empty section offers a 48 dp change button', (
      tester,
    ) async {
      final wire = recorded('movie_credits');
      await _open(
        tester,
        _server(),
        locale: Locale('en', _absent(wire)),
        size: const Size(320, 30000),
        textScale: 3,
      );

      final size = tester.getSize(_change());
      expect(size.height, greaterThanOrEqualTo(48));
      expect(size.width, greaterThanOrEqualTo(48));
    });
  });

  group('on a narrow screen with large text', () {
    for (final (brightness, trueBlack, mode) in [
      (Brightness.light, false, 'light'),
      (Brightness.dark, false, 'dark'),
      (Brightness.dark, true, 'true black'),
    ]) {
      for (final scale in [for (var i = 0; i <= 8; i++) 1.0 + i * 0.25]) {
        testWidgets('every line fits at 320 dp, text $scale, $mode', (
          tester,
        ) async {
          final wire = recorded('movie_credits');
          final au = _region(wire, 'AU');
          await _open(
            tester,
            _server(),
            artwork: RecordingArtwork(on: true),
            size: const Size(320, 30000),
            textScale: scale,
            brightness: brightness,
            trueBlack: trueBlack,
          );

          final page = tester.element(find.byType(Scaffold).first);
          final surface = Theme.of(page).colorScheme.surface;
          if (brightness == Brightness.dark) {
            expect(surface.computeLuminance(), lessThan(0.05));
          }
          if (trueBlack) expect(surface, const Color(0xFF000000));
          expect(tester.takeException(), isNull);
          for (final text in [
            'Where to watch',
            'Country: AU',
            'Stream',
            'Buy',
            'Change country',
            ..._names(au, 'flatrate'),
            ..._names(au, 'buy'),
          ]) {
            expectTextFits(find.text(text));
          }
          expectTextFits(
            find.textContaining('Listed by country. Data from TMDB'),
          );
          for (final name in [
            ..._names(au, 'flatrate'),
            ..._names(au, 'buy'),
          ]) {
            expect(
              tester.getRect(_provider(name)).right,
              lessThanOrEqualTo(320),
            );
            expect(
              tester.getRect(_provider(name)).left,
              greaterThanOrEqualTo(0),
            );
          }
          expect(
            tester.getTopLeft(find.text('Buy')).dy,
            greaterThan(
              tester.getBottomLeft(_provider(_names(au, 'flatrate').last)).dy,
            ),
          );
          if (scale == 1.0 || scale == 2.0 || scale == 3.0) {
            await expectAccessibleThroughout(tester, bothThemes: false);
          }
        });
      }
    }

    testWidgets('the sheet of countries fits at 300% text', (tester) async {
      await _open(
        tester,
        _server(),
        size: const Size(320, 30000),
        textScale: 3,
      );
      await tapOn(tester, _change());

      expect(tester.takeException(), isNull);
      expectTextFits(
        find.descendant(of: _sheet(), matching: find.byType(Text)),
      );
      expect(find.text('Countries this title is listed in'), findsOneWidget);
    });

    testWidgets('the message of a country without a listing fits', (
      tester,
    ) async {
      final wire = recorded('movie_credits');
      final code = _absent(wire);
      await _open(
        tester,
        _server(),
        locale: Locale('en', code),
        size: const Size(320, 30000),
        textScale: 3,
      );

      expectTextFits(find.text('No streaming listing for $code'));
      expectTextFits(find.text('Change country'));
      await expectAccessibleThroughout(tester, bothThemes: false);
    });
  });
}

class _Slow implements WatchRegionScope {
  _Slow(this.pending);

  final Future<String?> pending;

  @override
  Future<String?> read() => pending;

  @override
  Future<void> save(String region) async {}
}

class _Switch implements ArtworkLoader {
  bool on = true;

  @override
  ImageProvider<Object>? image(MediaImage image) =>
      on ? RecordingArtwork(on: true).image(image) : null;
}

class _Broken implements ArtworkLoader {
  @override
  ImageProvider<Object>? image(MediaImage image) => const _Failing();
}

class _Failing extends ImageProvider<_Failing> {
  const _Failing();

  @override
  Future<_Failing> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(_Failing key, ImageDecoderCallback decode) =>
      _Failed();
}

class _Failed extends ImageStreamCompleter {
  @override
  void addListener(ImageStreamListener listener) {
    super.addListener(listener);
    listener.onError?.call(StateError('broken'), StackTrace.empty);
  }
}
