// What the Seerr widget tests share: the module's screens as the app builds
// them from its routes, over recorded answers. The allow-list refuses any
// request Seerr is not meant to get.

import 'dart:async';

import 'package:core/core.dart';
import 'package:core/testing/allow_list.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seerr/seerr_module.dart';
import 'package:ui/ui.dart';

import '../allow_list.dart';
import '../contract/support.dart';

/// Holds a request in [held] until its completer is.
class HeldServer extends FakeSeerr {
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

/// As saved after a probe that found [permissions].
Instance _instance(Set<ServicePermission> permissions) {
  final saved = instance(product: Product.seerr);
  return Instance(
    id: saved.id,
    profileId: saved.profileId,
    name: saved.name,
    serviceType: saved.serviceType,
    url: saved.url,
    authKind: saved.authKind,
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

/// Opens the module's screen at [at] as the app builds it.
Future<GoRouter> openSeerr(
  WidgetTester tester,
  FakeSeerr server, {
  String at = 'seerr/discover',
  Size size = const Size(400, 2000),
  double textScale = 1,
  Brightness brightness = Brightness.light,
  Set<ServicePermission> permissions = const {ServicePermission.requestMovies},
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final instanceContext = InstanceContext(
    instance: _instance(permissions),
    http: AllowListClient(allowList, server),
    artwork: _NoArtwork(),
    navigator: _Navigator(),
    cache: _Cache(),
    logger: _Logger(),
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
      child: MaterialApp.router(
        routerConfig: router,
        theme: brightness == Brightness.light
            ? ArrTheme.light()
            : ArrTheme.dark(),
        localizationsDelegates: const [
          SeerrLocalizations.delegate,
          ...uiLocalizationsDelegates,
        ],
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
      ),
    ),
  );
  await settle(tester);
  return router;
}

/// Lets the screens settle. A screen that never does, as one that reads without
/// end, fails soon rather than after the ten minutes of frames allowed by
/// default, which take long to run.
Future<void> settle(WidgetTester tester) => tester.pumpAndSettle(
  const Duration(milliseconds: 100),
  EnginePhase.sendSemanticsUpdate,
  const Duration(seconds: 10),
);

/// Taps [finder] and lets the screens settle.
Future<void> tapOn(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await settle(tester);
}

/// The filled button that says [label].
Finder filledButton(String label) => find.widgetWithText(FilledButton, label);

/// Whether that button can be pressed.
bool filledEnabled(WidgetTester tester, String label) =>
    tester.widget<FilledButton>(filledButton(label)).onPressed != null;
