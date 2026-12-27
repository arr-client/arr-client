library;

import 'dart:async';

import 'package:arr_client/app/localization.dart';
import 'package:arr_client/app/providers.dart';
import 'package:arr_client/app/screens/destination_screens.dart';
import 'package:arr_client/features/home/home_body.dart';
import 'package:arr_client/features/onboarding/empty_home.dart';
import 'package:arr_client/features/onboarding/service_choices.dart';
import 'package:arr_client/src/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

final _strings = lookupAppLocalizations(const Locale('en'));

Future<TestApp> _home(
  WidgetTester tester, {
  Stream<ProfileInstances?>? saved,
  bool withService = false,
}) async {
  tester.view
    ..physicalSize = const Size(400, 800)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final app = await TestApp.start(tester);
  if (withService) await app.add(movies, 'Films');
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appServicesProvider.overrideWithValue(app.services),
        if (saved != null)
          profileInstancesProvider.overrideWith((ref) => saved),
      ],
      retry: (_, _) => null,
      child: const MaterialApp(
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: HomeScreen(),
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
  return app;
}

void main() {
  testWidgets('a failed read of the saved services says so and never '
      'welcomes', (tester) async {
    final app = await _home(
      tester,
      saved: Stream<ProfileInstances?>.error(StateError('unreadable')),
    );

    expect(find.text(_strings.loadFailed), findsOneWidget);
    expect(find.byIcon(Icons.error_outline), findsOneWidget);
    expect(find.text(_strings.emptyHomeTitle), findsNothing);
    expect(find.byType(EmptyHome), findsNothing);
    expect(find.byType(ServiceChoiceCard), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    await app.stop(tester);
  });

  testWidgets('a read of the saved services still running shows loading and '
      'never welcomes', (tester) async {
    final never = StreamController<ProfileInstances?>();
    addTearDown(never.close);
    final app = await _home(tester, saved: never.stream);

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text(_strings.emptyHomeTitle), findsNothing);
    expect(find.byType(EmptyHome), findsNothing);
    expect(find.byType(ServiceChoiceCard), findsNothing);
    expect(find.text(_strings.loadFailed), findsNothing);
    await app.stop(tester);
  });

  testWidgets('with a service saved Home shows its body and no welcome', (
    tester,
  ) async {
    final app = await _home(tester, withService: true);
    await tester.pumpAndSettle();

    expect(find.byType(HomeBody), findsOneWidget);
    expect(find.byType(EmptyHome), findsNothing);
    expect(find.text(_strings.emptyHomeTitle), findsNothing);
    expect(find.byType(ServiceChoiceCard), findsNothing);
    await app.stop(tester);
  });

  testWidgets('with no service saved Home welcomes and shows no body', (
    tester,
  ) async {
    final app = await _home(tester);
    await tester.pumpAndSettle();

    expect(find.byType(EmptyHome), findsOneWidget);
    expect(find.text(_strings.emptyHomeTitle), findsOneWidget);
    expect(find.byType(HomeBody), findsNothing);
    await app.stop(tester);
  });
}
