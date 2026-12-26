import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prowlarr/prowlarr_module.dart';
import 'package:prowlarr/src/screens/swarm.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';

Map<String, Object?> _torrent(String title, {Object? seeders}) {
  final record = {...records(fixture('search_page_1'))[0]};
  record['title'] = title;
  record['guid'] = 'guid-$title';
  record.remove('seeders');
  if (seeders != null) record['seeders'] = seeders;
  return record;
}

Map<String, Object?> _usenet(String title, {Object? seeders}) {
  final record = {...records(fixture('search_mixed'))[0]};
  record['title'] = title;
  record['guid'] = 'guid-$title';
  record.remove('seeders');
  if (seeders != null) record['seeders'] = seeders;
  return record;
}

List<Map<String, Object?>> _results() => [
  _torrent('Dead', seeders: 0),
  _torrent('Few', seeders: 4),
  _torrent('Well', seeders: 5),
  _torrent('Unknown'),
  _usenet('Newsgroup', seeders: 0),
];

Future<Release> _parsed(Map<String, Object?> record) async {
  final harness = Harness();
  harness.server.routes['GET search'] = jsonAnswer([record]);
  final page = await succeed(harness.indexers.search('a'));
  return page.single;
}

Future<Harness> _open(
  WidgetTester tester, {
  ThemeData? theme,
  double width = 400,
  double scale = 1,
  double height = 4000,
  bool openTools = true,
}) async {
  useScreenSize(tester, width, height);
  useTextScale(tester, scale);
  final harness = Harness();
  harness.server.routes['GET search'] = jsonAnswer(_results());
  harness.server.routes['GET downloadclient'] = jsonAnswer(
    fixture('downloadclient_four'),
  );
  final screen = ProwlarrModule().routes().single;
  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp(
        theme: theme ?? ArrTheme.light(),
        localizationsDelegates: const [
          ProwlarrLocalizations.delegate,
          ...uiLocalizationsDelegates,
        ],
        home: Builder(
          builder: (context) =>
              screen.builder(context, harness.context, const {}),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextField).first, 'a');
  await tester.testTextInput.receiveAction(TextInputAction.search);
  await tester.pumpAndSettle();
  if (openTools) {
    await tester.tap(find.text('Filter and select'));
    await tester.pumpAndSettle();
  }
  harness.server.requests.clear();
  return harness;
}

Finder _row(String title) =>
    find.ancestor(of: find.text(title), matching: find.byType(ReleaseRow));

Finder _in(String title, String text) =>
    find.descendant(of: _row(title), matching: find.text(text));

Finder _grabOf(String title) =>
    find.descendant(of: _row(title), matching: find.byType(TextButton));

Finder _dialogButton(String label) => find.descendant(
  of: find.byType(AlertDialog),
  matching: find.widgetWithText(FilledButton, label),
);

Future<void> _tick(WidgetTester tester, List<String> titles) async {
  await tester.tap(find.text('Select results to grab several'));
  await tester.pumpAndSettle();
  for (final title in titles) {
    final box = find.descendant(
      of: _row(title),
      matching: find.byType(Checkbox),
    );
    await tester.ensureVisible(box);
    await tester.tap(box);
    await tester.pumpAndSettle();
  }
  await tester.tap(find.widgetWithText(FilledButton, 'Grab 2 results'));
  await tester.pumpAndSettle();
}

const _words = ['No seeders', 'Few seeders', 'Well seeded'];

const _note =
    'Nobody is seeding this result. Prowlarr will accept it but the '
    'download may never start.';

void main() {
  group('banding', () {
    test('names the edges as constants', () {
      expect(deadSeeders, 0);
      expect(fewSeedersMax, 4);
      expect(wellSeededMin, 5);
    });

    for (final (seeders, band) in <(Object?, Swarm?)>[
      (null, null),
      (-1, null),
      (0, Swarm.dead),
      (1, Swarm.few),
      (4, Swarm.few),
      (5, Swarm.healthy),
      (400, Swarm.healthy),
    ]) {
      test('a torrent with seeders $seeders is $band', () async {
        final release = await _parsed(_torrent('T', seeders: seeders));

        expect(swarmOf(release), band);
      });
    }

    test(
      'an edited copy of a usenet result with 0 seeders has no band',
      () async {
        final release = await _parsed(_usenet('U', seeders: 0));

        expect(release.protocol, DownloadProtocol.usenet);
        expect(swarmOf(release), isNull);
      },
    );

    test(
      'an edited copy of a torrent with no seeders field is not dead',
      () async {
        final release = await _parsed(_torrent('T'));

        expect(release.seeders, isNull);
        expect(swarmOf(release), isNull);
      },
    );
  });

  group('rows', () {
    testWidgets('each torrent carries the word of its own band only', (
      tester,
    ) async {
      await _open(tester);

      for (final (title, word) in [
        ('Dead', 'No seeders'),
        ('Few', 'Few seeders'),
        ('Well', 'Well seeded'),
      ]) {
        expect(_in(title, word), findsOneWidget);
        for (final other in _words.where((one) => one != word)) {
          expect(_in(title, other), findsNothing, reason: '$title $other');
        }
      }
      for (final title in ['Unknown', 'Newsgroup']) {
        for (final word in _words) {
          expect(_in(title, word), findsNothing, reason: '$title $word');
        }
      }
    });

    testWidgets('the spoken label starts with the swarm word then the title', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await _open(tester);

      final label = tester
          .getSemantics(
            find
                .descendant(
                  of: _row('Dead'),
                  matching: find.byType(MergeSemantics),
                )
                .first,
          )
          .label;

      expect(label, startsWith('TV'));
      expect(label.indexOf('No seeders'), greaterThan(label.indexOf('TV')));
      expect(label.indexOf('Dead'), greaterThan(label.indexOf('No seeders')));
      expect(label, contains('Seeders: 0'));
      semantics.dispose();
    });

    testWidgets('says the bands once, behind a button', (tester) async {
      await _open(tester);
      final sentence = find.text(
        'No seeders is 0, Few seeders is 1 to 4, Well seeded is 5 and over. '
        'Usenet results have no seeders and carry no badge.',
      );

      expect(sentence, findsNothing);

      await tester.tap(find.text('What the seeder badges mean'));
      await tester.pumpAndSettle();

      expect(sentence, findsOneWidget);

      await tester.tap(find.text('What the seeder badges mean'));
      await tester.pumpAndSettle();

      expect(sentence, findsNothing);
    });

    testWidgets('the button says whether the sentence is open', (tester) async {
      final semantics = tester.ensureSemantics();
      await _open(tester);
      final button = find.bySemanticsLabel('What the seeder badges mean');

      expect(
        tester.getSemantics(button),
        isSemantics(isButton: true, isExpanded: false, hasTapAction: true),
      );

      await tester.tap(button);
      await tester.pumpAndSettle();

      expect(
        tester.getSemantics(button),
        isSemantics(isButton: true, isExpanded: true, hasTapAction: true),
      );
      semantics.dispose();
    });

    testWidgets('a usenet only search has no such button', (tester) async {
      final harness = Harness();
      harness.server.routes['GET search'] = jsonAnswer([
        _usenet('Newsgroup', seeders: 0),
      ]);
      final screen = ProwlarrModule().routes().single;
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: ArrTheme.light(),
            localizationsDelegates: const [
              ProwlarrLocalizations.delegate,
              ...uiLocalizationsDelegates,
            ],
            home: Builder(
              builder: (context) =>
                  screen.builder(context, harness.context, const {}),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'a');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();

      expect(find.text('What the seeder badges mean'), findsNothing);
    });
  });

  group('Hide dead', () {
    testWidgets('hides only the dead and says how many', (tester) async {
      await _open(tester);

      await tester.tap(find.widgetWithText(ChoiceChip, 'Hide dead'));
      await tester.pumpAndSettle();

      expect(_row('Dead'), findsNothing);
      for (final title in ['Few', 'Well', 'Unknown', 'Newsgroup']) {
        expect(_row(title), findsOneWidget, reason: title);
      }
      expect(find.text('1 result with no seeders hidden'), findsOneWidget);
      expect(find.text('4 of 5 results shown'), findsOneWidget);

      await tester.tap(find.widgetWithText(ChoiceChip, 'Hide dead'));
      await tester.pumpAndSettle();

      expect(_row('Dead'), findsOneWidget);
      expect(find.text('5 results'), findsOneWidget);
    });

    testWidgets('asks nothing of Prowlarr', (tester) async {
      final harness = await _open(tester);

      await tester.tap(find.widgetWithText(ChoiceChip, 'Hide dead'));
      await tester.pumpAndSettle();

      expect(harness.server.requests, isEmpty);
    });

    testWidgets('counts only what the other filters would show', (
      tester,
    ) async {
      await _open(tester);

      await tester.tap(find.widgetWithText(ChoiceChip, 'Usenet'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, 'Hide dead'));
      await tester.pumpAndSettle();

      expect(find.text('0 results with no seeders hidden'), findsOneWidget);
      expect(_row('Newsgroup'), findsOneWidget);
    });
  });

  group('the grab confirmation', () {
    testWidgets('warns for a result nobody seeds and still grabs it', (
      tester,
    ) async {
      final harness = await _open(tester);

      await tester.tap(_grabOf('Dead'));
      await tester.pumpAndSettle();

      expect(find.textContaining(_note, findRichText: true), findsOneWidget);
      expect(find.text('Grab this result?'), findsOneWidget);

      await tester.tap(_dialogButton('Grab'));
      await tester.pumpAndSettle();

      expect(harness.server.sent, contains('POST search'));
    });

    for (final title in ['Few', 'Well', 'Unknown', 'Newsgroup']) {
      testWidgets('does not warn for $title', (tester) async {
        await _open(tester);

        await tester.tap(_grabOf(title));
        await tester.pumpAndSettle();

        expect(find.byType(AlertDialog), findsOneWidget);
        expect(
          find.textContaining('Nobody is seeding', findRichText: true),
          findsNothing,
        );
      });
    }

    testWidgets('a grabbed result keeps its mark beside the swarm word', (
      tester,
    ) async {
      await _open(tester);

      await tester.tap(_grabOf('Dead'));
      await tester.pumpAndSettle();
      await tester.tap(_dialogButton('Grab'));
      await tester.pumpAndSettle();

      expect(_in('Dead', 'Grab accepted'), findsOneWidget);
      expect(_in('Dead', 'No seeders'), findsOneWidget);
    });

    testWidgets('a batch names how many have no seeders', (tester) async {
      await _open(tester);

      await _tick(tester, ['Dead', 'Few']);

      expect(
        find.textContaining(
          '1 of these results has no seeders. Prowlarr will accept them',
          findRichText: true,
        ),
        findsOneWidget,
      );
    });

    testWidgets('a batch without a dead result has no such line', (
      tester,
    ) async {
      await _open(tester);

      await _tick(tester, ['Few', 'Well']);

      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.textContaining('no seeders', findRichText: true),
        ),
        findsNothing,
      );
    });
  });

  group('at 320 dp the sentence does not push the results down', () {
    for (final scale in [1.0, 1.5, 2.0, 2.5, 3.0]) {
      testWidgets('${scale * 100}% text builds the first result unscrolled', (
        tester,
      ) async {
        await _open(tester, width: narrowWidth, scale: scale, height: 8000);

        final first = _row('Dead');
        expect(first, findsOneWidget);
        final closed = tester.getTopLeft(first).dy;

        await tester.tap(find.text('What the seeder badges mean'));
        await tester.pumpAndSettle();

        expect(tester.getTopLeft(first).dy - closed, greaterThan(100 * scale));
      });
    }
  });

  group('at 320 dp', () {
    for (final (name, theme) in [
      ('light', ArrTheme.light()),
      ('dark', ArrTheme.dark()),
      ('true black', ArrTheme.dark(trueBlack: true)),
    ]) {
      for (final scale in [2.0, 3.0]) {
        testWidgets('${scale * 100}% text in $name wraps and passes', (
          tester,
        ) async {
          final semantics = tester.ensureSemantics();
          await _open(
            tester,
            theme: theme,
            width: narrowWidth,
            scale: scale,
            height: 8000,
          );

          final surface = Theme.of(tester.element(find.byType(Scaffold).first))
              .colorScheme
              .surface;
          if (name == 'light') {
            expect(surface.computeLuminance(), greaterThan(0.5));
          } else {
            expect(surface.computeLuminance(), lessThan(0.05));
          }
          if (name == 'true black') {
            expect(surface, const Color(0xFF000000));
          }
          expect(find.text('No seeders'), findsWidgets);
          await expectAccessibleThroughout(
            tester,
            scrollable: find
                .descendant(
                  of: find.byType(ListView).hitTestable().first,
                  matching: find.byType(Scrollable),
                )
                .first,
            bothThemes: false,
          );
          semantics.dispose();
        });
      }
    }
  });
}
