import 'dart:convert';
import 'dart:typed_data';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

class _Pictures implements ArtworkLoader {
  var allowed = true;

  @override
  ImageProvider<Object>? image(MediaImage image) =>
      allowed ? const AssetImage('picture') : null;
}

class _NoPictures implements ArtworkLoader {
  @override
  ImageProvider<Object>? image(MediaImage image) => null;
}

void main() {
  Future<void> show(
    WidgetTester tester,
    ArtworkLoader loader, {
    required bool initials,
    String? title,
    MediaKind kind = MediaKind.movie,
  }) => tester.pumpWidget(
    MaterialApp(
      home: SizedBox(
        width: 100,
        height: 150,
        child: ArtworkPoster(
          kind: kind,
          images: const [MediaImage(type: MediaImageType.poster)],
          artwork: loader,
          width: 100,
          title: title,
          initials: initials,
        ),
      ),
    ),
  );

  testWidgets('shows the initials of a movie when asked to', (tester) async {
    final loader = _NoPictures();
    await show(tester, loader, initials: true, title: 'Night of the Hunter');
    expect(find.text('NO'), findsOneWidget);
    expect(find.byType(Image), findsNothing);
    expect(find.byIcon(Icons.movie_outlined), findsNothing);
  });

  testWidgets('shows the icon of a movie by default, with a title too', (
    tester,
  ) async {
    await show(
      tester,
      _NoPictures(),
      initials: false,
      title: 'Night of the Hunter',
    );
    expect(find.text('NO'), findsNothing);
    expect(find.byIcon(Icons.movie_outlined), findsOneWidget);
  });

  testWidgets('drops its picture when it may no longer be shown', (
    tester,
  ) async {
    final loader = _Pictures();
    final poster = ArtworkPoster(
      kind: MediaKind.movie,
      images: const [MediaImage(type: MediaImageType.poster)],
      artwork: loader,
      width: 100,
    );
    Future<void> pump({required bool allowed}) {
      loader.allowed = allowed;
      return tester.pumpWidget(
        MaterialApp(
          home: ThirdPartyArtworkScope(allowed: allowed, child: poster),
        ),
      );
    }

    await pump(allowed: true);
    expect(find.byType(Image), findsOneWidget);

    await pump(allowed: false);
    expect(find.byType(Image), findsNothing);
    expect(find.byIcon(Icons.movie_outlined), findsOneWidget);

    await pump(allowed: true);
    expect(find.byType(Image), findsOneWidget);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('shows a headshot when there is no poster, with its own icon', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: ArtworkPoster(
          kind: MediaKind.movie,
          images: const [MediaImage(type: MediaImageType.headshot)],
          artwork: _Pictures(),
          width: 40,
          icon: Icons.person_outline,
        ),
      ),
    );
    expect(find.byType(Image), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        home: ArtworkPoster(
          kind: MediaKind.movie,
          images: const [],
          artwork: _Pictures(),
          width: 40,
          icon: Icons.person_outline,
        ),
      ),
    );
    expect(find.byType(Image), findsNothing);
    expect(find.byIcon(Icons.person_outline), findsOneWidget);
    expect(find.byIcon(Icons.movie_outlined), findsNothing);
  });

  group('sized files', () {
    final pixel = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
    );
    const poster = MediaImage(
      type: MediaImageType.poster,
      instancePath: 'api/v3/mediacover/7/poster.jpg?h=abc',
    );

    Future<void> loaded(WidgetTester tester) async {
      for (var i = 0; i < 3; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump();
      }
    }

    Future<void> show(
      WidgetTester tester,
      _Files files, {
      bool full = false,
      double width = 56,
    }) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: SizedBox(
            width: width,
            height: width * 1.5,
            child: ArtworkPoster(
              kind: MediaKind.series,
              images: const [poster],
              artwork: files,
              width: width,
              title: 'Pioneer One',
              full: full,
            ),
          ),
        ),
      );
      await loaded(tester);
    }

    test('are named beside the poster, by the width wanted', () {
      expect(
        poster.sizedFor(168)!.instancePath,
        'api/v3/mediacover/7/poster-250.jpg?h=abc',
      );
      expect(poster.sizedFor(354)!.instancePath, contains('poster-500.jpg'));
      expect(poster.sizedFor(900), isNull);
      expect(
        const MediaImage(
          type: MediaImageType.fanart,
          instancePath: 'api/v3/mediacover/7/fanart.jpg',
        ).sizedFor(100),
        isNull,
      );
      expect(
        const MediaImage(type: MediaImageType.poster).sizedFor(100),
        isNull,
      );
    });

    testWidgets('a list asks for the small file only', (tester) async {
      final files = _Files(pixel);
      await show(tester, files);

      expect(files.asked, ['api/v3/mediacover/7/poster-250.jpg?h=abc']);
    });

    testWidgets('where the small file is gone the full one is shown', (
      tester,
    ) async {
      final files = _Files(pixel, missing: {'poster-250'});
      await show(tester, files);

      expect(files.asked, [
        'api/v3/mediacover/7/poster-250.jpg?h=abc',
        'api/v3/mediacover/7/poster.jpg?h=abc',
      ]);
      expect(find.text('PO'), findsNothing);
    });

    testWidgets('a small file that failed is not asked for again', (
      tester,
    ) async {
      final files = _Files(pixel, missing: {'poster-250'});
      await show(tester, files);
      files.asked.clear();

      await show(tester, files);

      expect(files.asked, ['api/v3/mediacover/7/poster.jpg?h=abc']);
    });

    testWidgets('a title\'s page asks for the full file', (tester) async {
      final files = _Files(pixel);
      await show(tester, files, full: true, width: 112);

      expect(files.asked, ['api/v3/mediacover/7/poster.jpg?h=abc']);
    });
  });
}

class _Files implements ArtworkLoader {
  _Files(this.pixel, {this.missing = const {}});

  final Uint8List pixel;
  final Set<String> missing;
  final asked = <String>[];

  @override
  ImageProvider<Object>? image(MediaImage image) {
    final path = image.instancePath!;
    asked.add(path);
    final bad = missing.any(path.contains);
    return MemoryImage(bad ? Uint8List.fromList([1]) : pixel);
  }
}
