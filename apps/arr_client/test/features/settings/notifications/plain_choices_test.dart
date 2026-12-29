library;

import 'dart:async';

import 'package:arr_client/app/localization.dart';
import 'package:arr_client/app/providers.dart';
import 'package:arr_client/features/settings/notifications/notification_providers.dart';
import 'package:arr_client/features/settings/notifications/notification_settings_screen.dart';
import 'package:arr_client/src/l10n/generated/app_localizations.dart';
import 'package:core/core.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/testing/text_fits.dart';
import 'package:ui/ui.dart' show ArrTheme;

import '../../../app/background/support.dart';
import '../../../app/navigation_test.dart' show open, usePhone;
import '../../../app/support.dart';

const _ready = 'Ready to watch';
const _mine = 'My requests';
const _waiting = 'Requests waiting for me';
const _downloads = 'Downloads that need a look';
const _problems = 'A service has a problem';
const _unsent = 'Requests that could not be sent';
const _troubleHeading = 'Only if something breaks';
const _more = 'More choices';
const _allowed = 'The app may show notifications';
const _refused = 'Notifications are not allowed';
const _allowButton = 'Allow notifications';
const _settingsButton = 'Open system settings';
const _failedToSave = 'The change could not be saved. Try again.';

final _requests = FakeModule('requests', offers: {CapabilityKind.request});

late TestApp _app;
late FakeNotifications _device;
late FakeCheck _check;
late FakeReports _reports;
late ReportingModule _module;

late String _shows;
late String _films;
late String _music;
late String _books;
late String _seerr;

Future<void> _start(WidgetTester tester) async {
  _device = FakeNotifications();
  _check = FakeCheck();
  _reports = FakeReports();
  _module = ReportingModule(_reports);
  _app = await TestApp.start(
    tester,
    modules: [_module, _requests, downloads],
    notifications: _device,
    periodicCheck: _check,
  );
}

Future<void> _fiveServices(WidgetTester tester) async {
  await _start(tester);
  _shows = await _app.add(_module, 'Shows');
  _films = await _app.add(_module, 'Films');
  _music = await _app.add(_module, 'Music');
  _books = await _app.add(_module, 'Books');
  _seerr = await _app.add(_requests, 'Seerr');
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
  await settle(tester);
}

Future<void> _open(WidgetTester tester) async {
  await _app.pump(tester);
  await open(tester, 'More');
  await _tap(tester, find.text('Settings'));
  await _tap(tester, find.text('Notifications'));
}

Future<void> _openTall(WidgetTester tester) async {
  usePhone(tester, const Size(400, 4000));
  await _open(tester);
}

Finder _switch(String title) => find.widgetWithText(SwitchListTile, title);

bool _isOn(WidgetTester tester, String title) =>
    tester.widget<SwitchListTile>(_switch(title)).value;

String _subtitle(WidgetTester tester, String title) =>
    (tester.widget<SwitchListTile>(_switch(title)).subtitle! as Text).data!;

Future<Map<String, Set<NotificationEventType>>> _stored() async {
  final engine = _app.services.notifications.engine;
  final stored = <String, Set<NotificationEventType>>{};
  for (final id in [_shows, _films, _music, _books, _seerr]) {
    final types = await engine.subscribed(id);
    if (types.isNotEmpty) stored[id] = types;
  }
  return stored;
}

Future<void> _subscribe(String id, NotificationEventType type) => _app
    .services
    .notifications
    .engine
    .subscribe(_app.services.registry.scope!.instance(id)!, type);

Future<void> _settle(WidgetTester tester) async {
  await tester.pumpAndSettle();
  await settle(tester);
}

Future<void> _pumpScreen(WidgetTester tester, TextDirection direction) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [appServicesProvider.overrideWithValue(_app.services)],
      retry: (_, _) => null,
      child: MaterialApp(
        theme: ArrTheme.light(),
        darkTheme: ArrTheme.dark(),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) =>
            Directionality(textDirection: direction, child: child!),
        home: const NotificationSettingsScreen(),
      ),
    ),
  );
  await _settle(tester);
}

void _expectNoOverflowOrCutText(WidgetTester tester) {
  final texts = find.descendant(
    of: find.descendant(
      of: find.byType(NotificationSettingsScreen),
      matching: find.byType(ListView),
    ),
    matching: find.byType(RichText),
  );
  expectTextFits(texts);
  for (final element in texts.evaluate()) {
    final paragraph = element.renderObject! as RenderParagraph;
    expect(
      paragraph.didExceedMaxLines,
      isFalse,
      reason: '"${paragraph.text.toPlainText()}" is cut off by a line limit',
    );
  }
  expect(tester.takeException(), isNull);
}

Future<void> _checkTextThroughout(WidgetTester tester) async {
  final target = find
      .descendant(
        of: find.byType(NotificationSettingsScreen),
        matching: find.byType(Scrollable),
      )
      .first;
  ScrollPosition position() => tester.state<ScrollableState>(target).position;
  position().jumpTo(position().minScrollExtent);
  await tester.pumpAndSettle();
  for (var page = 0; page < 200; page++) {
    _expectNoOverflowOrCutText(tester);
    final before = position().pixels;
    await tester.drag(target, const Offset(0, -200));
    await tester.pumpAndSettle();
    if (position().pixels == before) {
      _expectNoOverflowOrCutText(tester);
      return;
    }
  }
  fail('The screen did not end within 200 pages');
}

void main() {
  testWidgets('with five services at most three plain switches show, all off, '
      'and nothing is subscribed or asked', (tester) async {
    await _fiveServices(tester);
    _device.isAllowed = true;
    await _openTall(tester);

    expect(find.byType(SwitchListTile), findsNWidgets(3));
    for (final title in [_ready, _mine, _waiting]) {
      expect(_isOn(tester, title), isFalse, reason: title);
    }
    expect(
      [
        for (final element in find.byType(SwitchListTile).evaluate())
          ((element.widget as SwitchListTile).title! as Text).data,
      ],
      [_ready, _mine, _waiting],
    );
    expect(_subtitle(tester, _ready), 'Shows, Films, Music, Books');
    expect(_subtitle(tester, _mine), 'Seerr');
    expect(_subtitle(tester, _waiting), 'Seerr');
    expect(find.textContaining('imported'), findsNothing);
    expect(find.textContaining('Health problem'), findsNothing);
    expect(find.textContaining('Item imported'), findsNothing);
    expect(find.text(_troubleHeading), findsOneWidget);
    expect(find.text(_more), findsOneWidget);
    expect(await _stored(), isEmpty);
    expect(_device.requests, 0);
    expect(_check.isScheduled, isFalse);
    expect(find.text(_allowed), findsNothing);
    expect(find.text(_refused), findsNothing);
    await _app.stop(tester);
  });

  testWidgets('trouble and the by-service switches are collapsed and off', (
    tester,
  ) async {
    await _fiveServices(tester);
    await _openTall(tester);

    for (final title in [_downloads, _problems, _unsent]) {
      expect(find.text(title), findsNothing, reason: title);
    }
    expect(find.text('Quiet: no sound and no pop-up.'), findsNothing);
    for (final name in ['Shows', 'Films', 'Music', 'Books', 'Seerr']) {
      expect(find.byKey(ValueKey(name)), findsNothing);
    }
    for (final id in [_shows, _films, _music, _books, _seerr]) {
      expect(find.byKey(ValueKey(id)), findsNothing, reason: id);
    }

    await _tap(tester, find.text(_troubleHeading));

    expect(find.text('Quiet: no sound and no pop-up.'), findsOneWidget);
    for (final title in [_downloads, _problems, _unsent]) {
      expect(_isOn(tester, title), isFalse, reason: title);
    }
    expect(_subtitle(tester, _downloads), 'Shows, Films, Music, Books');
    expect(_subtitle(tester, _problems), 'Shows, Films, Music, Books');
    expect(_subtitle(tester, _unsent), 'Seerr');

    await _tap(tester, find.text(_troubleHeading));
    expect(find.text(_downloads), findsNothing);
    expect(await _stored(), isEmpty);
    await _app.stop(tester);
  });

  testWidgets('the by-service switches open under More choices', (
    tester,
  ) async {
    await _fiveServices(tester);
    await _openTall(tester);

    await _tap(tester, find.text(_more));

    for (final id in [_shows, _films, _music, _books, _seerr]) {
      expect(find.byKey(ValueKey(id)), findsOneWidget, reason: id);
    }
    expect(find.text('Something is ready to watch'), findsNWidgets(4));
    expect(find.text('A service reports a problem'), findsNWidgets(4));
    expect(find.textContaining('Item imported'), findsNothing);
    expect(find.textContaining('Health problem'), findsNothing);
    await _app.stop(tester);
  });

  final everyOffering = <(String, NotificationEventType, bool)>[
    (_ready, NotificationEventType.imported, true),
    (_mine, NotificationEventType.ownRequestUpdate, false),
    (_waiting, NotificationEventType.pendingRequest, false),
    (_downloads, NotificationEventType.downloadProblem, true),
    (_problems, NotificationEventType.healthIssue, true),
    (_unsent, NotificationEventType.failedRequest, false),
  ];
  for (final (title, type, reporting) in everyOffering) {
    testWidgets(
      '"$title" subscribes exactly ${type.name} on every service that '
      'offers it, and turning it off removes exactly that',
      (tester) async {
        await _fiveServices(tester);
        _device
          ..isAllowed = false
          ..answer = true;
        await _openTall(tester);
        if (type.isTrouble) await _tap(tester, find.text(_troubleHeading));
        final offering = reporting
            ? [_shows, _films, _music, _books]
            : [_seerr];

        await _tap(tester, _switch(title));

        expect(await _stored(), {
          for (final id in offering) id: {type},
        });
        expect(_isOn(tester, title), isTrue);
        expect(_device.requests, 1);
        expect(find.text(_allowed), findsOneWidget);
        expect(_check.isScheduled, isTrue);
        for (final other in everyOffering) {
          if (other.$1 != title && _switch(other.$1).evaluate().isNotEmpty) {
            expect(_isOn(tester, other.$1), isFalse, reason: other.$1);
          }
        }

        await _tap(tester, _switch(title));

        expect(await _stored(), isEmpty);
        expect(_isOn(tester, title), isFalse);
        expect(_device.requests, 1, reason: 'turning off asks nothing');
        expect(_check.isScheduled, isFalse);
        await _app.stop(tester);
      },
    );
  }

  testWidgets('turning off removes only what the choice covers', (
    tester,
  ) async {
    await _fiveServices(tester);
    await _subscribe(_shows, NotificationEventType.healthIssue);
    await _subscribe(_films, NotificationEventType.downloadProblem);
    await _subscribe(_seerr, NotificationEventType.pendingRequest);
    await _openTall(tester);

    await _tap(tester, _switch(_ready));
    expect(await _stored(), {
      _shows: {
        NotificationEventType.healthIssue,
        NotificationEventType.imported,
      },
      _films: {
        NotificationEventType.downloadProblem,
        NotificationEventType.imported,
      },
      _music: {NotificationEventType.imported},
      _books: {NotificationEventType.imported},
      _seerr: {NotificationEventType.pendingRequest},
    });

    await _tap(tester, _switch(_ready));
    expect(await _stored(), {
      _shows: {NotificationEventType.healthIssue},
      _films: {NotificationEventType.downloadProblem},
      _seerr: {NotificationEventType.pendingRequest},
    });
    expect(_isOn(tester, _waiting), isTrue);
    await _app.stop(tester);
  });

  testWidgets('some services on shows the switch on, with who is on and off, '
      'and turning one service off keeps the rest', (tester) async {
    await _fiveServices(tester);
    await _openTall(tester);
    await _tap(tester, _switch(_ready));
    expect(
      _subtitle(tester, _ready),
      'Shows, Films, Music, Books. Tap to turn it off.',
    );

    await _tap(tester, find.text(_more));
    await _tap(
      tester,
      find.descendant(
        of: find.byKey(ValueKey(_films)),
        matching: find.widgetWithText(
          SwitchListTile,
          'Something is ready to watch',
        ),
      ),
    );

    expect(await _stored(), {
      _shows: {NotificationEventType.imported},
      _music: {NotificationEventType.imported},
      _books: {NotificationEventType.imported},
    });
    expect(_isOn(tester, _ready), isTrue);
    expect(
      _subtitle(tester, _ready),
      'On for Shows, Music, Books. Off for Films. '
      'Tap to turn it on for Films too.',
    );

    await _tap(tester, _switch(_ready));

    expect(await _stored(), {
      for (final id in [_shows, _films, _music, _books])
        id: {NotificationEventType.imported},
    });
    expect(_isOn(tester, _ready), isTrue);
    expect(
      _subtitle(tester, _ready),
      'Shows, Films, Music, Books. Tap to turn it off.',
    );

    await _tap(tester, _switch(_ready));

    expect(await _stored(), isEmpty);
    expect(_isOn(tester, _ready), isFalse);
    expect(_subtitle(tester, _ready), 'Shows, Films, Music, Books');
    await _app.stop(tester);
  });

  testWidgets('one service on from before reads as partly on, and turning on '
      'by service reads back as on', (tester) async {
    await _fiveServices(tester);
    await _subscribe(_music, NotificationEventType.imported);
    await _openTall(tester);

    expect(_isOn(tester, _ready), isTrue);
    expect(
      _subtitle(tester, _ready),
      'On for Music. Off for Shows, Films, Books. '
      'Tap to turn it on for Shows, Films, Books too.',
    );
    expect(_isOn(tester, _mine), isFalse);

    await _tap(tester, _switch(_ready));

    expect(await _stored(), {
      for (final id in [_shows, _films, _music, _books])
        id: {NotificationEventType.imported},
    });
    expect(
      _subtitle(tester, _ready),
      'Shows, Films, Music, Books. Tap to turn it off.',
    );
    expect(_device.requests, 1);
    await _app.stop(tester);
  });

  testWidgets('a change that cannot be saved is said and leaves it off', (
    tester,
  ) async {
    await _fiveServices(tester);
    await _app.services.database.customStatement(
      'CREATE TRIGGER refuse BEFORE INSERT ON notification_subscriptions '
      "BEGIN SELECT RAISE(ABORT, 'refused'); END",
    );
    await _openTall(tester);

    await _tap(tester, _switch(_ready));

    expect(find.text(_failedToSave), findsOneWidget);
    expect(_isOn(tester, _ready), isFalse);
    expect(await _stored(), isEmpty);
    await _app.stop(tester);
  });

  testWidgets('a service that cannot be subscribed undoes what was added', (
    tester,
  ) async {
    await _fiveServices(tester);
    await _subscribe(_seerr, NotificationEventType.pendingRequest);
    await _app.services.database.customStatement(
      'CREATE TRIGGER refuse BEFORE INSERT ON notification_subscriptions '
      "WHEN NEW.instance_id = '$_books' "
      "BEGIN SELECT RAISE(ABORT, 'refused'); END",
    );
    await _openTall(tester);

    await _tap(tester, _switch(_ready));

    expect(find.text(_failedToSave), findsOneWidget);
    expect(_isOn(tester, _ready), isFalse);
    expect(await _stored(), {
      _seerr: {NotificationEventType.pendingRequest},
    });
    await _app.stop(tester);
  });

  testWidgets('a refused permission is said, the choice kept and settings '
      'offered', (tester) async {
    await _fiveServices(tester);
    _device
      ..isAllowed = false
      ..answer = false;
    await _openTall(tester);
    expect(find.text(_refused), findsOneWidget);
    expect(find.text(_allowButton), findsNothing);

    await _tap(tester, _switch(_ready));

    expect(_device.requests, 1);
    expect(_isOn(tester, _ready), isTrue);
    expect(
      (await _stored()).keys,
      unorderedEquals([_shows, _films, _music, _books]),
    );
    expect(find.text(_refused), findsOneWidget);
    expect(find.text(_allowButton), findsOneWidget);
    expect(find.text(_settingsButton), findsOneWidget);
    expect(find.text(_allowed), findsNothing);
    await _app.stop(tester);
  });

  testWidgets('the permission line shows once something is on and allowed', (
    tester,
  ) async {
    await _fiveServices(tester);
    _device.isAllowed = true;
    await _subscribe(_films, NotificationEventType.imported);
    await _openTall(tester);

    expect(find.text(_allowed), findsOneWidget);
    await _app.stop(tester);
  });

  testWidgets('only the services that are on and offer something are named', (
    tester,
  ) async {
    await _start(tester);
    await _app.add(_requests, 'Seerr');
    await _app.add(downloads, 'Torrents');
    await _app.add(_module, 'Resting', enabled: false);
    final away = await _app.addProfile('Away');
    await _app.add(_module, 'Cabin', profileId: away);
    await _openTall(tester);

    expect(find.byType(SwitchListTile), findsNWidgets(2));
    expect(_switch(_ready), findsNothing);
    expect(_subtitle(tester, _mine), 'Seerr');
    expect(_subtitle(tester, _waiting), 'Seerr');
    await _tap(tester, find.text(_troubleHeading));
    expect(find.byType(SwitchListTile), findsNWidgets(3));
    expect(_switch(_unsent), findsOneWidget);
    expect(_switch(_downloads), findsNothing);
    expect(_switch(_problems), findsNothing);
    for (final name in ['Torrents', 'Resting', 'Cabin']) {
      expect(find.textContaining(name), findsNothing, reason: name);
    }
    await _app.stop(tester);
  });

  testWidgets('with nothing to offer there are no choices and no sections', (
    tester,
  ) async {
    await _start(tester);
    await _app.add(downloads, 'Torrents');
    await _openTall(tester);

    expect(find.byType(SwitchListTile), findsNothing);
    expect(find.text(_troubleHeading), findsNothing);
    expect(find.text(_more), findsNothing);
    expect(find.textContaining('has anything to notify'), findsOneWidget);
    await _app.stop(tester);
  });

  testWidgets('a service reached later is offered while the screen is open', (
    tester,
  ) async {
    await _start(tester);
    await _app.add(_requests, 'Seerr');
    await _openTall(tester);
    expect(_switch(_ready), findsNothing);

    await _app.add(_module, 'Films');
    await _settle(tester);

    expect(_isOn(tester, _ready), isFalse);
    expect(_subtitle(tester, _ready), 'Films');
    await _app.stop(tester);
  });

  testWidgets('delivery is explained below the choices', (tester) async {
    await _fiveServices(tester);
    await _openTall(tester);

    expect(
      tester.getTopLeft(find.text('How notifications arrive')).dy,
      greaterThan(tester.getTopLeft(find.text(_more)).dy),
    );
    expect(find.textContaining('at most every 15 minutes'), findsOneWidget);
    await _app.stop(tester);
  });

  testWidgets('a read that fails is said with a retry, and recovers', (
    tester,
  ) async {
    await _fiveServices(tester);
    await _app.services.database.customStatement(
      'ALTER TABLE notification_subscriptions RENAME TO moved_subscriptions',
    );
    await _openTall(tester);

    expect(find.byType(SwitchListTile), findsNothing);
    expect(find.text('Retry'), findsOneWidget);
    expect(
      find.textContaining('could not read its saved data'),
      findsOneWidget,
    );

    await _app.services.database.customStatement(
      'ALTER TABLE moved_subscriptions RENAME TO notification_subscriptions',
    );
    await _tap(tester, find.text('Retry'));

    expect(find.text('Retry'), findsNothing);
    expect(_switch(_ready), findsOneWidget);
    await _app.stop(tester);
  });

  testWidgets('the screen says it is loading before the choices are known', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _fiveServices(tester);
    usePhone(tester, const Size(400, 2400));
    final never = StreamController<Map<String, Set<NotificationEventType>>>();
    addTearDown(never.close);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appServicesProvider.overrideWithValue(_app.services),
          notificationSubscriptionsProvider.overrideWith((ref) => never.stream),
        ],
        retry: (_, _) => null,
        child: const MaterialApp(
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: NotificationSettingsScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byType(SwitchListTile), findsNothing);
    expect(find.textContaining('could not read its saved data'), findsNothing);
    expect(find.bySemanticsLabel('Loading'), findsWidgets);
    semantics.dispose();
    await _app.stop(tester);
  });

  testWidgets('each plain switch is one labelled toggle for a screen reader, '
      'saying which services', (tester) async {
    final semantics = tester.ensureSemantics();
    await _fiveServices(tester);
    await _subscribe(_music, NotificationEventType.imported);
    await _openTall(tester);

    final partly = tester.getSemantics(_switch(_ready));
    expect(
      partly,
      isSemantics(hasToggledState: true, isToggled: true, hasTapAction: true),
    );
    expect(partly.label, contains(_ready));
    expect(
      partly.label,
      contains('On for Music. Off for Shows, Films, Books. Tap to turn'),
    );

    final off = tester.getSemantics(_switch(_mine));
    expect(
      off,
      isSemantics(hasToggledState: true, isToggled: false, hasTapAction: true),
    );
    expect(off.label, contains(_mine));
    expect(off.label, contains('Seerr'));

    await _tap(tester, find.text(_troubleHeading));
    final trouble = tester.getSemantics(_switch(_problems));
    expect(
      trouble,
      isSemantics(hasToggledState: true, isToggled: false, hasTapAction: true),
    );
    expect(trouble.label, contains(_problems));
    semantics.dispose();
    await _app.stop(tester);
  });

  testWidgets('every switch and both disclosures are at least 48 dp high', (
    tester,
  ) async {
    await _fiveServices(tester);
    await _openTall(tester);

    void expectHeaders(String state) {
      for (final heading in [_troubleHeading, _more]) {
        final header = find
            .descendant(
              of: find.widgetWithText(ExpansionTile, heading),
              matching: find.byType(ListTile),
            )
            .first;
        final size = tester.getSize(header);
        expect(
          size.height,
          greaterThanOrEqualTo(48),
          reason: '$heading $state',
        );
        expect(size.width, greaterThanOrEqualTo(48), reason: '$heading $state');
      }
    }

    expectHeaders('closed');
    await _tap(tester, find.text(_troubleHeading));
    await _tap(tester, find.text(_more));
    expectHeaders('open');

    for (final title in [_ready, _mine, _waiting, _downloads, _problems]) {
      final size = tester.getSize(_switch(title));
      expect(size.height, greaterThanOrEqualTo(48), reason: title);
      expect(size.width, greaterThanOrEqualTo(48), reason: title);
    }
    await _app.stop(tester);
  });

  testWidgets('two taps before the switch has moved subscribe once and ask '
      'once', (tester) async {
    await _fiveServices(tester);
    _device
      ..isAllowed = false
      ..answer = true;
    await _openTall(tester);
    final before = _reports.reads;

    await tester.tap(_switch(_ready));
    await tester.tap(_switch(_ready));
    await _settle(tester);

    expect(_device.requests, 1);
    expect(_reports.reads - before, 4);
    expect(await _stored(), {
      for (final id in [_shows, _films, _music, _books])
        id: {NotificationEventType.imported},
    });
    expect(_isOn(tester, _ready), isTrue);
    expect(find.byType(SnackBar), findsNothing);
    await _app.stop(tester);
  });

  testWidgets('off again while the services are still being asked stays off', (
    tester,
  ) async {
    await _fiveServices(tester);
    _reports.imported(_shows, 'Old');
    await _openTall(tester);
    final gate = _reports.gate = Completer<void>();

    await _tap(tester, _switch(_ready));
    expect(_isOn(tester, _ready), isTrue);
    await _tap(tester, _switch(_ready));
    expect(_isOn(tester, _ready), isFalse);

    gate.complete();
    await _settle(tester);

    expect(_isOn(tester, _ready), isFalse);
    expect(await _stored(), isEmpty);
    expect(find.byType(SnackBar), findsNothing);
    await _app.stop(tester);
  });

  for (final direction in TextDirection.values) {
    testWidgets('the margins are the same on both sides in $direction, and '
        'the switch is at the end', (tester) async {
      await _fiveServices(tester);
      usePhone(tester, const Size(400, 4000));
      await _pumpScreen(tester, direction);

      final title = find.text(_ready);
      final inset = switch (direction) {
        TextDirection.ltr => tester.getTopLeft(title).dx,
        TextDirection.rtl => 400 - tester.getTopRight(title).dx,
      };
      expect(inset, 16);
      for (final heading in [_troubleHeading, _more]) {
        final at = switch (direction) {
          TextDirection.ltr => tester.getTopLeft(find.text(heading)).dx,
          TextDirection.rtl => 400 - tester.getTopRight(find.text(heading)).dx,
        };
        expect(at, 16, reason: heading);
      }
      final thumb = tester.getCenter(find.byType(Switch).first).dx;
      expect(
        direction == TextDirection.ltr ? thumb > 200 : thumb < 200,
        isTrue,
      );
      await _app.stop(tester);
    });
  }

  for (final (width, margin) in [
    (400.0, 16.0),
    (700.0, 24.0),
    (1000.0, 80.0),
    (1400.0, 280.0),
  ]) {
    testWidgets('on a ${width.round()} dp screen the choices and the sections '
        'start at the shared page margin', (tester) async {
      await _fiveServices(tester);
      usePhone(tester, Size(width, 4000));
      await _pumpScreen(tester, TextDirection.ltr);

      for (final text in [_ready, _mine, _troubleHeading, _more]) {
        expect(tester.getTopLeft(find.text(text)).dx, margin, reason: text);
      }
      await _app.stop(tester);
    });
  }

  testWidgets('right to left reads whole at 320 dp and 300% text', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    useTextScale(tester, 3);
    await _fiveServices(tester);
    await _subscribe(_music, NotificationEventType.imported);
    usePhone(tester, const Size(320, 640));
    await _pumpScreen(tester, TextDirection.rtl);
    await tester.scrollUntilVisible(
      find.text(_troubleHeading),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await _tap(tester, find.text(_troubleHeading));
    await tester.scrollUntilVisible(
      find.text(_more),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await _tap(tester, find.text(_more));

    await _checkTextThroughout(tester);
    await expectAccessibleThroughout(tester, pages: 200);
    semantics.dispose();
    await _app.stop(tester);
  });

  for (final scale in [1.0, 1.5, 2.0, 2.5, 3.0]) {
    testWidgets('fits at 320 dp with text at ${(scale * 100).round()}%, in '
        'light, dark and true black', (tester) async {
      final semantics = tester.ensureSemantics();
      useTextScale(tester, scale);
      await _fiveServices(tester);
      await _subscribe(_music, NotificationEventType.imported);
      _device.isAllowed = false;
      usePhone(tester, const Size(320, 640));
      await _app.pump(tester);
      await open(tester, 'More');
      await _tap(tester, find.text('Settings'));
      await tester.scrollUntilVisible(
        find.text('Notifications'),
        200,
        scrollable: find.byType(Scrollable).last,
        maxScrolls: 200,
      );
      await _tap(tester, find.text('Notifications'));
      await tester.scrollUntilVisible(
        find.text(_troubleHeading),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await _tap(tester, find.text(_troubleHeading));
      await tester.scrollUntilVisible(
        find.text(_more),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await _tap(tester, find.text(_more));

      await _checkTextThroughout(tester);
      await expectAccessibleThroughout(tester, pages: 200);
      await _checkTextThroughout(tester);
      semantics.dispose();
      await _app.stop(tester);
    });
  }
}
