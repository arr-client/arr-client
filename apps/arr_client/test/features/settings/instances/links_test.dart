/// Linking a subtitle service to those it serves (spec FR-051).
library;

import 'package:arr_client/app/navigation/locations.dart';
import 'package:arr_client/features/settings/instances/change_instance.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/support.dart';

final _films = FakeModule('films', offers: {CapabilityKind.library});

final _shows = FakeModule(
  'shows',
  offers: {CapabilityKind.library},
  itemKind: MediaKind.series,
  category: ModuleCategory.series,
);

final _subs = FakeModule(
  'subs',
  offers: {CapabilityKind.subtitle},
  category: ModuleCategory.subtitles,
);

Future<TestApp> start(WidgetTester tester) async {
  // A phone's width, and tall enough that the list of services need not scroll.
  tester.view
    ..physicalSize = const Size(360, 2400)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  return TestApp.start(tester, modules: [_films, _shows, _subs]);
}

Future<void> openServices(WidgetTester tester, TestApp app) async {
  await app.pump(tester);
  await tester.tap(find.text('More'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Services'));
  await tester.pumpAndSettle();
}

Future<void> openMenu(WidgetTester tester, String name) async {
  await tester.tap(find.byTooltip('Options for $name'));
  await tester.pumpAndSettle();
}

Future<void> openLinks(WidgetTester tester, String name) async {
  await openMenu(tester, name);
  await tester.tap(find.text('Linked services'));
  await tester.pumpAndSettle();
}

/// The radio of the service [id], or of "None" under the heading at [group].
Finder radio(String id) => find.byKey(ValueKey(id));

Finder none(int group) =>
    find.widgetWithText(RadioListTile<String>, 'None').at(group);

Future<void> choose(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// What each group has chosen, in the order of the groups.
List<String?> chosen(WidgetTester tester) => [
  for (final group in tester.widgetList<RadioGroup<String>>(
    find.byType(RadioGroup<String>),
  ))
    group.groupValue,
];

Future<Set<String>> linked(TestApp app, String id) async => {
  for (final link in (await app.services.profiles.instance(id))!.links)
    link.instanceId,
};

void main() {
  testWidgets('only a subtitle service offers links', (tester) async {
    final app = await start(tester);
    await app.add(_films, 'Films');
    await app.add(_subs, 'Subs');
    await openServices(tester, app);

    await openMenu(tester, 'Films');
    expect(find.text('Linked services'), findsNothing);
    await tester.tapAt(Offset.zero);
    await tester.pumpAndSettle();
    await openMenu(tester, 'Subs');
    expect(find.text('Linked services'), findsOneWidget);
    await app.stop(tester);
  });

  testWidgets('nothing is linked until the user chooses it', (tester) async {
    final app = await start(tester);
    // One of each: still not guessed.
    await app.add(_films, 'Films');
    await app.add(_shows, 'Series one', enabled: false);
    final subs = await app.add(_subs, 'Subs');
    await app.add(_films, 'Elsewhere', profileId: await app.addProfile('Away'));
    await openServices(tester, app);

    await openLinks(tester, 'Subs');

    expect(chosen(tester), ['', '']);
    expect(find.text('Films'), findsOneWidget);
    expect(find.text('Series one'), findsOneWidget);
    expect(find.text('Disabled'), findsOneWidget);
    expect(find.text('Elsewhere'), findsNothing);
    // The subtitle service is not one of the choices.
    expect(find.widgetWithText(RadioListTile<String>, 'Subs'), findsNothing);
    expect(await linked(app, subs), isEmpty);
    await app.stop(tester);
  });

  testWidgets('links one of each kind, replaces and removes', (tester) async {
    final app = await start(tester);
    final films = await app.add(_films, 'Films');
    final more = await app.add(_films, 'More films');
    final shows = await app.add(_shows, 'Shows');
    final subs = await app.add(_subs, 'Subs');
    final before = (await app.services.profiles.instance(subs))!;
    await openServices(tester, app);
    await openLinks(tester, 'Subs');

    await choose(tester, radio(films));
    expect(chosen(tester), [films, '']);
    expect(await linked(app, subs), {films});

    await choose(tester, radio(shows));
    expect(await linked(app, subs), {films, shows});

    // Another movie service takes the place of the first.
    await choose(tester, radio(more));
    expect(chosen(tester), [more, shows]);
    expect(await linked(app, subs), {more, shows});

    await choose(tester, none(0));
    expect(chosen(tester), ['', shows]);
    expect(await linked(app, subs), {shows});

    // The rest of the instance is as it was.
    final after = (await app.services.profiles.instance(subs))!;
    expect(after.name, before.name);
    expect(after.url, before.url);
    expect(after.enabled, isTrue);
    expect(after.lastProbe, isNotNull);
    expect(
      (await app.services.profiles.credential(subs))?.apiKey,
      'zq-key-0123456789',
    );
    // What reads the links of the running profile has them.
    expect(
      app.services.registry.scope!
          .instance(subs)!
          .instance
          .links
          .map((link) => (link.type, link.instanceId)),
      [(InstanceLinkType.subtitlesFor, shows)],
    );

    // They are there on the next visit.
    await tester.pageBack();
    await tester.pumpAndSettle();
    await openLinks(tester, 'Subs');
    expect(chosen(tester), ['', shows]);
    await app.stop(tester);
  });

  testWidgets('another replaces a linked service that cannot be read', (
    tester,
  ) async {
    final app = await start(tester);
    final bad = await app.add(_films, 'Damaged');
    final films = await app.add(_films, 'Films');
    final subs = await app.add(_subs, 'Subs');
    await openServices(tester, app);
    await openLinks(tester, 'Subs');
    await choose(tester, radio(bad));
    await app.services.database.customStatement(
      "UPDATE instances SET auth_kind = 'x' WHERE id = ?",
      [bad],
    );
    // Written past drift, which therefore tells nobody.
    app.services.database.markTablesUpdated(app.services.database.allTables);
    await tester.pumpAndSettle();

    expect(find.text('Damaged'), findsNothing);
    await choose(tester, radio(films));

    expect(chosen(tester), [films]);
    expect(await linked(app, subs), {films});
    await app.stop(tester);
  });

  /// A series service whose probe fails with [failure], and the app with it.
  Future<(TestApp, FakeModule)> startWithBroken(
    WidgetTester tester,
    ServiceFailure failure,
  ) async {
    final broken = FakeModule(
      'broken',
      offers: {CapabilityKind.library},
      itemKind: MediaKind.series,
      category: ModuleCategory.series,
    )..failure = failure;
    tester.view
      ..physicalSize = const Size(360, 2400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final app = await TestApp.start(tester, modules: [_shows, _subs, broken]);
    return (app, broken);
  }

  testWidgets('does not offer a service whose version is not supported', (
    tester,
  ) async {
    final (app, old) = await startWithBroken(
      tester,
      const UnsupportedVersion(version: '0.9'),
    );
    await app.add(_shows, 'Shows');
    final stale = await app.add(old, 'Old shows');
    final subs = await app.add(_subs, 'Subs');
    await openServices(tester, app);
    // The probe on opening found it too old, as the add sheet knows.
    expect(find.text('Server version not supported'), findsOneWidget);

    await openLinks(tester, 'Subs');

    expect(find.text('Shows'), findsOneWidget);
    expect(find.text('Old shows'), findsNothing);
    expect(radio(stale), findsNothing);

    // One linked before it was found too old stays, said and replaceable.
    await changeInstance(
      app.services.profiles,
      subs,
      links: [
        InstanceLink(type: InstanceLinkType.subtitlesFor, instanceId: stale),
      ],
    );
    await settle(tester);
    await tester.pumpAndSettle();
    expect(radio(stale), findsOneWidget);
    expect(find.textContaining('Server version not supported'), findsOneWidget);
    expect(chosen(tester), [stale]);
    await choose(tester, none(0));
    expect(await linked(app, subs), isEmpty);
    expect(radio(stale), findsNothing);
    await app.stop(tester);
  });

  testWidgets('does not offer a service that has never been read', (
    tester,
  ) async {
    final (app, broken) = await startWithBroken(tester, const Unreachable());
    await app.add(_shows, 'Shows');
    final unread = await app.add(broken, 'Unread shows');
    final subs = await app.add(_subs, 'Subs');
    // Saved without a test, and the probe since has not been answered.
    await app.services.database.customStatement(
      'UPDATE instances SET last_probe = NULL WHERE id = ?',
      [unread],
    );
    app.services.database.markTablesUpdated(app.services.database.allTables);
    await openServices(tester, app);

    await openLinks(tester, 'Subs');

    expect(find.text('Shows'), findsOneWidget);
    expect(find.text('Unread shows'), findsNothing);

    // A link to it stays, said, and can be removed.
    await changeInstance(
      app.services.profiles,
      subs,
      links: [
        InstanceLink(type: InstanceLinkType.subtitlesFor, instanceId: unread),
      ],
    );
    await settle(tester);
    await tester.pumpAndSettle();
    expect(radio(unread), findsOneWidget);
    expect(find.textContaining('Not read yet'), findsOneWidget);
    await choose(tester, none(0));
    expect(await linked(app, subs), isEmpty);
    await app.stop(tester);
  });

  testWidgets('renaming or disabling keeps the links', (tester) async {
    final app = await start(tester);
    final films = await app.add(_films, 'Films');
    final subs = await app.add(_subs, 'Subs');
    await openServices(tester, app);
    await openLinks(tester, 'Subs');
    await choose(tester, radio(films));
    await tester.pageBack();
    await tester.pumpAndSettle();

    await openMenu(tester, 'Subs');
    await tester.tap(find.text('Disable'));
    await tester.pumpAndSettle();

    expect(await linked(app, subs), {films});
    await app.stop(tester);
  });

  testWidgets('saving the edit form keeps the links', (tester) async {
    final app = await start(tester);
    final films = await app.add(_films, 'Films');
    final subs = await app.add(_subs, 'Subs');
    await openServices(tester, app);
    await openLinks(tester, 'Subs');
    await choose(tester, radio(films));
    await tester.pageBack();
    await tester.pumpAndSettle();
    final before = (await app.services.profiles.instance(subs))!;

    await tester.tap(find.text('Subs'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Subs'),
      'Captions',
    );
    await choose(tester, find.text('Save without testing'));

    final after = (await app.services.profiles.instance(subs))!;
    expect(after.name, 'Captions');
    expect(after.updatedAt, isNot(before.updatedAt));
    expect(await linked(app, subs), {films});
    await app.stop(tester);
  });

  testWidgets('follows a linked service being removed', (tester) async {
    final app = await start(tester);
    final films = await app.add(_films, 'Films');
    final shows = await app.add(_shows, 'Shows');
    final subs = await app.add(_subs, 'Subs');
    await openServices(tester, app);
    await openLinks(tester, 'Subs');
    await choose(tester, radio(films));
    await choose(tester, radio(shows));

    await app.services.profiles.deleteInstance(films);
    await settle(tester);
    await tester.pumpAndSettle();

    expect(radio(films), findsNothing);
    expect(chosen(tester), [shows]);
    expect(await linked(app, subs), {shows});
    await app.stop(tester);
  });

  testWidgets('says when the profile has nothing to link', (tester) async {
    final app = await start(tester);
    await app.add(_subs, 'Subs');
    await openServices(tester, app);

    await openLinks(tester, 'Subs');

    expect(
      find.text('This profile has no movie or series service to link.'),
      findsOneWidget,
    );
    await app.stop(tester);
  });

  testWidgets('explains a service that is gone or takes no links', (
    tester,
  ) async {
    final app = await start(tester);
    final films = await app.add(_films, 'Films');
    await openServices(tester, app);
    final router = GoRouter.of(tester.element(find.text('Films')));

    router.go(instanceLinksLocation(films));
    await tester.pumpAndSettle();
    expect(find.text('This page does not exist.'), findsOneWidget);

    router.go(instanceLinksLocation('gone'));
    await tester.pumpAndSettle();
    expect(find.text('This service has been removed.'), findsOneWidget);
    await app.stop(tester);
  });

  testWidgets('says when a link cannot be saved', (tester) async {
    final app = await start(tester);
    final films = await app.add(_films, 'Films');
    final subs = await app.add(_subs, 'Subs');
    await openServices(tester, app);
    await openLinks(tester, 'Subs');
    await app.services.database.customStatement(
      'CREATE TRIGGER refuse BEFORE INSERT ON instance_links '
      "BEGIN SELECT RAISE(ABORT, 'refused'); END",
    );

    await choose(tester, radio(films));

    expect(
      find.text('The change could not be saved. Try again.'),
      findsOneWidget,
    );
    expect(chosen(tester), ['']);
    expect(await linked(app, subs), isEmpty);

    // And the next choice is taken.
    await app.services.database.customStatement('DROP TRIGGER refuse');
    await choose(tester, radio(films));
    expect(await linked(app, subs), {films});
    await app.stop(tester);
  });

  testWidgets('a choice made while one is saved does not undo it', (
    tester,
  ) async {
    final app = await start(tester);
    final films = await app.add(_films, 'Films');
    final shows = await app.add(_shows, 'Shows');
    final subs = await app.add(_subs, 'Subs');
    await openServices(tester, app);
    await openLinks(tester, 'Subs');

    await tester.tap(radio(films));
    await tester.tap(radio(shows));
    await tester.pumpAndSettle();

    // The second is not taken, and is seen not to be.
    expect(await linked(app, subs), {films});
    expect(chosen(tester), [films, '']);
    await app.stop(tester);
  });

  testWidgets('tells screen readers that the group titles are headings', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final app = await start(tester);
    await app.add(_films, 'Films');
    await app.add(_shows, 'Shows');
    await app.add(_subs, 'Subs');
    await openServices(tester, app);

    await openLinks(tester, 'Subs');

    for (final heading in ['Movies', 'Series']) {
      expect(
        tester.getSemantics(find.text(heading)),
        isSemantics(label: heading, isHeader: true),
      );
    }
    semantics.dispose();
    await app.stop(tester);
  });

  testWidgets('fits at twice the text size and names its choices', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final semantics = tester.ensureSemantics();
    final app = await start(tester);
    await app.add(_films, 'A service with the longest name it may');
    await app.add(_subs, 'Subs');
    await openServices(tester, app);

    await openLinks(tester, 'Subs');

    expect(tester.takeException(), isNull);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    semantics.dispose();
    await app.stop(tester);
  });
}
