/// Settings: theme, diagnostic log, about and licenses (spec story 13,
/// scenarios 4 and 5).
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:arr_client/app/platform/text_sharer.dart';
import 'package:arr_client/features/settings/about/about_screen.dart';
import 'package:arr_client/features/settings/diagnostics/diagnostic_log_screen.dart';
import 'package:arr_client/src/l10n/generated/app_localizations.dart';
import 'package:core/core.dart';
import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:ui/ui.dart';
import 'package:url_launcher_platform_interface/link.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

import '../../app/navigation_test.dart' show open, usePhone;
import '../../app/support.dart';

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<TestApp> _settings(WidgetTester tester) async {
  usePhone(tester);
  final app = await TestApp.start(tester);
  await app.pump(tester);
  await open(tester, 'More');
  await _tap(tester, find.text('Settings'));
  return app;
}

/// Opens an entry of Settings, which may be out of sight, and not yet built.
Future<void> _entry(WidgetTester tester, String name) async {
  await tester.scrollUntilVisible(
    find.text(name),
    100,
    scrollable: find.byType(Scrollable).last,
    // At 200% text the list is longer than the default of 50 steps reaches.
    maxScrolls: 100,
  );
  await tester.ensureVisible(find.text(name));
  await tester.pumpAndSettle();
  await _tap(tester, find.text(name));
}

ThemeMode? _themeMode(WidgetTester tester) =>
    tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode;

/// The theme in use on the open screen.
ThemeData _theme(WidgetTester tester) =>
    Theme.of(tester.element(find.byType(Scaffold).last));

Finder _switch(String name) => find.widgetWithText(SwitchListTile, name);

bool _isOn(WidgetTester tester, String name) =>
    tester.widget<SwitchListTile>(_switch(name)).value;

/// Stands for a device with dynamic colour (Android 12 and later).
void _offerDynamicColor() {
  final messenger =
      TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(
    DynamicColorPlugin.channel,
    // Five palettes of thirteen tones, all of one orange.
    (call) async => call.method == DynamicColorPlugin.methodName
        ? Int32List.fromList(List.filled(5 * 13, 0xFFB35C00))
        : null,
  );
  addTearDown(
    () => messenger.setMockMethodCallHandler(DynamicColorPlugin.channel, null),
  );
}

class _Browser extends UrlLauncherPlatform with MockPlatformInterfaceMixin {
  final opened = <(String, PreferredLaunchMode)>[];
  var works = true;

  @override
  LinkDelegate? get linkDelegate => null;

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    opened.add((url, options.mode));
    return works;
  }
}

/// All the text on screen.
String _onScreen(WidgetTester tester) =>
    [for (final text in tester.widgetList<Text>(find.byType(Text))) text.data]
        .join('\n');

void main() {
  testWidgets('the chosen theme is applied at once and kept', (tester) async {
    final app = await _settings(tester);
    expect(_themeMode(tester), ThemeMode.system);

    await _tap(tester, find.text('Dark'));

    expect(_themeMode(tester), ThemeMode.dark);
    expect(
      (await app.services.preferences.read()).themeMode,
      AppThemeMode.dark,
    );

    await _tap(tester, find.text('Light'));
    expect(_themeMode(tester), ThemeMode.light);

    await _tap(tester, find.text('Follow system'));
    expect(_themeMode(tester), ThemeMode.system);
    await app.stop(tester);
  });

  testWidgets('true black is applied to the dark theme at once and kept', (
    tester,
  ) async {
    const black = Color(0xFF000000);
    const name = 'True black dark theme';
    final app = await _settings(tester);
    await _tap(tester, find.text('Dark'));
    expect(_isOn(tester, name), isFalse);
    expect(_theme(tester).scaffoldBackgroundColor, isNot(black));

    await _tap(tester, _switch(name));

    expect(_isOn(tester, name), isTrue);
    expect(_theme(tester).scaffoldBackgroundColor, black);
    expect((await app.services.preferences.read()).trueBlack, isTrue);

    await _tap(tester, find.text('Light'));
    expect(_theme(tester).scaffoldBackgroundColor, isNot(black));

    await _tap(tester, find.text('Dark'));
    await _tap(tester, _switch(name));
    expect(_theme(tester).scaffoldBackgroundColor, isNot(black));
    expect((await app.services.preferences.read()).trueBlack, isFalse);
    await app.stop(tester);
  });

  testWidgets('dynamic colour is applied at once, turned off and kept', (
    tester,
  ) async {
    const name = 'Colours from your wallpaper';
    final own = ArrTheme.light().colorScheme.primary;
    _offerDynamicColor();
    final app = await _settings(tester);
    expect(_isOn(tester, name), isTrue);
    final device = _theme(tester).colorScheme.primary;
    expect(device, isNot(own));

    await _tap(tester, _switch(name));

    expect(_isOn(tester, name), isFalse);
    expect(_theme(tester).colorScheme.primary, own);
    expect((await app.services.preferences.read()).dynamicColor, isFalse);

    await _tap(tester, _switch(name));
    expect(_theme(tester).colorScheme.primary, device);
    expect((await app.services.preferences.read()).dynamicColor, isTrue);
    await app.stop(tester);
  });

  testWidgets('a device without dynamic colour says so', (tester) async {
    const name = 'Colours from your wallpaper';
    final app = await _settings(tester);

    final tile = tester.widget<SwitchListTile>(_switch(name));
    expect(tile.value, isFalse);
    expect(tile.onChanged, isNull);
    expect(find.text('Not available on this device'), findsOneWidget);
    // What was saved stays, to apply where there are colours.
    expect((await app.services.preferences.read()).dynamicColor, isTrue);
    await app.stop(tester);
  });

  testWidgets('about links to the source and the issue tracker', (
    tester,
  ) async {
    final browser = _Browser();
    final before = UrlLauncherPlatform.instance;
    UrlLauncherPlatform.instance = browser;
    addTearDown(() => UrlLauncherPlatform.instance = before);
    final app = await _settings(tester);

    await _entry(tester, 'About');
    expect(find.text('arr-client'), findsOneWidget);
    expect(find.textContaining('no warranty'), findsOneWidget);

    await _tap(tester, find.text('Source code'));
    await _tap(tester, find.text('Report a problem'));
    expect(browser.opened, [
      (
        'https://github.com/arr-client/arr-client',
        PreferredLaunchMode.externalApplication,
      ),
      (
        'https://github.com/arr-client/arr-client/issues',
        PreferredLaunchMode.externalApplication,
      ),
    ]);

    browser.works = false;
    await _tap(tester, find.text('Source code'));
    expect(
      find.text(
        'The link could not be opened: '
        'https://github.com/arr-client/arr-client',
      ),
      findsOneWidget,
    );
    await app.stop(tester);
  });

  testWidgets('about names the version of the build, if it has one', (
    tester,
  ) async {
    Future<void> show(String? version) async {
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: AboutScreen(version: version),
        ),
      );
      await tester.pumpAndSettle();
    }

    await show('1.2.3-beta.4');
    expect(find.text('Version 1.2.3-beta.4'), findsOneWidget);

    await show(null);
    expect(find.text('Source code'), findsOneWidget);
    expect(find.textContaining('Version'), findsNothing);
  });

  testWidgets('third-party artwork is explained, switched and kept', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final app = await _settings(tester);
    final tile = find.widgetWithText(
      SwitchListTile,
      'Artwork from public sites',
    );
    bool value() => tester.widget<SwitchListTile>(tile).value;
    Future<bool> stored() async =>
        (await app.services.preferences.read()).loadThirdPartyArtwork;

    // Below the theme choices, so brought on screen to be tapped.
    await tester.scrollUntilVisible(
      tile,
      100,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.ensureVisible(tile);
    await tester.pumpAndSettle();

    expect(value(), isTrue);
    for (final host in ['image.tmdb.org', 'artworks.thetvdb.com']) {
      expect(find.textContaining(host), findsOneWidget);
    }
    // One node: the name, what it means and its state.
    final node = tester.getSemantics(tile);
    expect(node.label, contains('Artwork from public sites'));
    expect(node.label, contains('image.tmdb.org'));
    expect(
      node,
      isSemantics(hasToggledState: true, isToggled: true, hasTapAction: true),
    );

    await _tap(tester, tile);
    expect(value(), isFalse);
    expect(await stored(), isFalse);
    expect(app.services.currentPreferences.loadThirdPartyArtwork, isFalse);

    await _tap(tester, tile);
    expect(value(), isTrue);
    expect(await stored(), isTrue);
    semantics.dispose();
    await app.stop(tester);
  });

  testWidgets('what the log shows is what is shared, without secrets', (
    tester,
  ) async {
    final app = await _settings(tester);
    // Saving the instance registers its credential with the log.
    await app.add(movies, 'Films');
    app.services.log.log(
      LogLevel.error,
      'The key zq-key-0123456789 was refused',
      error: 'password=hunter22 at https://u:pw-seed@nas/api?apikey=qs-seed',
    );
    await tester.pumpAndSettle();

    await _entry(tester, 'Diagnostic log');

    final shown = _onScreen(tester);
    expect(shown, contains('was refused'));
    expect(shown, contains('Share log sends the entries below'));
    expect(app.sharer.shared, isEmpty, reason: 'only the user shares');

    // Logged after the log was read, so neither shown nor shared.
    app.services.log.log(LogLevel.info, 'a later entry');
    await _tap(tester, find.text('Share log'));

    final shared = app.sharer.shared.single;
    expect(shared, contains(SecretRedactor.marker));
    expect(shared, isNot(contains('a later entry')));
    for (final line in shared.split('\n')) {
      expect(shown, contains(line));
    }
    for (final secret in ['zq-key', 'hunter22', 'pw-seed', 'qs-seed']) {
      expect(shown, isNot(contains(secret)));
      expect(shared, isNot(contains(secret)));
    }

    await _tap(tester, find.byTooltip('Refresh log'));
    expect(find.textContaining('a later entry'), findsOneWidget);
    await app.stop(tester);
  });

  testWidgets('an empty log offers nothing to share', (tester) async {
    final app = await _settings(tester);
    app.services.log.clear();

    await _entry(tester, 'Diagnostic log');

    expect(
      find.text('Nothing has been logged since the app started.'),
      findsOneWidget,
    );
    expect(find.text('Share log'), findsNothing);
    await app.stop(tester);
  });

  testWidgets('a long log is cut to its newest entries', (tester) async {
    final app = await _settings(tester);
    app.services.log.clear();
    for (var i = 0; i < 40; i++) {
      app.services.log.log(LogLevel.info, 'entry-$i ${'x ' * 1900}');
    }

    await _entry(tester, 'Diagnostic log');
    expect(find.textContaining('Older entries are left out'), findsOneWidget);
    await _tap(tester, find.text('Share log'));

    final shared = app.sharer.shared.single;
    expect(shared.length, lessThanOrEqualTo(DiagnosticLogScreen.shareLimit));
    expect(shared, contains('entry-39 '));
    expect(shared, isNot(contains('entry-0 ')));
    await app.stop(tester);
  });

  testWidgets('a share sheet that does not open is reported', (tester) async {
    final app = await _settings(tester);
    app.services.log.log(LogLevel.info, 'something');
    app.sharer.failure = PlatformException(code: 'seeded');

    await _entry(tester, 'Diagnostic log');
    await _tap(tester, find.text('Share log'));

    expect(
      find.text('The log could not be shared. Try again.'),
      findsOneWidget,
    );
    expect(
      app.services.log.entries.last.message,
      'The log could not be shared (PlatformException)',
    );
    await app.stop(tester);
  });

  testWidgets('the licenses carry the notice of the app and its packages', (
    tester,
  ) async {
    final app = await _settings(tester);

    await _entry(tester, 'About');
    await _entry(tester, 'Licenses');
    await tester.pumpAndSettle();

    expect(find.text('arr-client'), findsOneWidget);
    expect(find.textContaining('no warranty'), findsOneWidget);

    // Back goes to where the licenses were opened from.
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Source code'), findsOneWidget);
    await app.stop(tester);
  });

  testWidgets('settings, the log and about work with large text', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final app = await _settings(tester);
    app.services.log.log(LogLevel.info, 'something');

    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await _entry(tester, 'Diagnostic log');
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await _tap(tester, find.text('Share log'));

    expect(app.sharer.shared, hasLength(1));
    await tester.pageBack();
    await tester.pumpAndSettle();
    await _entry(tester, 'About');
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    expect(tester.takeException(), isNull);
    semantics.dispose();
    await app.stop(tester);
  });

  test('sharing asks the platform for the share sheet', () async {
    final messenger =
        TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(SystemTextSharer.channel, (call) async {
      calls.add(call);
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemTextSharer.channel, null),
    );

    await const SystemTextSharer().share('the log');

    expect(calls.single.method, 'shareText');
    expect(calls.single.arguments, 'the log');
  });

  test("the project's license is bundled where the notice says", () async {
    final notices = await _bundledNotices();

    expect(notices, matches(r'arr-client\n\n\s*GNU GENERAL PUBLIC LICENSE'));
    expect(notices, isNot(contains('arr_client_workspace')));
  });

  test('the license in NOTICES is the one in LICENSE', () {
    final sections = _sections(File('../../NOTICES').readAsStringSync());
    final license = File('../../LICENSE').readAsStringSync();

    expect(sections['arr-client']?.trimRight(), license.trimRight());
  });

  // The Android build compares the list with the release APK's classpath.
  test('every listed Android library has a bundled notice', () async {
    final bundled = _sections(await _bundledNotices());
    final list = File('android/release_dependencies.txt').readAsLinesSync();
    final names = {
      for (final line in list)
        if (line.isNotEmpty && !line.startsWith('#'))
          line.substring(line.indexOf(' ') + 1),
    };

    expect(names, contains('Tink'));
    expect(bundled.keys, containsAll(names));
    // Bundled inside the artifacts of others.
    expect(
      bundled.keys,
      containsAll([
        'FlatBuffers (in AndroidX Emoji2)',
        'Protocol Buffers (in Tink)',
        'ThreeTen (in Kotlin standard library)',
      ]),
    );
  });
}

/// What the license page of a build is made from.
Future<String> _bundledNotices() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  // The test binding shows no licenses, so this reads what a build bundles.
  final bundled = await rootBundle.load('NOTICES.Z');
  return utf8.decode(gzip.decode(Uint8List.sublistView(bundled)));
}

/// The license text of each name, split the way Flutter splits it.
Map<String, String> _sections(String notices) {
  final sections = <String, String>{};
  for (final section in notices.split('\n${'-' * 80}\n')) {
    final end = section.indexOf('\n\n');
    for (final name in section.substring(0, end).split('\n')) {
      sections[name] = section.substring(end + 2);
    }
  }
  return sections;
}
