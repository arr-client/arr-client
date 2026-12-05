import 'dart:convert';
import 'dart:typed_data';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import 'app.dart';

final _pixel = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
);

const _screenshot = MediaImage(
  type: MediaImageType.screenshot,
  instancePath: 'shot',
);
const _logo = MediaImage(type: MediaImageType.clearlogo, instancePath: 'logo');
const _poster = MediaImage(type: MediaImageType.poster, instancePath: 'poster');

class _Loader implements ArtworkLoader {
  _Loader({this.refuse = const {}, this.broken = const {}});

  final Set<String> refuse;
  final Set<String> broken;
  final asked = <String>[];

  @override
  ImageProvider<Object>? image(MediaImage image) {
    final name = image.instancePath!;
    asked.add(name);
    if (refuse.contains(name)) return null;
    final bytes = broken.contains(name)
        ? Uint8List.fromList([1, 2, 3])
        : Uint8List.fromList([..._pixel, ...utf8.encode(name)]);
    return MemoryImage(bytes);
  }
}

Widget _thumb(
  List<MediaImage> images,
  ArtworkLoader? loader, {
  String title = 'Breaking Bad',
}) => Center(
  child: ArtworkThumbnail(images: images, artwork: loader, title: title),
);

Future<void> _loaded(WidgetTester tester) async {
  for (var i = 0; i < 3; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump();
  }
}

List<int> _shown(WidgetTester tester) {
  final image =
      tester.widget<Image>(find.byType(Image).last).image as ResizeImage;
  return (image.imageProvider as MemoryImage).bytes.sublist(_pixel.length);
}

void main() {
  testWidgets('shows the screenshot before anything of the series', (
    tester,
  ) async {
    final loader = _Loader();
    await tester.pumpWidget(
      testApp(_thumb(const [_poster, _logo, _screenshot], loader)),
    );
    await _loaded(tester);

    expect(utf8.decode(_shown(tester)), 'shot');
    expect(find.text('BB'), findsNothing);
  });

  testWidgets('with no screenshot shows the logo, then the poster', (
    tester,
  ) async {
    await tester.pumpWidget(testApp(_thumb(const [_poster, _logo], _Loader())));
    await _loaded(tester);
    expect(utf8.decode(_shown(tester)), 'logo');

    await tester.pumpWidget(testApp(_thumb(const [_poster], _Loader())));
    await _loaded(tester);
    expect(utf8.decode(_shown(tester)), 'poster');
  });

  testWidgets('a screenshot that may not be loaded gives way to the poster', (
    tester,
  ) async {
    final loader = _Loader(refuse: {'shot'});
    await tester.pumpWidget(
      testApp(_thumb(const [_screenshot, _poster], loader)),
    );
    await _loaded(tester);

    expect(utf8.decode(_shown(tester)), 'poster');
  });

  testWidgets('a picture that does not load gives way to the next', (
    tester,
  ) async {
    final loader = _Loader(broken: {'shot', 'logo'});
    await tester.pumpWidget(
      testApp(_thumb(const [_screenshot, _logo, _poster], loader)),
    );
    await _loaded(tester);

    expect(utf8.decode(_shown(tester)), 'poster');
    expect(tester.takeException(), isNull);
  });

  testWidgets('with nothing to show it shows initials, and no icon', (
    tester,
  ) async {
    await tester.pumpWidget(testApp(_thumb(const [], _Loader())));
    await _loaded(tester);

    expect(find.text('BB'), findsOneWidget);
    expect(find.byType(Icon), findsNothing);
    expect(find.byType(Image), findsNothing);
  });

  testWidgets('without a loader it shows initials', (tester) async {
    await tester.pumpWidget(
      testApp(_thumb(const [_poster], null, title: 'the wire')),
    );
    await _loaded(tester);

    expect(find.text('TW'), findsOneWidget);
  });

  testWidgets('it is decoration: it says nothing to a screen reader', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(testApp(_thumb(const [], _Loader())));
    await _loaded(tester);

    expect(find.bySemanticsLabel('BB'), findsNothing);
    handle.dispose();
  });

  testWidgets('is decoded no wider than it is shown, in steps', (tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(testApp(_thumb(const [_poster], _Loader())));
    await _loaded(tester);

    final image = tester.widget<Image>(find.byType(Image)).image as ResizeImage;
    expect(image.width, 128);
    expect(image.height, isNull);
  });

  testWidgets('initials keep their box at 200% text', (tester) async {
    await tester.pumpWidget(testApp(_thumb(const [], null), textScale: 2));
    await _loaded(tester);

    expect(tester.getSize(find.byType(ArtworkThumbnail)).width, 96);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a long list asks for the artwork of the rows built only', (
    tester,
  ) async {
    final loader = _Loader();
    await tester.pumpWidget(
      testApp(
        ListView.builder(
          itemCount: 1500,
          itemExtent: 60,
          itemBuilder: (context, index) => ListTile(
            leading: ArtworkThumbnail(
              images: const [_screenshot, _poster],
              artwork: loader,
              title: 'Show $index',
            ),
            title: Text('Row $index'),
          ),
        ),
      ),
    );
    await tester.pump();

    final rows = loader.asked.length ~/ 2;
    expect(rows, lessThan(30));
    expect(find.text('Row 1499'), findsNothing);
    final before = loader.asked.length;
    await tester.pump();
    expect(loader.asked.length, before);
  });

  testWidgets('in a right-to-left row it is at the start, on the right', (
    tester,
  ) async {
    useSmallScreen(tester);
    await tester.pumpWidget(
      testApp(
        Directionality(
          textDirection: TextDirection.rtl,
          child: ListTile(
            leading: ArtworkThumbnail(
              images: const [_poster],
              artwork: null,
              title: 'مسلسل جديد',
              width: 80,
            ),
            title: const Text('الحلقة الأولى من المسلسل الطويل جدا جدا جدا'),
            subtitle: const Text('S01E01'),
          ),
        ),
        textScale: 2,
      ),
    );
    await _loaded(tester);

    final thumb = tester.getRect(find.byType(ArtworkThumbnail));
    final title = tester.getRect(find.textContaining('الحلقة'));
    expect(thumb.left, greaterThan(title.right));
    expect(thumb.right, lessThanOrEqualTo(320));
    expect(find.text('مج'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  group('initials', () {
    test('are those of the first two words, in capitals', () {
      expect(artworkInitials('breaking bad'), 'BB');
      expect(artworkInitials('The Last of Us'), 'TL');
      expect(artworkInitials('Severance'), 'S');
      expect(artworkInitials('  ... '), '');
      expect(artworkInitials('Ünter den Linden'), 'ÜD');
    });
  });
}
