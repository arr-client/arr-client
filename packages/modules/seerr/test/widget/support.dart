import 'dart:async';
import 'dart:convert';

import 'package:core/core.dart';
import 'package:core/testing/allow_list.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seerr/seerr_module.dart';
import 'package:ui/ui.dart';

import '../allow_list.dart';
import '../contract/support.dart';

void expectCaptionFits(Finder caption) {
  expect(caption, findsOneWidget);
  final paragraph = paragraphOf(caption);
  final shown = paragraph.text.toPlainText(includeSemanticsLabels: false);
  expect(paragraph.didExceedMaxLines, isFalse);
  final words = RegExp(r'\S+').allMatches(shown);
  expect(words, isNotEmpty);
  for (final word in words) {
    final boxes = paragraph.getBoxesForSelection(
      TextSelection(baseOffset: word.start, extentOffset: word.end),
    );
    expect(boxes, isNotEmpty);
    for (final box in boxes) {
      expect(box.right, lessThanOrEqualTo(paragraph.size.width + 0.5));
      expect(box.bottom, lessThanOrEqualTo(paragraph.size.height + 0.5));
    }
  }
}

RenderParagraph paragraphOf(Finder finder) =>
    finder.evaluate().single.renderObject! as RenderParagraph;

class HeldServer extends FakeSeerr {
  HeldServer({super.product});

  final held = <String, Completer<void>>{};

  @override
  Future<Answer> send(ServiceRequest request) async {
    final answer = await super.send(request);
    await held['${request.method.name.toUpperCase()} ${request.path}']?.future;
    return answer;
  }
}

class _NoArtwork implements ArtworkLoader {
  @override
  ImageProvider<Object>? image(MediaImage image) => null;
}

final _pixel = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
);

class RecordingArtwork implements ArtworkLoader {
  RecordingArtwork({required this.on});

  final bool on;

  final asked = <MediaImage>[];

  @override
  ImageProvider<Object>? image(MediaImage image) {
    asked.add(image);
    return on ? MemoryImage(_pixel) : null;
  }
}

class _Navigator extends Fake implements AppNavigator {}

class _Cache extends Fake implements CacheScope {}

class _Logger implements Logger {
  @override
  void log(
    LogLevel level,
    String message, {
    Object? error,
    StackTrace? stackTrace,
  }) {}
}

Instance _instance(Set<ServicePermission> permissions, AuthKind authKind) {
  final saved = instance(product: Product.seerr);
  return Instance(
    id: saved.id,
    profileId: saved.profileId,
    name: saved.name,
    serviceType: saved.serviceType,
    url: saved.url,
    authKind: authKind,
    lastProbe: ProbeSnapshot(
      product: Product.seerr.label,
      version: Product.seerr.version,
      capabilities: saved.lastProbe!.capabilities,
      permissions: permissions,
    ),
    createdAt: saved.createdAt,
    updatedAt: saved.updatedAt,
  );
}

Widget _same(Widget child) => child;

Future<GoRouter> openSeerr(
  WidgetTester tester,
  FakeSeerr server, {
  String at = 'seerr/discover',
  Size size = const Size(400, 2000),
  double textScale = 1,
  Brightness brightness = Brightness.light,
  bool trueBlack = false,
  bool followsPlatform = false,
  DisplayPreferences? display,
  List<Override> overrides = const [],
  Set<ServicePermission> permissions = const {ServicePermission.requestMovies},
  AuthKind authKind = AuthKind.userPassword,
  ArtworkLoader? artwork,
  DiscoverLayoutScope? layout,
  SavedTitlesScope? saved,
  FollowedPeopleScope? followed,
  WatchRegionScope? watchRegion,
  Widget Function(Widget child) wrap = _same,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final instanceContext = InstanceContext(
    instance: _instance(permissions, authKind),
    http: AllowListClient(allowList, server),
    artwork: artwork ?? _NoArtwork(),
    navigator: _Navigator(),
    cache: _Cache(),
    logger: _Logger(),
    discoverLayout: layout,
    savedTitles: saved,
    followedPeople: followed,
    watchRegion: watchRegion,
  );
  final module = SeerrModule();
  final router = GoRouter(
    initialLocation: '/instances/i1/$at',
    routes: [
      for (final screen in module.routes())
        GoRoute(
          path: '/instances/:instanceId/${screen.path}',
          builder: (context, state) => screen.builder(
            context,
            instanceContext,
            {...state.pathParameters, ...state.uri.queryParameters},
          ),
        ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides,
      child: MaterialApp.router(
        routerConfig: router,
        theme: followsPlatform || brightness == Brightness.light
            ? ArrTheme.light()
            : ArrTheme.dark(trueBlack: trueBlack),
        darkTheme: followsPlatform ? ArrTheme.dark() : null,
        localizationsDelegates: const [
          SeerrLocalizations.delegate,
          ...uiLocalizationsDelegates,
        ],
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: wrap(
            display == null
                ? child!
                : DisplayFormatsScope(preferences: display, child: child!),
          ),
        ),
      ),
    ),
  );
  await settle(tester);
  return router;
}

Future<void> settle(WidgetTester tester) => tester.pumpAndSettle(
  const Duration(milliseconds: 100),
  EnginePhase.sendSemanticsUpdate,
  const Duration(seconds: 10),
);

Future<void> tapOn(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await settle(tester);
}

Finder filledButton(String label) => find.widgetWithText(FilledButton, label);

bool filledEnabled(WidgetTester tester, String label) =>
    tester.widget<FilledButton>(filledButton(label)).onPressed != null;

Finder inList(String text) =>
    find.descendant(of: find.byType(ListView), matching: find.text(text));
