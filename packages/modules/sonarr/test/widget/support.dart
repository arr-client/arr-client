import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sonarr/sonarr_module.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';

class _NoArtwork implements ArtworkLoader {
  @override
  ImageProvider<Object>? image(MediaImage image) => null;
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
    FakeSonarr? server,
    ArtworkLoader? artwork,
    SeenScope? seen,
    EpisodeColumnsScope? episodeColumns,
    String? version,
  }) : navigator = RecordingNavigator() {
    harness = Harness(
      version: version,
      seen: seen,
      episodeColumns: episodeColumns,
      server: server,
      artwork: artwork ?? _NoArtwork(),
      navigator: navigator,
    );
  }

  final RecordingNavigator navigator;
  late final Harness harness;

  final slots = <DetailSlot>{};

  final refreshed = <ItemRef>[];

  Widget Function(BuildContext context, DetailSlot slot)? slotWidget;

  final _module = SonarrModule();
  GoRouter? _router;
  bool? _pushed;

  ThemeData theme = ArrTheme.light();

  TextDirection direction = TextDirection.ltr;

  FakeSonarr get server => harness.server;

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

  WidgetBuilder? root;

  Future<void> openFirst(WidgetTester tester, ModuleRoute route) async {
    await show(tester, route.location, first: true);
    await tester.pumpAndSettle();
  }

  Future<void> openRoot(WidgetTester tester, WidgetBuilder root) async {
    this.root = root;
    await show(tester, '/', first: true);
    await tester.pumpAndSettle();
  }

  Future<void> show(
    WidgetTester tester,
    String location, {
    double textScale = 1,
    bool first = false,
  }) async {
    var router = _router;
    if (router == null) {
      router = _router = GoRouter(
        initialLocation: first ? location : '/',
        routes: [
          GoRoute(
            path: '/',
            builder: (context, state) =>
                root?.call(context) ?? const Scaffold(),
          ),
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
            localizationsDelegates: const [
              SonarrLocalizations.delegate,
              ...uiLocalizationsDelegates,
            ],
            supportedLocales: SonarrLocalizations.supportedLocales,
            routerConfig: router,
            builder: (context, child) => ScreenMessages(
              changes: router!.routerDelegate,
              screen: () {
                final now = router!.routerDelegate.currentConfiguration;
                return (now.lastOrNull?.matchedLocation, now.matches.length);
              },
              child: ValueListenableBuilder(
                valueListenable: artworkAllowed,
                builder: (context, allowed, _) => ThirdPartyArtworkScope(
                  allowed: allowed,
                  child: TextSharerScope(
                    sharer: sharer,
                    child: MediaQuery(
                      data: MediaQuery.of(context)
                          .copyWith(textScaler: TextScaler.linear(textScale)),
                      child: DetailSlotScope(
                        builder: (context, slot) {
                          slots.add(slot);
                          return slotWidget?.call(context, slot) ??
                              const SizedBox.shrink();
                        },
                        onRefresh: refreshed.add,
                        child: Directionality(
                          textDirection: direction,
                          child: child!,
                        ),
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
    if (first && _pushed == null) {
      _pushed = true;
    } else {
      router.push<void>(location).ignore();
    }
    await tester.pump();
  }

  Future<void> back(WidgetTester tester) async {
    _router!.pop();
    await tester.pumpAndSettle();
  }
}

Future<void> showMoreDetails(WidgetTester tester) async {
  await scrollTo(tester, find.text('Show more details'));
  await tester.tap(find.text('Show more details'));
  await tester.pumpAndSettle();
}

Future<void> showFewerDetails(WidgetTester tester) async {
  await scrollTo(tester, find.text('Show fewer details'));
  await tester.tap(find.text('Show fewer details'));
  await tester.pumpAndSettle();
}

Future<void> scrollTo(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    200,
    scrollable: find.byType(Scrollable).last,
  );
  await tester.pumpAndSettle();
}
