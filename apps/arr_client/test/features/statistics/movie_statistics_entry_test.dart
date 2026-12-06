library;

import 'package:arr_client/app/localization.dart';
import 'package:arr_client/app/navigation/locations.dart';
import 'package:arr_client/app/providers.dart';
import 'package:arr_client/features/calendar/today.dart';
import 'package:arr_client/features/home/service_page.dart';
import 'package:arr_client/features/statistics/movie_statistics_screen.dart';
import 'package:arr_client/features/statistics/statistics_screen.dart';
import 'package:arr_client/src/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/support.dart' show settle;
import 'movie_support.dart';
import 'support.dart';

Finder _row() => find.widgetWithText(ListTile, 'Statistics');

Future<GoRouter> _pump(WidgetTester tester, StatsHarness harness) async {
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => ServicePage(instanceId: harness.id),
      ),
      GoRoute(
        path: instanceStatisticsPath,
        builder: (context, state) => StatisticsScreen(
          instanceId: state.pathParameters['instanceId'] ?? '',
        ),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appServicesProvider.overrideWithValue(harness.app.services),
        clockProvider.overrideWithValue(() => noon),
      ],
      retry: (_, _) => null,
      child: MaterialApp.router(
        theme: ArrTheme.light(),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: router,
      ),
    ),
  );
  await settle(tester);
  await tester.pumpAndSettle();
  return router;
}

void main() {
  testWidgets('a movie service lists Statistics and the row opens it', (
    tester,
  ) async {
    final harness = await StatsHarness.start(
      tester,
      size: const Size(400, 1400),
      movies: true,
    );
    harness.server.library.items = shelf();
    final router = await _pump(tester, harness);

    expect(_row(), findsOneWidget);
    expect(tester.getSize(_row()).height, greaterThanOrEqualTo(48));
    expect(find.byIcon(Icons.insert_chart_outlined), findsOneWidget);
    await tester.tap(_row());
    await tester.pumpAndSettle();

    expect(find.byType(MovieStatisticsScreen), findsOneWidget);
    expect(find.text('Totals'), findsOneWidget);
    router.pop();
    await tester.pumpAndSettle();
    expect(find.byType(ServicePage), findsOneWidget);
    await harness.stop(tester);
  });
}
