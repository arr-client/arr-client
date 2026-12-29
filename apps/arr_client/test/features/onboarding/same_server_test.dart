library;

import 'package:arr_client/app/localization.dart';
import 'package:arr_client/app/modules.dart';
import 'package:arr_client/app/navigation/locations.dart';
import 'package:arr_client/app/navigation/router.dart';
import 'package:arr_client/app/providers.dart';
import 'package:arr_client/features/onboarding/same_server.dart';
import 'package:arr_client/src/l10n/generated/app_localizations.dart';
import 'package:core/core.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/support.dart';
import '../../text_fits.dart';

class _Service extends FakeModule {
  _Service(super.id, this.name, this.port, [this.place])
    : super(offers: {CapabilityKind.library});

  final String name;
  final int port;
  final ApiKeyPlace? place;

  @override
  ModuleDescriptor get descriptor => ModuleDescriptor(
    displayName: name,
    icon: Icons.dns,
    category: ModuleCategory.movies,
    authKinds: const [AuthKind.apiKey],
    apiKeyHeader: const ApiKeyHeader('X-Api-Key'),
    defaultPort: port,
    apiKeyPlace: place,
    minimumVersion: '1',
    testedVersion: '1',
  );
}

const _security = ApiKeyPlace.settingsGeneralSecurity;

final _sonarr = _Service('sonarr', 'Sonarr', 8989, _security);
final _radarr = _Service('radarr', 'Radarr', 7878, _security);
final _lidarr = _Service('lidarr', 'Lidarr', 8686, _security);
final _readarr = _Service('readarr', 'Readarr', 8787, _security);
final _prowlarr = _Service('prowlarr', 'Prowlarr', 9696, _security);
final _bazarr = _Service('bazarr', 'Bazarr', 6767, _security);
final _seerr = _Service('seerr', 'Seerr', 5055, ApiKeyPlace.settingsGeneral);
final _qbittorrent = _Service('qbittorrent', 'qBittorrent', 8080);

final _all = [
  _sonarr,
  _radarr,
  _lidarr,
  _readarr,
  _prowlarr,
  _bazarr,
  _seerr,
  _qbittorrent,
];

class _Rig {
  _Rig(this.app, this.router);

  final TestApp app;
  final GoRouter router;
}

Future<void> _save(_Rig rig, _Service module, String name, String url) async {
  final added = await rig.app.services.profiles.addInstance(
    await rig.app.activeProfile,
    InstanceDraft(
      name: name,
      serviceType: module.id,
      url: Uri.parse(url),
      authKind: AuthKind.apiKey,
      probe: module.snapshot,
    ),
    credential: const Credential(apiKey: 'zq-key-0123456789'),
  );
  expect(added, isA<Ok<Instance, RuleViolation>>());
  await rig.app.services.registry.refresh();
}

Future<_Rig> _start(
  WidgetTester tester, {
  List<(_Service, String, String)> saved = const [],
  double width = 400,
  double textScale = 1,
  ThemeMode themeMode = ThemeMode.light,
  bool trueBlack = false,
  bool rtl = false,
}) async {
  tester.view.physicalSize = Size(width, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final app = await TestApp.start(tester, modules: _all);
  final router = createRouter(app.services.modules);
  addTearDown(router.dispose);
  final rig = _Rig(app, router);
  for (final (module, name, url) in saved) {
    await _save(rig, module, name, url);
  }
  await tester.pumpWidget(
    ProviderScope(
      overrides: [appServicesProvider.overrideWithValue(app.services)],
      retry: (_, _) => null,
      child: MaterialApp.router(
        theme: ArrTheme.light(),
        darkTheme: ArrTheme.dark(trueBlack: trueBlack),
        themeMode: themeMode,
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => Directionality(
          textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
          child: MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
        ),
        routerConfig: router,
      ),
    ),
  );
  await settle(tester);
  await tester.pumpAndSettle();
  return rig;
}

Future<void> _open(WidgetTester tester, _Rig rig, _Service module) async {
  rig.router.go('$addInstanceLocation/${module.id}');
  await tester.pumpAndSettle();
}

Finder get _chips => find.byWidgetPredicate(
  (widget) =>
      widget is OutlinedButton &&
      widget.key is ValueKey<String> &&
      (widget.key! as ValueKey<String>).value.startsWith('sameServer-'),
);

Finder _chip(String name) =>
    find.ancestor(of: find.text(name), matching: _chips);

String _textOf(WidgetTester tester, String key) => tester
    .widget<TextField>(
      find.descendant(
        of: find.byKey(ValueKey(key)),
        matching: find.byType(TextField),
      ),
    )
    .controller!
    .text;

String _addressText(WidgetTester tester) => _textOf(tester, 'address');

Future<void> _type(WidgetTester tester, String key, String text) async {
  await tester.enterText(find.byKey(ValueKey(key)), text);
  await tester.pump();
}

void main() {
  testWidgets('a profile with no saved service shows no chip', (tester) async {
    final rig = await _start(tester);
    await _open(tester, rig, _radarr);

    expect(_chips, findsNothing);
    expect(find.textContaining('Same server as'), findsNothing);
    final gap =
        tester.getTopLeft(find.byKey(const ValueKey('apiKey'))).dy -
        tester.getBottomLeft(find.byKey(const ValueKey('address'))).dy;
    expect(gap, closeTo(16, 0.5));
    await rig.app.stop(tester);
  });

  testWidgets('a saved service offers a chip that fills host and scheme only', (
    tester,
  ) async {
    final rig = await _start(
      tester,
      saved: [(_sonarr, 'Sonarr', 'http://nas.lan:8989/base')],
    );
    await _open(tester, rig, _radarr);

    expect(_chip('Same server as Sonarr'), findsOneWidget);
    expect(_addressText(tester), isEmpty);
    await tester.tap(_chip('Same server as Sonarr'));
    await tester.pumpAndSettle();

    expect(_addressText(tester), 'http://nas.lan:7878');
    expect(_textOf(tester, 'apiKey'), isEmpty);
    expect(_textOf(tester, 'name'), 'Radarr');
    await rig.app.stop(tester);
  });

  for (final module in _all.skip(1)) {
    testWidgets('fills the default port of ${module.name}', (tester) async {
      final rig = await _start(
        tester,
        saved: [(_sonarr, 'Sonarr', 'https://box.example:8989')],
      );
      await _open(tester, rig, module);

      await tester.tap(_chip('Same server as Sonarr'));
      await tester.pumpAndSettle();

      expect(_addressText(tester), 'https://box.example:${module.port}');
      await rig.app.stop(tester);
    });
  }

  testWidgets('sends nothing until Test is tapped', (tester) async {
    final rig = await _start(
      tester,
      saved: [(_sonarr, 'Sonarr', 'http://nas.lan:8989')],
    );
    await _open(tester, rig, _radarr);
    final probesBefore = _radarr.probes;

    await _type(tester, 'apiKey', 'zq-key-0123456789');
    await tester.tap(_chip('Same server as Sonarr'));
    await tester.pumpAndSettle();

    expect(_radarr.probes, probesBefore);
    expect(find.textContaining('Connected to'), findsNothing);
    await tester.tap(find.widgetWithText(FilledButton, 'Test connection'));
    await tester.pumpAndSettle();
    expect(_radarr.probes, probesBefore + 1);
    expect(find.textContaining('Connected to'), findsOneWidget);
    await rig.app.stop(tester);
  });

  testWidgets('one chip per distinct server, in the order they were saved', (
    tester,
  ) async {
    final rig = await _start(
      tester,
      saved: [
        (_sonarr, 'Sonarr', 'http://nas.lan:8989'),
        (_lidarr, 'Music', 'http://NAS.lan:8686'),
        (_bazarr, 'Subs', 'http://other.lan:6767'),
        (_prowlarr, 'Indexers', 'https://nas.lan:9696'),
      ],
    );
    await _open(tester, rig, _radarr);

    final labels = [
      for (final text in tester.widgetList<Text>(
        find.descendant(of: _chips, matching: find.byType(Text)),
      ))
        text.data,
    ];
    expect(labels, [
      'Same server as Sonarr',
      'Same server as Subs',
      'Same server as Indexers',
    ]);
    await tester.tap(_chip('Same server as Indexers'));
    await tester.pumpAndSettle();
    expect(_addressText(tester), 'https://nas.lan:7878');
    await rig.app.stop(tester);
  });

  testWidgets('a trailing dot on a host is the same server', (tester) async {
    final rig = await _start(
      tester,
      saved: [
        (_sonarr, 'Sonarr', 'http://nas.lan.:8989'),
        (_lidarr, 'Music', 'http://nas.lan:8686'),
      ],
    );
    await _open(tester, rig, _radarr);

    expect(_chips, findsOneWidget);
    expect(_chip('Same server as Sonarr'), findsOneWidget);
    await rig.app.stop(tester);
  });

  testWidgets('several trailing dots are one server and inner dots are kept', (
    tester,
  ) async {
    final rig = await _start(
      tester,
      saved: [
        (_sonarr, 'Sonarr', 'http://nas.lan..:8989'),
        (_lidarr, 'Music', 'http://nas.lan:8686'),
        (_bazarr, 'Dotted', 'http://a.b:6767'),
        (_prowlarr, 'Plain', 'http://ab:9696'),
      ],
    );
    await _open(tester, rig, _radarr);

    final labels = [
      for (final text in tester.widgetList<Text>(
        find.descendant(of: _chips, matching: find.byType(Text)),
      ))
        text.data,
    ];
    expect(labels, [
      'Same server as Sonarr',
      'Same server as Dotted',
      'Same server as Plain',
    ]);
    await rig.app.stop(tester);
  });

  testWidgets('the note sits below the buttons and goes with them', (
    tester,
  ) async {
    final rig = await _start(
      tester,
      saved: [(_sonarr, 'Sonarr', 'http://nas.lan:8989')],
    );
    await _open(tester, rig, _radarr);
    final note = find.text(
      'Fills the address only. Add the path yourself if your server uses one.',
    );

    expect(note, findsOneWidget);
    expect(
      tester.getTopLeft(note).dy,
      greaterThanOrEqualTo(tester.getBottomLeft(_chips).dy),
    );
    await _type(tester, 'address', 'http://mine.lan:1');
    expect(note, findsNothing);
    await _type(tester, 'address', '');
    expect(note, findsOneWidget);
    await rig.app.stop(tester);
  });

  testWidgets('no note in a profile with no saved service', (tester) async {
    final rig = await _start(tester);
    await _open(tester, rig, _radarr);

    expect(find.textContaining('Fills the address only'), findsNothing);
    await rig.app.stop(tester);
  });

  testWidgets('each button speaks the exact address it fills', (tester) async {
    final handle = tester.ensureSemantics();
    final rig = await _start(
      tester,
      saved: [
        (_sonarr, 'Sonarr', 'http://nas.lan:8989'),
        (_bazarr, 'Subs', 'https://other.lan:6767'),
      ],
    );
    await _open(tester, rig, _radarr);

    final hints = [
      for (final widget in tester.widgetList<Semantics>(
        find.ancestor(
          of: _chips,
          matching: find.byWidgetPredicate(
            (widget) => widget is Semantics && widget.properties.hint != null,
          ),
        ),
      ))
        widget.properties.hint,
    ];
    expect(hints, [
      'Fills http://nas.lan:7878. Add the path yourself if your server uses '
          'one.',
      'Fills https://other.lan:7878. Add the path yourself if your server uses '
          'one.',
    ]);
    final data = tester
        .getSemantics(_chip('Same server as Subs'))
        .getSemanticsData();
    expect(data.hint, hints.last);
    handle.dispose();
    await rig.app.stop(tester);
  });

  testWidgets(
    'a path of the saved address is not copied and the form says so',
    (tester) async {
      final rig = await _start(
        tester,
        saved: [(_sonarr, 'Sonarr', 'https://nas.lan/sonarr')],
      );
      await _open(tester, rig, _radarr);

      expect(
        find.text(
          'Fills the address only. Add the path yourself if your server uses '
          'one.',
        ),
        findsOneWidget,
      );
      await tester.tap(_chips);
      await tester.pumpAndSettle();
      expect(_addressText(tester), 'https://nas.lan:7878');
      await rig.app.stop(tester);
    },
  );

  testWidgets('a whitespace-only address still shows the buttons', (
    tester,
  ) async {
    final rig = await _start(
      tester,
      saved: [(_sonarr, 'Sonarr', 'http://nas.lan:8989')],
    );
    await _open(tester, rig, _radarr);

    await _type(tester, 'address', '   ');

    expect(_chips, findsOneWidget);
    await rig.app.stop(tester);
  });

  testWidgets('a fill followed by a space still shows the buttons', (
    tester,
  ) async {
    final rig = await _start(
      tester,
      saved: [(_sonarr, 'Sonarr', 'http://nas.lan:8989')],
    );
    await _open(tester, rig, _radarr);

    await _type(tester, 'address', 'http://nas.lan:7878 ');

    expect(_chips, findsOneWidget);
    await rig.app.stop(tester);
  });

  testWidgets(
    'choosing another server after a passed test asks for a new test',
    (tester) async {
      final rig = await _start(
        tester,
        saved: [
          (_sonarr, 'Sonarr', 'http://nas.lan:8989'),
          (_bazarr, 'Subs', 'http://other.lan:6767'),
        ],
      );
      await _open(tester, rig, _radarr);
      await _type(tester, 'apiKey', 'zq-key-0123456789');
      await tester.tap(_chip('Same server as Sonarr'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Test connection'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(FilledButton, 'Add service'), findsOneWidget);

      await tester.tap(_chip('Same server as Subs'));
      await tester.pumpAndSettle();

      expect(find.widgetWithText(FilledButton, 'Add service'), findsNothing);
      expect(
        find.widgetWithText(FilledButton, 'Test connection'),
        findsOneWidget,
      );
      await rig.app.stop(tester);
    },
  );

  testWidgets('a saved service of the same kind is not offered', (
    tester,
  ) async {
    final rig = await _start(
      tester,
      saved: [(_radarr, 'Radarr', 'http://nas.lan:7878')],
    );
    await _open(tester, rig, _radarr);

    expect(_chips, findsNothing);
    await rig.app.stop(tester);
  });

  testWidgets('the edit form shows no chip', (tester) async {
    final rig = await _start(
      tester,
      saved: [
        (_sonarr, 'Sonarr', 'http://nas.lan:8989'),
        (_radarr, 'Radarr', 'http://nas.lan:7878'),
      ],
    );
    final instances = await rig.app.services.profiles.instances(
      await rig.app.activeProfile,
    );
    final radarr = instances.firstWhere((i) => i.serviceType == 'radarr');
    rig.router.go('/services/${radarr.id}/edit');
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('address')), findsOneWidget);
    expect(_chips, findsNothing);
    await rig.app.stop(tester);
  });

  testWidgets('a typed address is never replaced and hides the chips', (
    tester,
  ) async {
    final rig = await _start(
      tester,
      saved: [(_sonarr, 'Sonarr', 'http://nas.lan:8989')],
    );
    await _open(tester, rig, _radarr);

    await _type(tester, 'address', 'http://mine.lan:1');

    expect(_chips, findsNothing);
    expect(_addressText(tester), 'http://mine.lan:1');
    await _type(tester, 'address', '');
    expect(_chip('Same server as Sonarr'), findsOneWidget);
    await rig.app.stop(tester);
  });

  testWidgets('the chip stays while its own address is unchanged', (
    tester,
  ) async {
    final rig = await _start(
      tester,
      saved: [
        (_sonarr, 'Sonarr', 'http://nas.lan:8989'),
        (_bazarr, 'Subs', 'http://other.lan:6767'),
      ],
    );
    await _open(tester, rig, _radarr);

    await tester.tap(_chip('Same server as Sonarr'));
    await tester.pumpAndSettle();
    expect(_chips, findsNWidgets(2));
    await tester.tap(_chip('Same server as Subs'));
    await tester.pumpAndSettle();
    expect(_addressText(tester), 'http://other.lan:7878');
    await _type(tester, 'address', 'http://other.lan:7878/x');
    expect(_chips, findsNothing);
    await rig.app.stop(tester);
  });

  group('the API key helper says where the key is', () {
    final places = {
      for (final module in [
        _sonarr,
        _radarr,
        _lidarr,
        _readarr,
        _prowlarr,
        _bazarr,
      ])
        module: 'In ${module.name}: Settings, General, Security, API key',
      _seerr: 'In Seerr: Settings, General, API key',
      _qbittorrent: 'Find it in the settings of qBittorrent',
    };
    for (final MapEntry(key: module, value: text) in places.entries) {
      testWidgets(module.name, (tester) async {
        final rig = await _start(tester);
        await _open(tester, rig, module);

        expect(find.text(text), findsOneWidget);
        await rig.app.stop(tester);
      });
    }
  });

  testWidgets('the chip is at least 48 dp high and wide', (tester) async {
    final rig = await _start(
      tester,
      saved: [(_sonarr, 'Sonarr', 'http://nas.lan:8989')],
    );
    await _open(tester, rig, _radarr);

    final size = tester.getSize(_chips);
    expect(size.height, greaterThanOrEqualTo(48));
    expect(size.width, greaterThanOrEqualTo(48));
    final style = tester.widget<OutlinedButton>(_chips).style!;
    expect(style.tapTargetSize, MaterialTapTargetSize.padded);
    expect(style.minimumSize?.resolve({}), const Size(48, 48));
    await rig.app.stop(tester);
  });

  testWidgets('a screen reader hears the name and what is filled', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final rig = await _start(
      tester,
      saved: [(_sonarr, 'Sonarr', 'http://nas.lan:8989')],
    );
    await _open(tester, rig, _radarr);

    final hinted = find.ancestor(
      of: _chips,
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is Semantics &&
            (widget.properties.hint?.startsWith('Fills ') ?? false),
      ),
    );
    final data = tester.getSemantics(hinted).getSemanticsData();
    expect(data.label, contains('Same server as Sonarr'));
    expect(data.hint, contains('Fills http://nas.lan:7878'));
    expect(data.hasAction(SemanticsAction.tap), isTrue);
    handle.dispose();
    await rig.app.stop(tester);
  });

  testWidgets('reads right to left with the chip at the start edge', (
    tester,
  ) async {
    final rig = await _start(
      tester,
      rtl: true,
      saved: [(_sonarr, 'Sonarr', 'http://nas.lan:8989')],
    );
    await _open(tester, rig, _radarr);

    final field = tester.getRect(find.byKey(const ValueKey('address')));
    final chip = tester.getRect(_chips);
    expect(chip.right, closeTo(field.right, 1));
    await tester.tap(_chips);
    await tester.pumpAndSettle();
    expect(_addressText(tester), 'http://nas.lan:7878');
    await rig.app.stop(tester);
  });

  for (final (label, mode, black) in [
    ('light', ThemeMode.light, false),
    ('dark', ThemeMode.dark, false),
    ('true black', ThemeMode.dark, true),
  ]) {
    testWidgets('the chips fit text up to 300 percent at 320 dp, $label', (
      tester,
    ) async {
      for (final scale in [1.0, 1.5, 2.0, 2.5, 3.0]) {
        final rig = await _start(
          tester,
          width: 320,
          textScale: scale,
          themeMode: mode,
          trueBlack: black,
          saved: [
            (_sonarr, 'Sonarr with a long name for a server', 'http://a.lan:1'),
            (_bazarr, 'Subtitles on the other machine', 'http://b.lan:1'),
          ],
        );
        await _open(tester, rig, _radarr);

        expect(_chips, findsNWidgets(2));
        final paragraphs = find.descendant(
          of: _chips,
          matching: find.byType(RichText),
        );
        expectTextFits(paragraphs);
        for (final element in paragraphs.evaluate()) {
          final paragraph = element.renderObject! as RenderParagraph;
          expect(paragraph.didExceedMaxLines, isFalse);
        }
        expect(tester.takeException(), isNull);
        final note = find.text(
          'Fills the address only. Add the path yourself if your server '
          'uses one.',
        );
        expect(note, findsOneWidget);
        expectTextFits(
          find.descendant(of: note, matching: find.byType(RichText)),
        );
        final helper = find.textContaining('Settings, General');
        await tester.ensureVisible(find.byKey(const ValueKey('apiKey')));
        expect(helper, findsOneWidget);
        expectTextFits(
          find.descendant(of: helper, matching: find.byType(RichText)),
        );
        await rig.app.stop(tester);
      }
    });
  }

  test('the real services name the place of their API key', () {
    final places = {
      for (final module in serviceModules())
        module.id: module.descriptor.apiKeyPlace,
    };

    expect(places, {
      'sonarr': ApiKeyPlace.settingsGeneralSecurity,
      'radarr': ApiKeyPlace.settingsGeneralSecurity,
      'lidarr': ApiKeyPlace.settingsGeneralSecurity,
      'readarr': ApiKeyPlace.settingsGeneralSecurity,
      'prowlarr': ApiKeyPlace.settingsGeneralSecurity,
      'bazarr': ApiKeyPlace.settingsGeneralSecurity,
      'seerr': ApiKeyPlace.settingsGeneral,
      'qbittorrent': null,
    });
  });

  group('sameServers', () {
    Instance instance(String type, String name, String url) => Instance(
      id: name,
      profileId: 'p',
      name: name,
      serviceType: type,
      url: Uri.parse(url),
      authKind: AuthKind.apiKey,
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
    );

    test('keeps scheme and host, never a port, path or credentials', () {
      final servers = sameServers([
        instance('sonarr', 'S', 'https://nas.lan:8989/a/b'),
      ], serviceType: 'radarr');

      expect(servers, [(name: 'S', scheme: 'https', host: 'nas.lan')]);
      expect(
        sameServerAddress(servers.single, _radarr.descriptor),
        'https://nas.lan:7878',
      );
    });

    test('brackets an IPv6 host', () {
      final servers = sameServers([
        instance('sonarr', 'S', 'http://[fd00::5]:8989'),
      ], serviceType: 'radarr');

      expect(
        sameServerAddress(servers.single, _radarr.descriptor),
        'http://[fd00::5]:7878',
      );
    });
  });
}
