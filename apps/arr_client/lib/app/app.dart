import 'dart:async';

import 'package:core/core.dart';
import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../src/l10n/generated/app_localizations.dart';
import 'composition.dart';
import 'dynamic_color_support.dart';
import 'localization.dart';
import 'lock/lock_gate.dart';
import 'navigation/router.dart';
import 'navigation/shared_link_listener.dart';
import 'platform/local_network_gate.dart';
import 'providers.dart';
import 'slots/detail_refresh.dart';
import 'slots/detail_slots.dart';
import 'slots/torrent_library_slot.dart';

class ArrClientApp extends StatefulWidget {
  const ArrClientApp({required this.services, super.key});

  final AppServices services;

  @override
  State<ArrClientApp> createState() => _ArrClientAppState();
}

class _ArrClientAppState extends State<ArrClientApp> {
  late final GoRouter _router = createRouter(widget.services.modules);
  late final AppLifecycleListener _lifecycle;
  final AutoRetryGate _gate = AutoRetryGate();
  late final AutoRetryPolicy _autoRetry = AutoRetryPolicy(
    gate: _gate,
    reconnected: widget.services.connectivity.changes
        .where((status) => status.transports.isNotEmpty)
        .map((_) {}),
  );

  @override
  void initState() {
    super.initState();
    widget.services.navigator.router = _router;
    unawaited(widget.services.notifications.openTaps(_openNotification));
    _lifecycle = AppLifecycleListener(
      onResume: () => unawaited(widget.services.resume()),
    );
  }

  void _openNotification(String location) => unawaited(_openUnlocked(location));

  Future<void> _openUnlocked(String location) async {
    await widget.services.lock.unlocked;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_router.push<void>(location));
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  void dispose() {
    widget.services.notifications.closeTaps();
    _lifecycle.dispose();
    _gate.dispose();
    widget.services.navigator.router = null;
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ProviderScope(
    overrides: [appServicesProvider.overrideWithValue(widget.services)],
    retry: (_, _) => null,
    child: Consumer(
      builder: (context, ref, _) {
        final preferences = ref.watch(preferencesProvider);
        final profile = ref.watch(scopeProvider)?.profileId;
        return DynamicColorBuilder(
          builder: (light, dark) => DynamicColorSupport(
            available: light != null && dark != null,
            child: MaterialApp.router(
              theme: ArrTheme.light(
                dynamicScheme: preferences.dynamicColor ? light : null,
              ),
              darkTheme: ArrTheme.dark(
                dynamicScheme: preferences.dynamicColor ? dark : null,
                trueBlack: preferences.trueBlack,
              ),
              themeMode: switch (preferences.themeMode) {
                AppThemeMode.system => ThemeMode.system,
                AppThemeMode.light => ThemeMode.light,
                AppThemeMode.dark => ThemeMode.dark,
              },
              localizationsDelegates: appLocalizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              routerConfig: _router,
              builder: (context, child) => AutoRetryScope(
                policy: _autoRetry,
                child: SharedLinkListener(
                  router: _router,
                  child: DisplayFormatsScope(
                    preferences: preferences.display,
                    child: LockGate(
                      lock: widget.services.lock,
                      child: ScreenMessages(
                        changes: _router.routerDelegate,
                        screen: () => (_screen(_router), profile),
                        child: ThirdPartyArtworkScope(
                          allowed: preferences.loadThirdPartyArtwork,
                          child: TorrentLibraryScope(
                            host: buildTorrentLibrary,
                            child: DetailSlotScope(
                              builder: buildDetailSlot,
                              onRefresh: (item) => ref
                                  .read(detailRefreshProvider(item).notifier)
                                  .ask(),
                              child: LocalNetworkGate(
                                navigatorKey:
                                    _router.routerDelegate.navigatorKey,
                                child: ListDetailBackScope(child: child!),
                              ),
                            ),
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
      },
    ),
  );
}

(String, int) _screen(GoRouter router) {
  final configuration = router.routerDelegate.currentConfiguration;
  return (
    configuration.lastOrNull?.matchedLocation ?? configuration.uri.path,
    configuration.matches.length,
  );
}
