library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/support.dart';
import '../discover/support.dart' show FakeSeerr, pageOf, title;
import 'services_strip_test.dart' show noon;
import 'support.dart';

const _offers = {
  CapabilityKind.calendar,
  CapabilityKind.health,
  CapabilityKind.queue,
  CapabilityKind.wanted,
  CapabilityKind.library,
  CapabilityKind.lookup,
  CapabilityKind.history,
};

class _SeerrModule extends FakeModule {
  _SeerrModule(this.seerr)
    : super(
        'seerr',
        offers: {CapabilityKind.discovery},
        category: ModuleCategory.requests,
      );

  final FakeSeerr seerr;

  @override
  T? capability<T extends Capability>(InstanceContext context) {
    final Capability? found = switch (T) {
      const (DiscoveryProvider) => seerr..instanceId = context.instance.id,
      _ => null,
    };
    return found as T?;
  }
}

Future<HomeHarness> _open(
  WidgetTester tester, {
  required int saved,
  double textScale = 1,
  bool trueBlack = false,
  FakeSeerr? server,
}) async {
  final seerr = server ?? FakeSeerr()
    ..pages[DiscoveryCategory.trending] = pageOf([
      title(1, name: 'Fresh Show'),
    ]);
  final module = _SeerrModule(seerr);
  final home = await HomeHarness.start(
    tester,
    now: noon,
    offers: _offers,
    extra: [module],
  );
  final id = await home.app.add(module, 'Requests');
  final profile = await home.app.activeProfile;
  await home.app.services.preferences.saveSavedTitles(profile, [
    for (var n = 0; n < saved; n++)
      SavedTitle(
        serviceId: id,
        mediaType: DiscoveryMediaType.movie,
        tmdbId: 50 + n,
        title: 'Kept Film $n',
        year: 2023,
      ),
  ]);
  await home.pump(tester, textScale: textScale, trueBlack: trueBlack);
  await tester.pumpAndSettle();
  await tester.pump(const Duration(milliseconds: 100));
  return home;
}

Future<void> _finish(WidgetTester tester, HomeHarness home) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 300)),
  );
  await tester.pump();
  await tester.pump(const Duration(seconds: 11));
  await home.app.stop(tester);
}

void main() {
  testWidgets('Home shows the Saved for later rail when there are entries', (
    tester,
  ) async {
    final home = await _open(tester, saved: 2);

    expect(find.text('Saved for later'), findsOneWidget);
    expect(find.text('Kept Film 0'), findsWidgets);
    expect(find.text('Kept Film 1'), findsWidgets);
    expect(
      find.text(
        'Kept on this device only, for this profile. Never sent anywhere.',
      ),
      findsOneWidget,
    );
    expect(
      tester.getTopLeft(find.text('Saved for later')).dy,
      lessThan(tester.getTopLeft(find.text('Trending now')).dy),
    );
    await _finish(tester, home);
  });

  testWidgets('a pull on Home reads the standing of the saved posters again', (
    tester,
  ) async {
    final seerr = FakeSeerr()
      ..pages[DiscoveryCategory.trending] = pageOf([
        title(1, name: 'Fresh Show'),
      ]);
    final home = await _open(tester, saved: 1, server: seerr);
    expect(seerr.count('detail 50'), 1);

    unawaited(
      tester.state<RefreshIndicatorState>(find.byType(RefreshIndicator)).show(),
    );
    await tester.pumpAndSettle();

    expect(seerr.count('detail 50'), 2);
    await _finish(tester, home);
  });

  testWidgets('a pull on Home clears the line about a removed poster', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final home = await _open(tester, saved: 2);
    final node = find.semantics.byPredicate(
      (node) =>
          node.label.startsWith('Kept Film 0') &&
          (node.getSemanticsData().customSemanticsActionIds?.isNotEmpty ??
              false),
    );
    final data = node.evaluate().first.getSemanticsData();
    final remove = (data.customSemanticsActionIds ?? const <int>[]).firstWhere(
      (id) => CustomSemanticsAction.getAction(id)!.label == 'Remove from saved',
    );

    tester.semantics.performAction(
      node,
      SemanticsAction.customAction,
      args: remove,
    );
    await tester.pumpAndSettle();
    const line = 'Kept Film 0 removed from saved.';
    expect(find.text(line), findsOneWidget);

    unawaited(
      tester.state<RefreshIndicatorState>(find.byType(RefreshIndicator)).show(),
    );
    await tester.pumpAndSettle();

    expect(find.text(line), findsNothing);
    expect(find.text('Kept Film 1'), findsWidgets);
    semantics.dispose();
    await _finish(tester, home);
  });

  testWidgets('Home leaves the rail out when nothing is saved', (tester) async {
    final home = await _open(tester, saved: 0);

    expect(find.text('Saved for later'), findsNothing);
    expect(find.textContaining('saved'), findsNothing);
    expect(find.byType(PosterRail), findsWidgets);
    await _finish(tester, home);
  });

  testWidgets('Home keeps the rail on a narrow screen at the largest text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 900);
    addTearDown(tester.view.reset);
    final home = await _open(tester, saved: 2, textScale: 3);

    expect(tester.takeException(), isNull);
    expect(find.text('Saved for later'), findsOneWidget);
    await _finish(tester, home);
  });
}
