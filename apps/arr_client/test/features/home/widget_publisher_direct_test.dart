library;

import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:arr_client/app/localization.dart';
import 'package:arr_client/app/navigation/locations.dart';
import 'package:arr_client/app/providers.dart';
import 'package:arr_client/features/home/widget_publisher.dart';
import 'package:arr_client/src/l10n/generated/app_localizations.dart';
import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'services_strip_test.dart' show noon;
import 'support.dart';
import 'widget_publisher_test.dart' show Gated, Recorder, flushAsync, pngBytes;

const _offers = {
  CapabilityKind.calendar,
  CapabilityKind.health,
  CapabilityKind.queue,
  CapabilityKind.library,
};

class _Loader implements ArtworkLoader {
  _Loader(this.provider);

  final ImageProvider<Object>? provider;
  final asked = <MediaImageType>[];

  @override
  ImageProvider<Object>? image(MediaImage image) {
    asked.add(image.type);
    return provider;
  }
}

class _CountingCompleter extends ImageStreamCompleter {
  _CountingCompleter(ImageInfo info) {
    setImage(info);
  }

  var added = 0;
  var removed = 0;

  @override
  void addListener(ImageStreamListener listener) {
    added++;
    super.addListener(listener);
  }

  @override
  void removeListener(ImageStreamListener listener) {
    removed++;
    super.removeListener(listener);
  }
}

class _Counting extends ImageProvider<_Counting> {
  _Counting(this.info);

  final ImageInfo info;
  late final completer = _CountingCompleter(info);

  @override
  Future<_Counting> obtainKey(ImageConfiguration configuration) =>
      Future.value(this);

  @override
  ImageStreamCompleter loadImage(_Counting key, ImageDecoderCallback decode) =>
      completer;
}

List<MediaImage> _images(Set<MediaImageType> types) => [
  for (final type in types)
    MediaImage(type: type, remoteUrl: Uri.parse('https://images.invalid/a')),
];

TonightPick _pick(
  HomeHarness home, {
  int id = 3,
  String title = 'Film',
  bool available = true,
  List<MediaImage> images = const [],
}) {
  final instance = home.ids['Films']!;
  return TonightPick(
    instanceId: instance,
    itemRef: ItemRef(instanceId: instance, kind: MediaKind.movie, remoteId: id),
    title: title,
    images: images,
    reason: TonightReason.outDownloaded,
    available: available,
    fromImport: true,
  );
}

Future<void> _mount(
  WidgetTester tester,
  HomeHarness home, {
  TonightPick? pick,
  bool settled = true,
  ArtworkLoader? artwork,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [appServicesProvider.overrideWithValue(home.app.services)],
      retry: (_, _) => null,
      child: MaterialApp(
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: WidgetPublisher(
          pick: pick,
          settled: settled,
          artwork: artwork,
          child: const SizedBox(),
        ),
      ),
    ),
  );
  await flushAsync(tester);
}

Future<HomeHarness> _start(WidgetTester tester, Recorder widget) async {
  final home = await HomeHarness.start(
    tester,
    now: noon,
    offers: _offers,
    homeWidget: widget,
  );
  return home;
}

Future<void> _finish(WidgetTester tester, HomeHarness home) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 11));
  await home.app.stop(tester);
}

Future<List<int>> _largePng(WidgetTester tester) async {
  final bytes = await tester.runAsync(() async {
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawRect(
      const Rect.fromLTWH(0, 0, 600, 900),
      Paint()..color = const Color(0xFF336699),
    );
    final image = await recorder.endRecording().toImage(600, 900);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    return data!.buffer.asUint8List();
  });
  return bytes!;
}

void main() {
  testWidgets('a pick that is there when the publisher first builds is sent', (
    tester,
  ) async {
    final widget = Recorder();
    final home = await _start(tester, widget);

    await _mount(tester, home, pick: _pick(home));

    expect(widget.shown, hasLength(1));
    await _finish(tester, home);
  });

  testWidgets('the word and the flag follow whether the title is downloaded', (
    tester,
  ) async {
    final widget = Recorder();
    final home = await _start(tester, widget);

    await _mount(tester, home, pick: _pick(home));
    await _mount(tester, home, pick: _pick(home, available: false));

    expect(widget.shown.map((pick) => pick.state), [
      'Downloaded',
      'Not downloaded yet',
    ]);
    expect(widget.shown.map((pick) => pick.ready), [true, false]);
    await _finish(tester, home);
  });

  testWidgets('the route and the title are the ones Home opens', (
    tester,
  ) async {
    final widget = Recorder();
    final home = await _start(tester, widget);

    await _mount(tester, home, pick: _pick(home, title: 'Night Show'));

    final shown = widget.shown.single;
    expect(shown.title, 'Night Show');
    expect(
      shown.route,
      itemPlaceholderLocation(home.ids['Films']!, 'Night Show'),
    );
    await _finish(tester, home);
  });

  testWidgets('a route the service gives is passed on as it is', (
    tester,
  ) async {
    final widget = Recorder();
    final home = await _start(tester, widget);
    final id = home.ids['Films']!;
    home.server('Films').library.route = (ref) =>
        ModuleRoute(instanceId: id, path: 'movies/${ref.remoteId}');

    await _mount(tester, home, pick: _pick(home, id: 9));

    expect(widget.shown.single.route, '/instances/$id/movies/9');
    await _finish(tester, home);
  });

  testWidgets('a route that leaves the instance pages is never sent', (
    tester,
  ) async {
    final widget = Recorder();
    final home = await _start(tester, widget);
    home.server('Films').library.route = (ref) =>
        const ModuleRoute(instanceId: '..', path: 'x');

    await _mount(tester, home, pick: _pick(home));

    expect(widget.shown, isEmpty);
    expect(widget.cleared, 1);
    await _finish(tester, home);
  });

  testWidgets('a new publish happens only when the title, its id or its state '
      'changes', (tester) async {
    final widget = Recorder();
    final home = await _start(tester, widget);

    await _mount(tester, home, pick: _pick(home));
    await _mount(tester, home, pick: _pick(home));
    expect(widget.shown, hasLength(1));

    await _mount(tester, home, pick: _pick(home, id: 4));
    expect(widget.shown, hasLength(2));

    await _mount(tester, home, pick: _pick(home, id: 4, title: 'Renamed'));
    expect(widget.shown, hasLength(3));

    await _mount(
      tester,
      home,
      pick: _pick(home, id: 4, title: 'Renamed', available: false),
    );
    expect(widget.shown, hasLength(4));
    expect(widget.cleared, 0);

    await _mount(tester, home);
    expect(widget.cleared, 1);
    await _mount(tester, home);
    expect(widget.cleared, 1);

    await _mount(tester, home, pick: _pick(home));
    expect(widget.shown, hasLength(5));
    await _finish(tester, home);
  });

  testWidgets('an unsettled Home sends nothing, then sends once settled', (
    tester,
  ) async {
    final widget = Recorder();
    final home = await _start(tester, widget);

    await _mount(tester, home, pick: _pick(home), settled: false);
    expect(widget.shown, isEmpty);
    expect(widget.cleared, 0);

    await _mount(tester, home, pick: _pick(home));
    expect(widget.shown, hasLength(1));
    await _finish(tester, home);
  });

  testWidgets('after app lock goes off again the same title is sent again', (
    tester,
  ) async {
    final widget = Recorder();
    final home = await _start(tester, widget);
    final lock = home.app.services.lock
      ..start(const AppLock(), supported: true);

    await _mount(tester, home, pick: _pick(home));
    expect(widget.shown, hasLength(1));

    lock.configure(const AppLock(enabled: true));
    await _mount(tester, home, pick: _pick(home));
    expect(widget.cleared, 1);
    expect(widget.shown, hasLength(1));

    lock.configure(const AppLock());
    await _mount(tester, home, pick: _pick(home));
    expect(widget.shown, hasLength(2));
    await _finish(tester, home);
  });

  testWidgets('a lock that came during the poster lets the same title go '
      'again later', (tester) async {
    final widget = Recorder();
    final home = await _start(tester, widget);
    final lock = home.app.services.lock
      ..start(const AppLock(), supported: true);
    final gate = Completer<void>();
    final loader = _Loader(Gated(gate.future));
    final pick = _pick(home, images: _images({MediaImageType.poster}));

    await _mount(tester, home, pick: pick, artwork: loader);
    lock.configure(const AppLock(enabled: true));
    gate.complete();
    await flushAsync(tester);
    expect(widget.shown, isEmpty);

    lock.configure(const AppLock());
    await _mount(tester, home, pick: pick, artwork: loader);
    await flushAsync(tester);
    expect(widget.shown, hasLength(1));
    await _finish(tester, home);
  });

  testWidgets('Home going away during the poster sends nothing', (
    tester,
  ) async {
    final widget = Recorder();
    final home = await _start(tester, widget);
    final gate = Completer<void>();
    final loader = _Loader(Gated(gate.future));

    await _mount(
      tester,
      home,
      pick: _pick(home, images: _images({MediaImageType.poster})),
      artwork: loader,
    );
    await tester.pumpWidget(const SizedBox());
    gate.complete();
    await flushAsync(tester);

    expect(widget.shown, isEmpty);
    await _finish(tester, home);
  });

  testWidgets('the poster is asked for first and the cover only without it', (
    tester,
  ) async {
    final widget = Recorder();
    final home = await _start(tester, widget);
    final both = _Loader(MemoryImage(pngBytes));
    await _mount(
      tester,
      home,
      pick: _pick(
        home,
        images: _images({MediaImageType.cover, MediaImageType.poster}),
      ),
      artwork: both,
    );
    expect(both.asked, [MediaImageType.poster]);

    final cover = _Loader(MemoryImage(pngBytes));
    await _mount(
      tester,
      home,
      pick: _pick(home, id: 4, images: _images({MediaImageType.cover})),
      artwork: cover,
    );
    expect(cover.asked, [MediaImageType.cover]);
    expect(widget.shown.last.poster, isNotNull);

    final none = _Loader(MemoryImage(pngBytes));
    await _mount(tester, home, pick: _pick(home, id: 5), artwork: none);
    expect(none.asked, isEmpty);
    expect(widget.shown.last.poster, isNull);

    await _mount(
      tester,
      home,
      pick: _pick(home, id: 6, images: _images({MediaImageType.poster})),
    );
    expect(widget.shown.last.poster, isNull);
    await _finish(tester, home);
  });

  testWidgets('the poster is made 300 pixels wide', (tester) async {
    final widget = Recorder();
    final home = await _start(tester, widget);
    final large = await _largePng(tester);

    await _mount(
      tester,
      home,
      pick: _pick(home, images: _images({MediaImageType.poster})),
      artwork: _Loader(MemoryImage(Uint8List.fromList(large))),
    );

    final poster = widget.shown.single.poster!;
    final width =
        poster[16] << 24 | poster[17] << 16 | poster[18] << 8 | poster[19];
    final height =
        poster[20] << 24 | poster[21] << 16 | poster[22] << 8 | poster[23];
    expect(width, 300);
    expect(height, 450);
    await _finish(tester, home);
  });

  testWidgets('a poster that never comes is waited for 8 seconds', (
    tester,
  ) async {
    final widget = Recorder();
    final home = await _start(tester, widget);
    final gate = Completer<void>();

    await _mount(
      tester,
      home,
      pick: _pick(home, images: _images({MediaImageType.poster})),
      artwork: _Loader(Gated(gate.future)),
    );
    await tester.pump(const Duration(seconds: 7));
    expect(widget.shown, isEmpty);

    await tester.pump(const Duration(seconds: 2));
    await flushAsync(tester);

    expect(widget.shown.single.poster, isNull);
    await _finish(tester, home);
  });

  testWidgets('the picture listener is taken away again', (tester) async {
    final widget = Recorder();
    final home = await _start(tester, widget);
    final info = (await tester.runAsync(() async {
      final codec = await ui.instantiateImageCodec(pngBytes);
      return ImageInfo(image: (await codec.getNextFrame()).image);
    }))!;
    final provider = _Counting(info);

    await _mount(
      tester,
      home,
      pick: _pick(home, images: _images({MediaImageType.poster})),
      artwork: _Loader(provider),
    );

    expect(widget.shown.single.poster, isNotNull);
    expect(provider.completer.added - provider.completer.removed, 0);
    await _finish(tester, home);
  });

  testWidgets('a widget that is not offered is never written to or cleared', (
    tester,
  ) async {
    final widget = Recorder(offered: false);
    final home = await _start(tester, widget);
    final lock = home.app.services.lock
      ..start(const AppLock(enabled: true), supported: true);
    expect(lock.enabled, isTrue);

    await _mount(tester, home, pick: _pick(home));
    await _mount(tester, home);

    expect(widget.shown, isEmpty);
    expect(widget.cleared, 0);
    await _finish(tester, home);
  });

  testWidgets('the copy of the picture is let go after it is encoded', (
    tester,
  ) async {
    final widget = Recorder();
    final home = await _start(tester, widget);
    final info = (await tester.runAsync(() async {
      final codec = await ui.instantiateImageCodec(pngBytes);
      return ImageInfo(image: (await codec.getNextFrame()).image);
    }))!;

    await _mount(
      tester,
      home,
      pick: _pick(home, images: _images({MediaImageType.poster})),
      artwork: _Loader(_Counting(info)),
    );

    expect(info.image.debugGetOpenHandleStackTraces(), hasLength(2));
    await _finish(tester, home);
  });

  testWidgets('Home going away before the frame ends does not publish', (
    tester,
  ) async {
    final widget = Recorder();
    final home = await _start(tester, widget);
    final pick = _pick(home);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [appServicesProvider.overrideWithValue(home.app.services)],
        retry: (_, _) => null,
        child: MaterialApp(
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Column(
            children: [
              _Remover(),
              WidgetPublisher(
                pick: pick,
                settled: true,
                artwork: null,
                child: const SizedBox(),
              ),
            ],
          ),
        ),
      ),
    );
    await flushAsync(tester);

    expect(tester.takeException(), isNull);
    expect(widget.shown, isEmpty);
    await _finish(tester, home);
  });
}

class _Remover extends StatefulWidget {
  @override
  State<_Remover> createState() => _RemoverState();
}

class _RemoverState extends State<_Remover> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      WidgetsBinding.instance.attachRootWidget(
        View(
          view: WidgetsBinding.instance.platformDispatcher.implicitView!,
          child: const SizedBox(),
        ),
      );
      WidgetsBinding.instance.buildOwner!.buildScope(
        WidgetsBinding.instance.rootElement!,
      );
      WidgetsBinding.instance.buildOwner!.finalizeTree();
    });
  }

  @override
  Widget build(BuildContext context) => const SizedBox();
}
