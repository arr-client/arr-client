library;

import 'package:arr_client/app/localization.dart';
import 'package:arr_client/app/providers.dart';
import 'package:arr_client/features/home/service_page.dart';
import 'package:arr_client/src/l10n/generated/app_localizations.dart';
import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/support.dart';

class _Board implements TorrentBoardEntry {
  @override
  ModuleRoute get torrentsRoute =>
      const ModuleRoute(instanceId: 'i', path: 'qbittorrent/torrents');

  @override
  ServiceResult<List<DownloadProgress>> progress() async => const Ok([]);
}

class _Progress implements DownloadProgressProvider {
  @override
  ServiceResult<List<DownloadProgress>> progress() async => const Ok([]);
}

class _Module extends FakeModule {
  _Module(this.entry)
    : super(
        'qbittorrent',
        offers: const {CapabilityKind.downloadProgress},
        category: ModuleCategory.downloadClient,
      );

  final DownloadProgressProvider entry;

  @override
  T? capability<T extends Capability>(InstanceContext context) {
    final Capability? found = switch (T) {
      const (DownloadProgressProvider) => entry,
      _ => null,
    };
    return found as T?;
  }
}

Future<({TestApp app, String? Function() opened})> _open(
  WidgetTester tester,
  DownloadProgressProvider entry,
) async {
  tester.view
    ..physicalSize = const Size(400, 1600)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final module = _Module(entry);
  final app = await TestApp.start(tester, modules: [module]);
  final id = await app.add(module, 'Downloads');
  String? opened;
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => ServicePage(instanceId: id),
      ),
      GoRoute(
        path: '/instances/:id/:path(.*)',
        builder: (context, state) {
          opened = state.uri.toString();
          return const Scaffold(body: Text('opened'));
        },
      ),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [appServicesProvider.overrideWithValue(app.services)],
      retry: (_, _) => null,
      child: MaterialApp.router(
        routerConfig: router,
        theme: ArrTheme.light(),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
      ),
    ),
  );
  await settle(tester);
  await tester.pumpAndSettle();
  return (app: app, opened: () => opened);
}

void main() {
  testWidgets('the service page of a torrent client opens its torrents', (
    tester,
  ) async {
    final page = await _open(tester, _Board());

    await tester.tap(find.text('Torrents'));
    await tester.pumpAndSettle();

    expect(page.opened(), '/instances/i/qbittorrent/torrents');
    await page.app.stop(tester);
  });

  testWidgets('a client without a torrent board has no such button', (
    tester,
  ) async {
    final page = await _open(tester, _Progress());

    expect(find.text('Torrents'), findsNothing);
    await page.app.stop(tester);
  });
}
