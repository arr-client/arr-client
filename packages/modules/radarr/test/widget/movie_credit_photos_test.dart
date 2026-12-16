import 'dart:async';
import 'dart:ui' as ui;

import 'package:core/core.dart';
import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:radarr/radarr_module.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../contract/library_support.dart';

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

Map<String, Object?> _movie() => {
  ...fixture('movie_1')! as Map<String, Object?>,
  'title': 'The Long Voyage Home',
};

List<Map<String, Object?>> _recorded(String version) =>
    records(namingFixture(version, 'credit_1'));

String _url(Map<String, Object?> credit) =>
    ((credit['images']! as List<Object?>).first!
            as Map<String, Object?>)['remoteUrl']!
        as String;

Harness _harness(List<Map<String, Object?>> credits) => Harness(
  FakeRadarr()
    ..answers['api/v3/movie/1'] = jsonAnswer(_movie())
    ..answers['api/v3/credit'] = jsonAnswer(credits)
    ..answers['api/v3/extrafile'] = jsonAnswer(<Object>[]),
);

Future<void> _show(
  WidgetTester tester,
  Harness harness, {
  required ArtworkLoader artwork,
  double width = 412,
  double scale = 1,
  double height = 6000,
  ThemeData? theme,
  Widget Function(Widget child)? wrap,
}) async {
  useScreenSize(tester, width, height);
  final context = harness.context;
  final instance = InstanceContext(
    instance: context.instance,
    http: context.http,
    artwork: artwork,
    navigator: context.navigator,
    cache: context.cache,
    logger: context.logger,
  );
  final screen = RadarrModule().routes().first;
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      child: MaterialApp(
        theme: theme ?? ArrTheme.light(),
        localizationsDelegates: const [
          RadarrLocalizations.delegate,
          ...uiLocalizationsDelegates,
        ],
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: wrap?.call(child!) ?? child!,
        ),
        home: Builder(
          builder: (context) =>
              screen.builder(context, instance, {'movieId': '1'}),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Finder _row(String name) =>
    find.ancestor(of: find.text(name), matching: find.byType(Row)).first;

Finder get _photos =>
    find.descendant(of: find.byType(ClipOval), matching: find.byType(Image));

Finder _imageIn(String name) =>
    find.descendant(of: _row(name), matching: find.byType(Image));

Finder _personIn(String name) => find.descendant(
  of: _row(name),
  matching: find.byIcon(Icons.person_outline),
);

String? _tagOf(WidgetTester tester, Finder image) {
  final provider = tester.widget<Image>(image).image;
  if (provider is ResizeImage && provider.imageProvider is _Tagged) {
    return (provider.imageProvider as _Tagged).tag;
  }
  return null;
}

List<Map<String, Object?>> _people(int count, {bool pictures = true}) => [
  for (var i = 1; i <= count; i++)
    {
      'personName': 'Actor $i',
      'type': 'cast',
      'character': 'Role $i',
      'order': i,
      'id': i,
      if (pictures)
        'images': [
          {
            'coverType': 'headshot',
            'url': '/redacted/$i.jpg',
            'remoteUrl': 'https://redacted.invalid/$i.jpg',
          },
        ],
    },
];

void main() {
  for (final version in ['5.6.0.8846', '7.0.3.10918']) {
    testWidgets('each recorded cast member of $version shows their own photo', (
      tester,
    ) async {
      final credits = _recorded(version);
      final loader = _Loader();
      await _show(tester, _harness(credits), artwork: loader);

      expect(credits, isNotEmpty);
      for (final credit in credits) {
        final name = credit['personName']! as String;
        expect(find.text(name), findsOneWidget);
        expect(_imageIn(name), findsOneWidget);
        expect(_tagOf(tester, _imageIn(name)), _url(credit));
      }
      expect(
        {for (final image in loader.headshots) '${image.remoteUrl}'},
        {for (final credit in credits) _url(credit)},
      );
    });
  }

  testWidgets('crew rows show their photo and keep their text', (tester) async {
    final crew = [
      {
        'personName': 'Dee Director',
        'type': 'crew',
        'job': 'Director',
        'images': [
          {
            'coverType': 'headshot',
            'url': '/redacted/9.jpg',
            'remoteUrl': 'https://redacted.invalid/9.jpg',
          },
        ],
      },
      {'personName': 'Nat Nameless', 'type': 'crew'},
    ];
    await _show(tester, _harness(crew), artwork: _Loader());

    expect(find.text('Crew'), findsOneWidget);
    expect(find.text('Director'), findsOneWidget);
    expect(
      _tagOf(tester, _imageIn('Dee Director')),
      'https://redacted.invalid/9.jpg',
    );
    expect(_imageIn('Nat Nameless'), findsNothing);
    expect(_personIn('Nat Nameless'), findsOneWidget);
  });

  testWidgets('a person without an image shows a person icon', (tester) async {
    final loader = _Loader();
    await _show(tester, _harness(_people(2, pictures: false)), artwork: loader);

    expect(_photos, findsNothing);
    expect(_personIn('Actor 1'), findsOneWidget);
    expect(_personIn('Actor 2'), findsOneWidget);
    expect(loader.headshots, isEmpty);
  });

  testWidgets('one person without an image does not borrow another photo', (
    tester,
  ) async {
    final credits = _people(3)..[1].remove('images');
    await _show(tester, _harness(credits), artwork: _Loader());

    expect(
      _tagOf(tester, _imageIn('Actor 1')),
      'https://redacted.invalid/1.jpg',
    );
    expect(_imageIn('Actor 2'), findsNothing);
    expect(_personIn('Actor 2'), findsOneWidget);
    expect(
      _tagOf(tester, _imageIn('Actor 3')),
      'https://redacted.invalid/3.jpg',
    );
  });

  testWidgets('a photo that fails shows a person icon, not a broken box', (
    tester,
  ) async {
    await _show(tester, _harness(_people(2)), artwork: _Loader(fails: true));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await tester.pumpAndSettle();

    expect(find.byType(RawImage), findsNothing);
    expect(_personIn('Actor 1'), findsOneWidget);
    expect(_personIn('Actor 2'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('artwork off shows person icons and asks for no picture', (
    tester,
  ) async {
    final loader = _Loader(allowed: false);
    await _show(
      tester,
      _harness(_people(4)),
      artwork: loader,
      wrap: (child) => ThirdPartyArtworkScope(allowed: false, child: child),
    );

    expect(_photos, findsNothing);
    for (var i = 1; i <= 4; i++) {
      expect(_personIn('Actor $i'), findsOneWidget);
    }
    expect(loader.headshots, isEmpty);
  });

  testWidgets('photos go once the setting is turned off', (tester) async {
    final loader = _Loader();
    final allowed = ValueNotifier(true);
    addTearDown(allowed.dispose);
    await _show(
      tester,
      _harness(_people(3)),
      artwork: loader,
      wrap: (child) => ValueListenableBuilder(
        valueListenable: allowed,
        child: child,
        builder: (context, value, child) =>
            ThirdPartyArtworkScope(allowed: value, child: child!),
      ),
    );
    expect(_photos, findsNWidgets(3));

    loader.allowed = false;
    allowed.value = false;
    await tester.pumpAndSettle();

    expect(_photos, findsNothing);
    expect(_personIn('Actor 1'), findsOneWidget);
  });

  testWidgets('reads nothing more than before', (tester) async {
    final harness = _harness(_people(3));
    await _show(tester, harness, artwork: _Loader());

    final paths = [for (final request in harness.server.requests) request.path];
    expect(paths.where((path) => path == 'api/v3/credit'), hasLength(1));
    expect(
      paths.where((path) => path.contains('cover') || path.contains('person')),
      isEmpty,
    );
    expect(harness.server.requests.map((request) => request.method).toSet(), {
      HttpMethod.get,
    });
  });

  testWidgets('shows ten cast photos, and more only on request and as they '
      'scroll', (tester) async {
    final loader = _Loader();
    await _show(tester, _harness(_people(80)), artwork: loader, height: 640);

    expect(_photos, findsNothing);
    final scrollable = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(
      find.text('Actor 10'),
      200,
      scrollable: scrollable,
    );
    expect(find.text('Actor 11'), findsNothing);
    expect(loader.headshots, hasLength(10));

    await tester.scrollUntilVisible(
      find.text('Show all cast (80)'),
      200,
      scrollable: scrollable,
    );
    await tester.ensureVisible(find.text('Show all cast (80)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Show all cast (80)'));
    await tester.pumpAndSettle();
    final before = loader.headshots.length;

    await tester.scrollUntilVisible(
      find.text('Actor 40'),
      300,
      scrollable: scrollable,
    );
    expect(loader.headshots.length, greaterThan(before));
    expect(loader.headshots.length, lessThan(80));
    expect(find.text('Actor 80'), findsNothing);
  });

  testWidgets('the photo is a 40 dp circle that keeps its place', (
    tester,
  ) async {
    await _show(tester, _harness(_people(2)), artwork: _Loader());

    final photo = find.descendant(
      of: _row('Actor 1'),
      matching: find.byType(ClipOval),
    );
    final size = tester.getSize(photo);
    expect(size, const Size(40, 40));
    final text = tester.getRect(find.text('Actor 1'));
    final circle = tester.getRect(photo);
    expect(text.left, greaterThanOrEqualTo(circle.right));
    expect(circle.left, tester.getRect(_row('Actor 1')).left);
  });

  testWidgets('the photo is named by nothing: the row reads name and role', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _show(tester, _harness(_people(2)), artwork: _Loader());

    final node = tester.getSemantics(find.text('Actor 1'));
    expect(node.label, 'Actor 1\nas Role 1');
    expect(node.getSemanticsData().flagsCollection.isImage, isFalse);
    final photo = find.descendant(
      of: _row('Actor 1'),
      matching: find.byType(Image),
    );
    expect(
      find.descendant(
        of: find.ancestor(of: photo, matching: find.byType(ExcludeSemantics)),
        matching: find.byType(Image),
      ),
      findsWidgets,
    );
    semantics.dispose();
  });

  for (final (width, scale) in [
    (narrowWidth, 1.0),
    (narrowWidth, largestTextScale),
    (narrowWidth, 3.0),
  ]) {
    testWidgets('keeps the photo at 40 dp and wraps the name at $scale x on '
        '$width dp', (tester) async {
      final credits = [
        {
          'personName':
              'Maximiliana Alexandrina Wolfeschlegelsteinhausen Bergerdorff',
          'type': 'cast',
          'character': 'The Extraordinarily Patient Lighthouse Keeper Of Old',
          'images': [
            {
              'coverType': 'headshot',
              'url': '/redacted/1.jpg',
              'remoteUrl': 'https://redacted.invalid/1.jpg',
            },
          ],
        },
        ..._people(2),
      ];
      await _show(
        tester,
        _harness(credits),
        artwork: _Loader(),
        width: width,
        scale: scale,
        height: 3000,
      );

      final name = credits.first['personName']! as String;
      await tester.scrollUntilVisible(
        find.text(name),
        300,
        maxScrolls: 200,
        scrollable: find.byType(Scrollable).first,
      );
      final photo = tester.getRect(
        find.descendant(of: _row(name), matching: find.byType(ClipOval)),
      );
      final text = tester.getRect(find.text(name));
      expect(photo.size, const Size(40, 40));
      expect(text.left, greaterThanOrEqualTo(photo.right));
      expect(text.right, lessThanOrEqualTo(width));
      expect(text.width, greaterThan(0));
      if (scale > 1) expect(text.height, greaterThan(40));
      expect(tester.takeException(), isNull);
    });
  }

  for (final (width, scale) in [
    (narrowWidth, largestTextScale),
    (narrowWidth, 3.0),
    (412.0, 1.0),
  ]) {
    for (final (theme, mode) in [
      (ArrTheme.light(), 'light'),
      (ArrTheme.dark(), 'dark'),
      (ArrTheme.dark(trueBlack: true), 'true black'),
    ]) {
      testWidgets('the cast with photos is accessible at $scale x on $width '
          'dp, $mode', (tester) async {
        final semantics = tester.ensureSemantics();
        final credits = [
          ..._people(3),
          {
            'personName': 'Dee Director With A Very Long Name Indeed',
            'type': 'crew',
            'job': 'Director of Photography And Second Unit',
          },
        ];
        await _show(
          tester,
          _harness(credits),
          artwork: _Loader(),
          width: width,
          scale: scale,
          height: 640,
          theme: theme,
        );
        final scaffold = Theme.of(tester.element(find.byType(Scaffold).first));
        final background = scaffold.scaffoldBackgroundColor.computeLuminance();
        switch (mode) {
          case 'light':
            expect(background, greaterThan(0.5));
          case 'dark':
            expect(scaffold.brightness, Brightness.dark);
            expect(background, lessThan(0.1));
          default:
            expect(scaffold.brightness, Brightness.dark);
            expect(background, lessThan(0.001));
        }

        await tester.scrollUntilVisible(
          find.text('Actor 3'),
          300,
          maxScrolls: 200,
          scrollable: find.byType(Scrollable).first,
        );
        await expectAccessibleThroughout(tester, bothThemes: false, pages: 80);
        expect(tester.takeException(), isNull);
        semantics.dispose();
      });
    }
  }
}
