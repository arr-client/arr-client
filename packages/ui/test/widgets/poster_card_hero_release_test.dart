import 'dart:async';
import 'dart:convert';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

class _Pictures implements ArtworkLoader {
  @override
  ImageProvider<Object>? image(MediaImage image) => MemoryImage(_pixel);
}

final _pixel = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
);

class _Probe extends ProxyAnimation {
  _Probe(Animation<double> super.parent);

  var listeners = 0;

  @override
  void addStatusListener(AnimationStatusListener listener) {
    listeners++;
    super.addStatusListener(listener);
  }

  @override
  void removeStatusListener(AnimationStatusListener listener) {
    listeners--;
    super.removeStatusListener(listener);
  }
}

class _ProbeRoute extends MaterialPageRoute<void> {
  _ProbeRoute({required super.builder});

  late final _Probe probe = _Probe(super.secondaryAnimation!);

  @override
  Animation<double>? get secondaryAnimation => probe;
}

const _poster = MediaImage(type: MediaImageType.poster);

PosterCard _card({Key? key, VoidCallback? onTap}) => PosterCard(
  key: key,
  kind: MediaKind.movie,
  images: const [_poster],
  artwork: _Pictures(),
  title: 'Heat',
  width: 104,
  heroTag: 'heat',
  onTap: onTap ?? () {},
);

Widget _app(Widget home, GlobalKey<NavigatorState> navigator) => MaterialApp(
  navigatorKey: navigator,
  theme: ArrTheme.light(),
  localizationsDelegates: uiLocalizationsDelegates,
  supportedLocales: UiLocalizations.supportedLocales,
  home: Scaffold(body: home),
);

void main() {
  testWidgets('a card taken away while its page is covered ignores the pop', (
    tester,
  ) async {
    final navigator = GlobalKey<NavigatorState>();
    final shown = ValueNotifier(true);
    await tester.pumpWidget(
      _app(
        ValueListenableBuilder<bool>(
          valueListenable: shown,
          builder: (context, on, _) => on
              ? _card(
                  onTap: () => unawaited(
                    navigator.currentState!.push(
                      MaterialPageRoute<void>(builder: (_) => const Scaffold()),
                    ),
                  ),
                )
              : const SizedBox(),
        ),
        navigator,
      ),
    );

    await tester.tap(find.byType(PosterCard));
    await tester.pumpAndSettle();
    shown.value = false;
    await tester.pump();
    navigator.currentState!.pop();
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });

  testWidgets('a card taken away while armed is not kept for the next one', (
    tester,
  ) async {
    final navigator = GlobalKey<NavigatorState>();
    final first = ValueNotifier(true);
    await tester.pumpWidget(
      _app(
        Row(
          children: [
            ValueListenableBuilder<bool>(
              valueListenable: first,
              builder: (context, on, _) =>
                  on ? _card(key: const Key('first')) : const SizedBox(),
            ),
            _card(key: const Key('second')),
          ],
        ),
        navigator,
      ),
    );

    await tester.tap(find.byKey(const Key('first')));
    await tester.pump();
    first.value = false;
    await tester.pump();
    await tester.tap(find.byKey(const Key('second')));
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.byType(Hero), findsOneWidget);
  });

  testWidgets('a card moved to another page stops listening to the old one', (
    tester,
  ) async {
    final navigator = GlobalKey<NavigatorState>();
    final moved = ValueNotifier(false);
    final key = GlobalKey();
    final card = _card(key: key);
    final first = _ProbeRoute(
      builder: (_) => Scaffold(
        body: ValueListenableBuilder<bool>(
          valueListenable: moved,
          builder: (context, on, _) => on ? const SizedBox() : card,
        ),
      ),
    );
    final second = _ProbeRoute(
      builder: (_) => Scaffold(
        body: ValueListenableBuilder<bool>(
          valueListenable: moved,
          builder: (context, on, _) => on ? card : const SizedBox(),
        ),
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigator,
        theme: ArrTheme.light(),
        localizationsDelegates: uiLocalizationsDelegates,
        supportedLocales: UiLocalizations.supportedLocales,
        onGenerateRoute: (_) => first,
      ),
    );
    unawaited(navigator.currentState!.push(second));
    await tester.pumpAndSettle();
    final before = first.probe.listeners;
    final other = second.probe.listeners;

    moved.value = true;
    await tester.pump();

    expect(find.byType(PosterCard), findsOneWidget);
    expect(first.probe.listeners, lessThan(before));
    expect(second.probe.listeners, greaterThan(other));
    expect(tester.takeException(), isNull);
  });
}
