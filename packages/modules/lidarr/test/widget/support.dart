import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:lidarr/lidarr_module.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';

class _NoArtwork implements ArtworkLoader {
  @override
  ImageProvider<Object>? image(MediaImage image) => null;
}

class ListLayout implements CoversLayoutScope {
  CoversLayout saved = CoversLayout.list;

  @override
  Future<CoversLayout> read() async => saved;

  @override
  Future<void> save(CoversLayout layout) async => saved = layout;
}

class RecordingNavigator extends Fake implements AppNavigator {
  final histories = <ItemRef>[];

  final opened = <(String, Object)>[];

  var deleted = false;

  late final closed = Completer<void>();

  @override
  Future<void> openHistory(ItemRef ref) async => histories.add(ref);

  Future<void> _open(String flow, Object of) {
    opened.add((flow, of));
    return closed.future;
  }

  @override
  Future<void> openReleases(MediaTarget target) => _open('releases', target);

  @override
  Future<void> openEdit(ItemRef ref) => _open('edit', ref);

  @override
  Future<bool> openDelete(ItemRef ref) async {
    await _open('delete', ref);
    return deleted;
  }
}

class RecordingSharer implements TextSharer {
  final shared = <String>[];

  @override
  Future<void> share(String text) async => shared.add(text);
}

class Screens {
  final sharer = RecordingSharer();

  Screens({
    FakeLidarr? server,
    ArtworkLoader? artwork,
    CoversLayoutScope? albumsLayout,
  }) : navigator = RecordingNavigator() {
    harness = Harness(
      server: server,
      artwork: artwork ?? _NoArtwork(),
      navigator: navigator,
      albumsLayout: albumsLayout ?? ListLayout(),
    );
  }

  final RecordingNavigator navigator;
  late final Harness harness;

  final slots = <DetailSlot>{};

  final _module = LidarrModule();
  GoRouter? _router;

  ThemeData theme = ArrTheme.light();

  ThemeData darkTheme = ArrTheme.dark();

  TextDirection textDirection = TextDirection.ltr;

  FakeLidarr get server => harness.server;

  final artworkAllowed = ValueNotifier(true);

  Future<void> open(
    WidgetTester tester,
    ModuleRoute route, {
    double textScale = 1,
    bool settle = true,
  }) async {
    await show(tester, route.location, textScale: textScale);
    if (settle) await tester.pumpAndSettle();
  }

  Future<void> show(
    WidgetTester tester,
    String location, {
    double textScale = 1,
  }) async {
    var router = _router;
    if (router == null) {
      router = _router = GoRouter(
        routes: [
          GoRoute(path: '/', builder: (context, state) => const Scaffold()),
          for (final screen in _module.routes())
            GoRoute(
              path: '/instances/:instanceId/${screen.path}',
              builder: (context, state) => screen.builder(
                context,
                harness.context,
                {...state.pathParameters, ...state.uri.queryParameters},
              ),
            ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          child: MaterialApp.router(
            theme: theme,
            darkTheme: darkTheme,
            localizationsDelegates: const [
              LidarrLocalizations.delegate,
              ...uiLocalizationsDelegates,
            ],
            supportedLocales: LidarrLocalizations.supportedLocales,
            routerConfig: router,
            builder: (context, child) => ValueListenableBuilder(
              valueListenable: artworkAllowed,
              builder: (context, allowed, _) => ThirdPartyArtworkScope(
                allowed: allowed,
                child: Directionality(
                  textDirection: textDirection,
                  child: TextSharerScope(
                    sharer: sharer,
                    child: MediaQuery(
                      data: MediaQuery.of(context)
                          .copyWith(textScaler: TextScaler.linear(textScale)),
                      child: DetailSlotScope(
                        builder: (context, slot) {
                          slots.add(slot);
                          return const SizedBox.shrink();
                        },
                        child: child!,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }
    router.push<void>(location).ignore();
    await tester.pump();
  }

  Future<void> back(WidgetTester tester) async {
    _router!.pop();
    await tester.pumpAndSettle();
  }
}

Future<void> scrollTo(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    200,
    scrollable: find.byType(Scrollable).first,
    maxScrolls: 400,
  );
  await tester.pumpAndSettle();
}

void expectTextFits(Finder text) {
  expect(text, findsWidgets);
  for (final element in text.evaluate()) {
    final paragraph = element.renderObject;
    if (paragraph is! RenderParagraph) continue;
    final plain = paragraph.text.toPlainText();
    var widest = 0.0;
    for (final word in RegExp(r'\S+').allMatches(plain)) {
      final boxes = paragraph.getBoxesForSelection(
        TextSelection(baseOffset: word.start, extentOffset: word.end),
      );
      for (final box in boxes) {
        if (box.right > widest) widest = box.right;
      }
    }
    expect(
      widest,
      lessThanOrEqualTo(paragraph.size.width + 0.5),
      reason:
          'a line of "${paragraph.text.toPlainText()}" is wider than its box',
    );
  }
}
