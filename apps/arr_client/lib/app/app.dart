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
import 'providers.dart';
import 'slots/detail_refresh.dart';
import 'slots/detail_slots.dart';

/// Root widget of the running app.
class ArrClientApp extends StatefulWidget {
  const ArrClientApp({required this.services, super.key});

  /// What the app runs on. Whoever made it closes it.
  final AppServices services;

  @override
  State<ArrClientApp> createState() => _ArrClientAppState();
}

class _ArrClientAppState extends State<ArrClientApp> {
  late final GoRouter _router = createRouter(widget.services.modules);
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    widget.services.navigator.router = _router;
    unawaited(widget.services.notifications.openTaps(_openNotification));
    _lifecycle = AppLifecycleListener(
      onResume: () => unawaited(widget.services.resume()),
    );
  }

  /// Opens what a tapped notification is about above what is shown, once the
  /// app is unlocked.
  void _openNotification(String location) => unawaited(_openUnlocked(location));

  Future<void> _openUnlocked(String location) async {
    await widget.services.lock.unlocked;
    // After a frame, as the router may not have its first page yet.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_router.push<void>(location));
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  void dispose() {
    widget.services.notifications.closeTaps();
    _lifecycle.dispose();
    widget.services.navigator.router = null;
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ProviderScope(
    overrides: [appServicesProvider.overrideWithValue(widget.services)],
    // A failed read is shown, not repeated behind the user's back.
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
              // Above the navigator, so that every screen is told, and app
              // lock covers all of them.
              builder: (context, child) => LockGate(
                lock: widget.services.lock,
                // What a screen said goes when the user leaves it.
                child: ScreenMessages(
                  changes: _router.routerDelegate,
                  screen: () => (_screen(_router), profile),
                  child: ThirdPartyArtworkScope(
                    allowed: preferences.loadThirdPartyArtwork,
                    child: DetailSlotScope(
                      builder: buildDetailSlot,
                      onRefresh: (item) =>
                          ref.read(detailRefreshProvider(item).notifier).ask(),
                      child: ListDetailBackScope(child: child!),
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

/// Which screen the user is on: its path and how many pages are above the
/// first. The router's `uri` stays that of the screen beneath a pushed page, so
/// it does not tell; and a page pushed over one of the same path is another
/// screen.
(String, int) _screen(GoRouter router) {
  final configuration = router.routerDelegate.currentConfiguration;
  return (
    configuration.lastOrNull?.matchedLocation ?? configuration.uri.path,
    configuration.matches.length,
  );
}
