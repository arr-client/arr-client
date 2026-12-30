library;

import 'dart:async';
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:arr_client/app/platform/home_widget.dart';
import 'package:arr_client/features/home/home_data.dart';
import 'package:arr_client/features/home/widget_publisher.dart';
import 'package:core/core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'services_strip_test.dart' show noon;
import 'support.dart';

class Recorder implements HomeWidget {
  Recorder({this.offered = true});

  @override
  final bool offered;

  final shown = <WidgetPick>[];
  var cleared = 0;
  @override
  Future<void> show(WidgetPick pick) async => shown.add(pick);

  @override
  Future<void> clear() async => cleared++;

  @override
  Future<String?> initialRoute() async => null;

  @override
  Stream<String> get opened => const Stream.empty();

  @override
  void close() {}
}

final pngBytes = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
);

class Gated extends ImageProvider<Gated> {
  Gated(this.gate);

  final Future<void> gate;

  @override
  Future<Gated> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(Gated key, ImageDecoderCallback decode) =>
      MultiFrameImageStreamCompleter(
        codec: gate.then(
          (_) async => decode(await ui.ImmutableBuffer.fromUint8List(pngBytes)),
        ),
        scale: 1,
      );
}

List<MediaImage> _poster() => [
  MediaImage(
    type: MediaImageType.poster,
    remoteUrl: Uri.parse('https://images.invalid/poster.jpg'),
  ),
];

const _offers = {
  CapabilityKind.calendar,
  CapabilityKind.health,
  CapabilityKind.queue,
  CapabilityKind.library,
};

Future<HomeHarness> _start(
  WidgetTester tester,
  Recorder widget, {
  bool arrivals = true,
  bool locked = false,
  Set<CapabilityKind> offers = _offers,
  ArtworkSpy? spy,
  bool lockReady = false,
}) async {
  final home = await HomeHarness.start(
    tester,
    now: noon,
    offers: offers,
    homeWidget: widget,
  );
  if (arrivals) {
    home.imported(
      'Films',
      'Fresh Film',
      DateTime(2026, 11, 26, 9),
      id: 3,
      images: _poster(),
    );
  }
  if (lockReady) {
    home.app.services.lock.start(const AppLock(), supported: true);
  }
  if (locked) {
    home.app.services.lock.start(const AppLock(enabled: true), supported: true);
  }
  await home.pump(tester, overrides: [?spy?.override]);
  await tester.pumpAndSettle();
  await tester.pump(const Duration(seconds: 3));
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 300)),
  );
  await tester.pump();
  return home;
}

Future<void> _finish(WidgetTester tester, HomeHarness home) async {
  await tester.pump(const Duration(seconds: 11));
  await home.app.stop(tester);
}

Future<void> flushAsync(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump();
  }
}

void main() {
  testWidgets('Home gives the widget the same title it shows as the hero', (
    tester,
  ) async {
    final widget = Recorder();
    final home = await _start(tester, widget);

    expect(widget.shown, hasLength(1));
    final pick = widget.shown.single;
    expect(pick.title, 'Fresh Film');
    expect(pick.state, 'Downloaded');
    expect(pick.ready, isTrue);
    expect(pick.route, startsWith(homeWidgetRoutePrefix));
    expect(pick.route, contains(home.ids['Films']));
    await _finish(tester, home);
  });

  testWidgets('the stored payload holds only the five agreed keys and no '
      'address, key or path', (tester) async {
    final widget = Recorder();
    final home = await _start(tester, widget);

    final payload = widgetPayload(
      WidgetPick(
        title: widget.shown.single.title,
        state: widget.shown.single.state,
        ready: widget.shown.single.ready,
        route: widget.shown.single.route,
        poster: Uint8List.fromList([1, 2, 3]),
      ),
    );
    expect(payload.keys.toSet(), homeWidgetKeys);
    expect(homeWidgetKeys, {'title', 'state', 'ready', 'route', 'poster'});
    final text = payload.entries
        .where((entry) => entry.key != 'poster')
        .map((entry) => '${entry.value}')
        .join(' ');
    expect(text, isNot(contains('http')));
    expect(text, isNot(contains('server.invalid')));
    expect(text, isNot(contains('zq-key-0123456789')));
    expect(text, isNot(contains('/data')));
    await _finish(tester, home);
  });

  testWidgets('the payload leaves out a poster that is not there', (
    tester,
  ) async {
    final widget = Recorder();
    final home = await _start(tester, widget);

    expect(widgetPayload(widget.shown.single).keys.toSet(), {
      'title',
      'state',
      'ready',
      'route',
    });
    await _finish(tester, home);
  });

  testWidgets(
    'with app lock on, nothing is written and the widget is blanked',
    (tester) async {
      final widget = Recorder();
      final home = await _start(tester, widget, locked: true);

      expect(widget.shown, isEmpty);
      expect(widget.cleared, greaterThan(0));
      await _finish(tester, home);
    },
  );

  testWidgets('the poster goes along as a small picture', (tester) async {
    final widget = Recorder();
    final spy = ArtworkSpy(serve: (_) => MemoryImage(pngBytes));
    final home = await _start(tester, widget, spy: spy);

    final poster = widget.shown.single.poster;
    expect(poster, isNotNull);
    expect(poster!.sublist(1, 4), 'PNG'.codeUnits);
    await _finish(tester, home);
  });

  testWidgets('a poster that is ready later still goes along', (tester) async {
    final widget = Recorder();
    final gate = Completer<void>();
    final spy = ArtworkSpy(serve: (_) => Gated(gate.future));
    final home = await _start(tester, widget, spy: spy);
    expect(widget.shown, isEmpty);

    gate.complete();
    await flushAsync(tester);

    expect(widget.shown.single.poster, isNotNull);
    await _finish(tester, home);
  });

  testWidgets('lock turned on while the poster is being made writes nothing', (
    tester,
  ) async {
    final widget = Recorder();
    final gate = Completer<void>();
    final spy = ArtworkSpy(serve: (_) => Gated(gate.future));
    final home = await _start(tester, widget, spy: spy, lockReady: true);
    expect(widget.shown, isEmpty);

    home.app.services.lock.configure(const AppLock(enabled: true));
    gate.complete();
    await flushAsync(tester);

    expect(widget.shown, isEmpty);
    await _finish(tester, home);
  });

  testWidgets('with nothing to pick the widget is blanked, not left stale', (
    tester,
  ) async {
    final widget = Recorder();
    final home = await _start(tester, widget, arrivals: false);

    expect(widget.shown, isEmpty);
    expect(widget.cleared, greaterThan(0));
    await _finish(tester, home);
  });

  testWidgets('a title the app cannot open is not put on the widget', (
    tester,
  ) async {
    final widget = Recorder();
    final home = await _start(
      tester,
      widget,
      offers: {CapabilityKind.calendar, CapabilityKind.queue},
    );

    expect(widget.shown, isEmpty);
    expect(widget.cleared, greaterThan(0));
    await _finish(tester, home);
  });

  testWidgets('while a service has not answered nothing is written', (
    tester,
  ) async {
    final widget = Recorder();
    final hold = Completer<void>();
    final home = await HomeHarness.start(
      tester,
      now: noon,
      offers: _offers,
      homeWidget: widget,
    );
    home.imported('Films', 'Fresh Film', DateTime(2026, 11, 26, 9), id: 3);
    home.server('Shows').held = hold;
    await home.pump(tester);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pump();

    expect(find.text('Fresh Film'), findsWidgets);
    expect(widget.shown, isEmpty);

    hold.complete();
    await tester.pumpAndSettle();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pump();

    expect(widget.shown, hasLength(1));
    await _finish(tester, home);
  });

  testWidgets('a refresh of Home with the same title writes nothing again', (
    tester,
  ) async {
    final widget = Recorder();
    final home = await _start(tester, widget);
    expect(widget.shown, hasLength(1));

    ProviderScope.containerOf(tester.element(find.byType(WidgetPublisher)))
        .invalidate(recentlyAddedProvider);
    await tester.pumpAndSettle();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pump();

    expect(widget.shown, hasLength(1));
    await _finish(tester, home);
  });
}
