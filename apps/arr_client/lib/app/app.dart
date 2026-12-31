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
import 'navigation/shortcut_navigation.dart';
import 'platform/home_widget.dart';
import 'platform/launcher_shortcuts.dart';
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
  late final StreamSubscription<LauncherShortcut> _shortcuts;
  late final StreamSubscription<String> _widgetOpened;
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
    _shortcuts = widget.services.shortcuts.opened.listen(_openShortcut);
    unawaited(_openFirstShortcut());
    _widgetOpened = widget.services.homeWidget.opened.listen(
      _openUnlockedRoute,
    );
    unawaited(_openFirstWidgetRoute());
    _lifecycle = AppLifecycleListener(
      onResume: () => unawaited(widget.services.resume()),
    );
  }

  void _openUnlockedRoute(String route) {
    if (widgetRouteOf(route) case final safe?) unawaited(_openUnlocked(safe));
  }

  Future<void> _openFirstWidgetRoute() async {
    if (await widget.services.homeWidget.initialRoute() case final route?) {
      _openUnlockedRoute(route);
    }
  }

  void _openNotification(String location) => unawaited(_openUnlocked(location));

  Future<void> _openUnlocked(String location) async {
    await widget.services.lock.unlocked;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_router.push<void>(location));
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  Future<void> _openFirstShortcut() async {
    if (await widget.services.shortcuts.initial() case final shortcut?) {
      _openShortcut(shortcut);
    }
  }

  void _openShortcut(LauncherShortcut shortcut) =>
      unawaited(_openShortcutUnlocked(shortcut));

  Future<void> _openShortcutUnlocked(LauncherShortcut shortcut) async {
    await widget.services.lock.unlocked;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) openShortcut(_router, shortcut);
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  void dispose() {
    unawaited(_shortcuts.cancel());
    unawaited(_widgetOpened.cancel());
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
                          child: TextSharerScope(
                            sharer: widget.services.sharer,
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
