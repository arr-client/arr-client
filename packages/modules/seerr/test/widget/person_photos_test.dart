import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seerr/src/screens/person_photo.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';
import 'support.dart';

const _movie = 'seerr/titles/movie/155';

class _Tagged extends ImageProvider<_Tagged> {
  const _Tagged(this.tag);

  final String tag;

  @override
  Future<_Tagged> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(_Tagged key, ImageDecoderCallback decode) =>
      OneFrameImageStreamCompleter(Completer<ImageInfo>().future);

  @override
  bool operator ==(Object other) => other is _Tagged && other.tag == tag;

  @override
  int get hashCode => tag.hashCode;
}

class _Broken extends ImageProvider<_Broken> {
  const _Broken();

  @override
  Future<_Broken> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(_Broken key, ImageDecoderCallback decode) =>
      _Failed();
}

class _Failed extends ImageStreamCompleter {
  @override
  void addListener(ImageStreamListener listener) {
    super.addListener(listener);
    listener.onError?.call(StateError('broken'), StackTrace.empty);
  }
}

class _Loader implements ArtworkLoader {
  _Loader({this.allowed = true, this.fails = false});

  bool allowed;

  bool fails;

  final asked = <MediaImage>[];

  List<MediaImage> get headshots => [
    for (final image in asked)
      if (image.type == MediaImageType.headshot) image,
  ];

  @override
  ImageProvider<Object>? image(MediaImage image) {
    if (!allowed) return null;
    asked.add(image);
    if (fails) return const _Broken();
    return _Tagged('${image.remoteUrl ?? image.instancePath}');
  }
}

typedef _Map = Map<String, Object?>;

_Map _object(Object? value) => value! as _Map;

List<_Map> _maps(Object? value) => [
  for (final entry in value! as List<Object?>) _object(entry),
];

_Map _shorter(_Map credits, int count) => {
  ...credits,
  'cast': _maps(credits['cast']).take(count).toList(),
  'crew': _maps(credits['crew']).take(count).toList(),
};

_Map _fewer(_Map film, int count) {
  final credits = _object(film['credits']);
  return {
    ...film,
    'credits': {
      ...credits,
      'cast': _maps(credits['cast']).take(count).toList(),
    },
  };
}

FakeSeerr _server(
  Product product, {
  _Map Function(_Map)? film,
  _Map Function(_Map)? person,
  String? settings,
  int? shorten,
}) {
  final movie = recorded('movie_credits', product);
  final series = recorded(
    product == Product.seerr ? 'tv_credits' : 'tv',
    product,
  );
  return FakeSeerr(product: product)
    ..set('GET api/v1/auth/me', ok(fixture('auth_me_admin', product)))
    ..set('GET api/v1/user/1/quota', ok(fixture('quota_used', product)))
    ..set(
      'GET api/v1/settings/public',
      ok(
        fixture(
          settings ??
              (product == Product.seerr
                  ? 'settings_public'
                  : 'settings_public_hiding'),
          product,
        ),
      ),
    )
    ..set('GET api/v1/movie/155', json(film == null ? movie : film(movie)))
    ..set('GET api/v1/tv/${series['id']}', json(series))
    ..set('GET api/v1/movie/155/similar', ok(fixture('similar_movie', product)))
    ..set(
      'GET api/v1/person/525',
      json(
        person == null
            ? recorded('person', product)
            : person(recorded('person', product)),
      ),
    )
    ..set(
      'GET api/v1/person/525/combined_credits',
      shorten == null
          ? ok(fixture('person_credits', product))
          : json(_shorter(recorded('person_credits', product), shorten)),
    );
}

String _tmdb(String size, Object? path) =>
    'https://image.tmdb.org/t/p/$size$path';

List<_Map> _cast(_Map film) =>
    _maps(_object(film['credits'])['cast']).take(40).toList();

_Map _director(_Map film) =>
    _maps(_object(film['credits'])['crew'])
        .firstWhere((member) => member['job'] == 'Director');

List<_Map> _distinct(_Map film) {
  final cast = _cast(film);
  final director = _director(film)['name'];
  return [
    for (final member in cast)
      if (member['profilePath'] is String &&
          member['name'] != director &&
          cast.where((other) => other['name'] == member['name']).length == 1)
        member,
  ];
}

Finder _tile(String name) =>
    find.ancestor(of: find.text(name), matching: find.byType(InkWell)).first;

Finder _button(String name) => find.widgetWithText(TextButton, name);

Finder _imageIn(Finder within) =>
    find.descendant(of: within, matching: find.byType(Image));

Finder _personIn(Finder within) =>
    find.descendant(of: within, matching: find.byIcon(Icons.person_outline));

Finder get _circles => find.byType(ClipOval);

String? _tagOf(WidgetTester tester, Finder image) {
  final provider = tester.widget<Image>(image).image;
  if (provider is ResizeImage && provider.imageProvider is _Tagged) {
    return (provider.imageProvider as _Tagged).tag;
  }
  return null;
}

Future<GoRouter> _open(
  WidgetTester tester,
  FakeSeerr server, {
  required ArtworkLoader artwork,
  String at = _movie,
  Size size = const Size(400, 9000),
  double textScale = 1,
  Brightness brightness = Brightness.light,
  bool trueBlack = false,
  Widget Function(Widget child)? wrap,
}) async {
  final router = await openSeerr(
    tester,
    server,
    at: at,
    size: size,
    textScale: textScale,
    brightness: brightness,
    trueBlack: trueBlack,
    artwork: artwork,
    wrap: wrap ?? (child) => child,
  );
  return router;
}

Future<void> _openCast(WidgetTester tester) async {
  for (var step = 0; find.text('Cast').evaluate().isEmpty; step++) {
    expect(step, lessThan(100));
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -200));
    await tester.pump();
  }
  await tester.ensureVisible(find.text('Cast'));
  await settle(tester);
}

void main() {
  for (final product in [Product.seerr, Product.jellyseerr]) {
    group('on ${product.label} ${product.version}', () {
      testWidgets('every cast member shows their own photo', (tester) async {
        final server = _server(product);
        final loader = _Loader();
        await _open(tester, server, artwork: loader);
        await _openCast(tester);

        final film = recorded('movie_credits', product);
        final people = _distinct(film);
        expect(people.length, greaterThan(5));
        final at = tester.getCenter(_tile(people.first['name']! as String));
        for (final member in people) {
          for (
            var step = 0;
            step < 60 &&
                find.text(member['name']! as String).evaluate().isEmpty;
            step++
          ) {
            await tester.dragFrom(at, const Offset(-300, 0));
            await tester.pump();
          }
          final image = _imageIn(_tile(member['name']! as String));
          expect(image, findsOneWidget);
          expect(
            _tagOf(tester, image),
            _tmdb('w185', member['profilePath']),
            reason: '${member['name']}',
          );
        }
      });

      testWidgets('the director shows their own photo', (tester) async {
        await _open(tester, _server(product), artwork: _Loader());

        final director = _director(recorded('movie_credits', product));
        final image = _imageIn(_button(director['name']! as String));
        expect(image, findsOneWidget);
        expect(_tagOf(tester, image), _tmdb('w185', director['profilePath']));
      });

      testWidgets('the creators of a series show their own photos', (
        tester,
      ) async {
        final series = recorded(
          product == Product.seerr ? 'tv_credits' : 'tv',
          product,
        );
        await _open(
          tester,
          _server(product),
          artwork: _Loader(),
          at: 'seerr/titles/series/${series['id']}',
        );

        final creators = _maps(series['createdBy']);
        expect(creators, isNotEmpty);
        for (final creator in creators) {
          final image = _imageIn(_button(creator['name']! as String));
          expect(image, findsOneWidget);
          expect(_tagOf(tester, image), _tmdb('w185', creator['profile_path']));
        }
      });

      testWidgets('the person page shows their portrait', (tester) async {
        final server = _server(product);
        await _open(tester, server, artwork: _Loader(), at: 'seerr/people/525');

        final portrait = _imageIn(find.byType(PersonPortrait));
        expect(portrait, findsOneWidget);
        expect(
          _tagOf(tester, portrait),
          _tmdb('h632', recorded('person', product)['profilePath']),
        );
        final size = tester.getSize(find.byType(PersonPortrait));
        expect(
          size,
          const Size(personPortraitWidth, personPortraitWidth * 1.5),
        );
      });

      testWidgets('a cast member without a path shows the icon and does not '
          'borrow a neighbour photo', (tester) async {
        final server = _server(
          product,
          film: (film) {
            final credits = _object(film['credits']);
            final cast = _maps(credits['cast']);
            cast[1].remove('profilePath');
            return {
              ...film,
              'credits': {...credits, 'cast': cast},
            };
          },
        );
        await _open(tester, server, artwork: _Loader());
        await _openCast(tester);

        final cast = _cast(recorded('movie_credits', product));
        final bare = _tile(cast[1]['name']! as String);
        expect(_imageIn(bare), findsNothing);
        expect(_personIn(bare), findsOneWidget);
        for (final index in [0, 2]) {
          final member = cast[index];
          if (member['profilePath'] is! String) continue;
          final tile = _tile(member['name']! as String);
          expect(
            _tagOf(tester, _imageIn(tile)),
            _tmdb('w185', member['profilePath']),
          );
        }
      });

      testWidgets('a person page without a path shows the icon', (
        tester,
      ) async {
        final server = _server(
          product,
          person: (person) => {...person}..remove('profilePath'),
        );
        final loader = _Loader();
        await _open(tester, server, artwork: loader, at: 'seerr/people/525');

        expect(_imageIn(find.byType(PersonPortrait)), findsNothing);
        expect(_personIn(find.byType(PersonPortrait)), findsOneWidget);
        expect(
          loader.headshots.where(
            (image) => '${image.remoteUrl}'.contains('h632'),
          ),
          isEmpty,
        );
      });

      testWidgets('a path that is not a picture path is not asked for', (
        tester,
      ) async {
        final server = _server(
          product,
          person: (person) => {...person, 'profilePath': '../../etc/passwd'},
        );
        final loader = _Loader();
        await _open(tester, server, artwork: loader, at: 'seerr/people/525');

        expect(_imageIn(find.byType(PersonPortrait)), findsNothing);
        expect(_personIn(find.byType(PersonPortrait)), findsOneWidget);
        expect(loader.headshots, isEmpty);
      });

      testWidgets('pictures that fail show the icon, never a broken box', (
        tester,
      ) async {
        await _open(tester, _server(product), artwork: _Loader(fails: true));
        await _openCast(tester);
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)),
        );
        await settle(tester);

        final member = _distinct(recorded('movie_credits', product)).first;
        expect(find.byType(RawImage), findsNothing);
        expect(_personIn(_tile(member['name']! as String)), findsOneWidget);
        final director = _director(recorded('movie_credits', product));
        expect(_personIn(_button(director['name']! as String)), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('with artwork off no picture is asked for and icons show', (
        tester,
      ) async {
        final server = _server(product);
        final loader = _Loader(allowed: false);
        await _open(
          tester,
          server,
          artwork: loader,
          wrap: (child) => ThirdPartyArtworkScope(allowed: false, child: child),
        );
        await _openCast(tester);

        final film = recorded('movie_credits', product);
        final member = _distinct(film).first;
        expect(loader.asked, isEmpty);
        expect(_circles, findsWidgets);
        expect(_imageIn(_circles), findsNothing);
        expect(_personIn(_tile(member['name']! as String)), findsOneWidget);
        expect(
          _personIn(_button(_director(film)['name']! as String)),
          findsOneWidget,
        );
        for (final request in server.requests) {
          expect(request.path, isNot(contains('imageproxy')));
          expect(request.path, isNot(contains('image.tmdb.org')));
        }
      });

      testWidgets('the person page asks for no picture with artwork off', (
        tester,
      ) async {
        final loader = _Loader(allowed: false);
        await _open(
          tester,
          _server(product),
          artwork: loader,
          at: 'seerr/people/525',
          wrap: (child) => ThirdPartyArtworkScope(allowed: false, child: child),
        );

        expect(loader.asked, isEmpty);
        expect(_personIn(find.byType(PersonPortrait)), findsOneWidget);
      });

      testWidgets('photos go once the setting is turned off', (tester) async {
        final loader = _Loader();
        final allowed = ValueNotifier(true);
        addTearDown(allowed.dispose);
        await _open(
          tester,
          _server(product),
          artwork: loader,
          wrap: (child) => ValueListenableBuilder(
            valueListenable: allowed,
            child: child,
            builder: (context, value, child) =>
                ThirdPartyArtworkScope(allowed: value, child: child!),
          ),
        );
        await _openCast(tester);
        final member = _distinct(recorded('movie_credits', product)).first;
        final tile = _tile(member['name']! as String);
        expect(_imageIn(tile), findsOneWidget);

        loader.allowed = false;
        allowed.value = false;
        await settle(tester);

        expect(_imageIn(_circles), findsNothing);
        expect(_personIn(tile), findsOneWidget);
      });

      testWidgets('asks for no more than the page already made', (
        tester,
      ) async {
        final server = _server(product);
        await _open(tester, server, artwork: _Loader());
        await _openCast(tester);

        expect(server.reads('movie/155'), hasLength(1));
        expect(server.reads('movie/155/similar'), hasLength(1));
        expect(server.reads('person/525'), isEmpty);
        expect(server.writes, isEmpty);
        for (final request in server.requests) {
          expect(request.path, startsWith('api/v1/'));
        }

        final bare = _server(
          product,
          film: (film) {
            final credits = _object(film['credits']);
            return {
              ...film,
              'credits': {
                ...credits,
                'cast': [
                  for (final member in _maps(credits['cast']))
                    {...member}..remove('profilePath'),
                ],
                'crew': [
                  for (final member in _maps(credits['crew']))
                    {...member}..remove('profilePath'),
                ],
              },
            };
          },
        );
        await _open(tester, bare, artwork: _Loader());
        await _openCast(tester);
        expect(
          [for (final request in server.requests) request.path],
          [for (final request in bare.requests) request.path],
        );

        final page = _server(product);
        await _open(tester, page, artwork: _Loader(), at: 'seerr/people/525');
        expect(page.reads('person/525'), hasLength(1));
        expect(page.reads('person/525/combined_credits'), hasLength(1));
        expect(page.writes, isEmpty);
      });
    });
  }

  testWidgets('the photos follow the instance picture cache when it is on', (
    tester,
  ) async {
    final server = _server(
      Product.jellyseerr,
      settings: 'settings_public_4k_cached',
    );
    final loader = _Loader();
    await _open(tester, server, artwork: loader);
    await _openCast(tester);

    final film = recorded('movie_credits', Product.jellyseerr);
    final member = _distinct(film).first;
    final image = _imageIn(_tile(member['name']! as String));
    expect(
      _tagOf(tester, image),
      'imageproxy/tmdb/t/p/w185${member['profilePath']}',
    );
    expect(loader.headshots.every((image) => image.remoteUrl == null), isTrue);
  });

  testWidgets('the cast is asked for as the rail scrolls, 40 at most', (
    tester,
  ) async {
    final loader = _Loader();
    final film = recorded('movie_credits');
    final cast = _cast(film);
    expect(cast, hasLength(40));
    await _open(
      tester,
      _server(Product.seerr),
      artwork: loader,
      size: const Size(400, 2000),
    );
    await _openCast(tester);
    final first = loader.headshots.length;
    expect(first, greaterThan(1));
    expect(first, lessThan(20));

    final last = cast.last['name']! as String;
    expect(find.text(last, skipOffstage: false), findsNothing);
    final rail = tester.getCenter(find.text(cast.first['name']! as String));
    for (
      var step = 0;
      step < 40 && find.text(last).evaluate().isEmpty;
      step++
    ) {
      await tester.dragFrom(rail, const Offset(-500, 0));
      await tester.pump();
    }
    await settle(tester);

    expect(find.text(last), findsOneWidget);
    expect(loader.headshots.length, greaterThan(first));
    expect(loader.headshots.length, lessThanOrEqualTo(41));
  });

  testWidgets('the cast asks for nothing until its rail comes near', (
    tester,
  ) async {
    final loader = _Loader();
    await _open(
      tester,
      _server(Product.seerr),
      artwork: loader,
      size: const Size(400, 400),
      textScale: 3,
    );

    final film = recorded('movie_credits');
    expect(
      {for (final image in loader.headshots) '${image.remoteUrl}'}
          .difference({_tmdb('w185', _director(film)['profilePath'])}),
      isEmpty,
    );

    await _openCast(tester);

    expect(loader.headshots.length, greaterThan(1));
  });

  testWidgets('the photo is a round poster-wide picture above the name and '
      'the card reads name, character and place', (tester) async {
    final semantics = tester.ensureSemantics();
    await _open(tester, _server(Product.seerr), artwork: _Loader());
    await _openCast(tester);

    final film = recorded('movie_credits');
    final member = _distinct(film).first;
    final name = member['name']! as String;
    final tile = _tile(name);
    final circle = find.descendant(of: tile, matching: _circles);
    expect(tester.getSize(circle), const Size(104, 104));
    expect(
      tester.getRect(find.text(name)).top,
      greaterThanOrEqualTo(tester.getRect(circle).bottom),
    );
    final label = tester.getSemantics(tile).label;
    expect(label, contains(name));
    expect(label, contains('as ${member['character']}'));
    expect(label, contains('of 40'));
    expect(tester.getSize(tile).height, greaterThanOrEqualTo(48));
    final director = _director(film)['name']! as String;
    expect(tester.getSemantics(_button(director)).label, director);
    expect(tester.getSize(_button(director)).height, greaterThanOrEqualTo(48));
    semantics.dispose();
  });

  for (final scale in [for (var i = 0; i <= 8; i++) 1.0 + i * 0.25]) {
    for (final (theme, trueBlack, mode) in [
      (Brightness.light, false, 'light'),
      (Brightness.dark, false, 'dark'),
      (Brightness.dark, true, 'true black'),
    ]) {
      testWidgets('title and person pages hold at 320 dp, text $scale, $mode', (
        tester,
      ) async {
        final semantics = tester.ensureSemantics();
        final router = await _open(
          tester,
          _server(Product.seerr, film: (film) => _fewer(film, 6), shorten: 6),
          artwork: _Loader(),
          size: const Size(narrowWidth, 6000),
          textScale: scale,
          brightness: theme,
          trueBlack: trueBlack,
        );
        final scaffold = Theme.of(tester.element(find.byType(Scaffold).first));
        final luminance = scaffold.scaffoldBackgroundColor.computeLuminance();
        if (theme == Brightness.light) {
          expect(luminance, greaterThan(0.5));
        } else {
          expect(scaffold.brightness, Brightness.dark);
          expect(luminance, trueBlack ? lessThan(0.001) : lessThan(0.1));
        }
        final film = recorded('movie_credits');
        final director = _director(film)['name']! as String;
        expect(
          tester.getSize(
            find.descendant(of: _button(director), matching: _circles),
          ),
          const Size(personPhotoSize, personPhotoSize),
        );
        expect(
          tester.getSize(_button(director)).height,
          greaterThanOrEqualTo(48),
        );
        await _openCast(tester);

        final name = _distinct(film).first['name']! as String;
        final circle = find.descendant(of: _tile(name), matching: _circles);
        expect(tester.getSize(circle), const Size(104, 104));
        expect(
          tester.getRect(find.text(name)).right,
          lessThanOrEqualTo(narrowWidth),
        );
        await expectAccessibleThroughout(tester, bothThemes: false);
        expect(tester.takeException(), isNull);

        unawaited(router.push('/instances/i1/seerr/people/525'));
        await settle(tester);
        expect(tester.takeException(), isNull);
        expect(
          tester.getSize(find.byType(PersonPortrait)),
          const Size(personPortraitWidth, personPortraitWidth * 1.5),
        );
        expect(
          tester.getRect(find.byType(PersonPortrait)).right,
          lessThan(narrowWidth),
        );
        await expectAccessibleThroughout(tester, bothThemes: false, pages: 80);
        expect(tester.takeException(), isNull);
        semantics.dispose();
      });
    }
  }
}
