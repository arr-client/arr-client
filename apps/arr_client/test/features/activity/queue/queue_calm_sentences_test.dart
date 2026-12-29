library;

import 'package:arr_client/app/localization.dart';
import 'package:arr_client/features/activity/queue/queue_entry_summary.dart';
import 'package:arr_client/features/activity/queue/queue_labels.dart';
import 'package:arr_client/features/artwork/row_thumbnail.dart';
import 'package:arr_client/src/l10n/generated/app_localizations.dart';
import 'package:arr_client/src/l10n/generated/app_localizations_en.dart';
import 'package:core/core.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../../../app/support.dart';
import '../../../text_fits.dart';
import 'support.dart';

const _log =
    'No files found are eligible for import in /downloads/Show.S02E05.2160p '
    'hash 0123456789abcdef0123456789abcdef01234567 on Client One';

const _forbidden = [
  'failed',
  'failing',
  'import blocked',
  'unknown state',
  'stalled',
  'error',
  'warning',
  'eligible',
  '/downloads',
  'hash',
];

void main() {
  late QueueModule module;
  late TestApp app;
  late FakeQueue films;

  Future<void> start(
    WidgetTester tester, {
    Size size = const Size(400, 1200),
  }) async {
    useScreen(tester, size);
    module = QueueModule();
    films = module.of('Films');
    app = await TestApp.start(tester, modules: [module]);
    await app.add(module, 'Films');
  }

  Future<void> open(WidgetTester tester) async {
    await app.pump(tester);
    await go(tester, 'Activity');
  }

  Finder row(String title) => find.widgetWithText(ListTile, title);

  Finder written(Finder of) => find.descendant(
    of: of,
    matching: find.byElementPredicate(
      (element) =>
          element.widget is Text &&
          element.findAncestorWidgetOfExactType<StateLeading>() == null,
    ),
  );

  List<String> texts(Finder of) => [
    for (final element in written(of).evaluate())
      (element.widget as Text).data ?? '',
  ];

  group('the sentence chosen for every state and status', () {
    final strings = AppLocalizationsEn();

    for (final (tracked, status, severity, sentence) in [
      (
        TrackedState.importBlocked,
        QueueStatus.completed,
        QueueSeverity.warning,
        'Needs a choice from you',
      ),
      (
        TrackedState.failedPending,
        QueueStatus.downloading,
        QueueSeverity.error,
        'Looking for another copy',
      ),
      (
        TrackedState.failed,
        QueueStatus.downloading,
        QueueSeverity.error,
        'That copy did not download',
      ),
      (
        TrackedState.imported,
        QueueStatus.completed,
        QueueSeverity.ok,
        'Ready to watch',
      ),
      (
        TrackedState.downloading,
        QueueStatus.failed,
        QueueSeverity.ok,
        'That copy did not download',
      ),
      (
        TrackedState.unknown,
        QueueStatus.failed,
        QueueSeverity.ok,
        'That copy did not download',
      ),
      (
        TrackedState.downloading,
        QueueStatus.downloadClientUnavailable,
        QueueSeverity.ok,
        'Taking longer than usual',
      ),
      (
        TrackedState.unknown,
        QueueStatus.downloadClientUnavailable,
        QueueSeverity.ok,
        'Taking longer than usual',
      ),
      (
        TrackedState.ignored,
        QueueStatus.completed,
        QueueSeverity.ok,
        'Ignored',
      ),
    ]) {
      test('says "$sentence" for $tracked with $status', () {
        final item = entry(
          1,
          'Subject',
          trackedState: tracked,
          status: status,
          severity: severity,
          messages: [_log],
        );

        expect(queueCalmState(strings, item), sentence);
      });
    }

    test('never uses an old word or the server text for any combination', () {
      for (final tracked in TrackedState.values) {
        for (final status in QueueStatus.values) {
          for (final severity in QueueSeverity.values) {
            final item = entry(
              1,
              'Subject',
              trackedState: tracked,
              status: status,
              severity: severity,
              messages: [_log],
            );
            final line = queueCalmState(strings, item).toLowerCase();
            final which = '$tracked $status $severity';
            for (final word in _forbidden) {
              expect(line.contains(word), isFalse, reason: '$which: $line');
            }
            expect(line, isNotEmpty, reason: which);
            final attention = queueAttentionLine(strings, item).toLowerCase();
            for (final word in _forbidden) {
              expect(attention.contains(word), isFalse, reason: which);
            }
          }
        }
      }
    });
  });

  group('the one calm sentence of a row', () {
    for (final (label, item, sentence) in [
      (
        'an import that needs a choice',
        entry(
          1,
          'Subject',
          trackedState: TrackedState.importBlocked,
          status: QueueStatus.completed,
          severity: QueueSeverity.warning,
          messages: [_log],
        ),
        'Needs a choice from you',
      ),
      (
        'a download that is failing',
        entry(
          1,
          'Subject',
          trackedState: TrackedState.failedPending,
          severity: QueueSeverity.error,
          messages: [_log],
        ),
        'Looking for another copy',
      ),
      (
        'a download that failed',
        entry(
          1,
          'Subject',
          trackedState: TrackedState.failed,
          severity: QueueSeverity.error,
          messages: [_log],
        ),
        'That copy did not download',
      ),
      (
        'a client that says failed',
        entry(1, 'Subject', status: QueueStatus.failed, messages: [_log]),
        'That copy did not download',
      ),
      (
        'an import whose client says failed',
        entry(
          1,
          'Subject',
          trackedState: TrackedState.importing,
          status: QueueStatus.failed,
          messages: [_log],
        ),
        'That copy did not download',
      ),
      (
        'a client warning with a reason',
        entry(1, 'Subject', status: QueueStatus.warning, messages: [_log]),
        'Taking longer than usual',
      ),
      (
        'a client that cannot be reached',
        entry(
          1,
          'Subject',
          status: QueueStatus.downloadClientUnavailable,
          messages: [_log],
        ),
        'Taking longer than usual',
      ),
      (
        'a warned download with a reason',
        entry(1, 'Subject', severity: QueueSeverity.warning, messages: [_log]),
        'Taking longer than usual',
      ),
      (
        'an import that waits with a warning',
        entry(
          1,
          'Subject',
          trackedState: TrackedState.importPending,
          status: QueueStatus.completed,
          severity: QueueSeverity.warning,
          messages: [_log],
        ),
        'Taking longer than usual',
      ),
      (
        'a fallback',
        entry(1, 'Subject', status: QueueStatus.fallback),
        'Waiting for an update',
      ),
      (
        'a state the server did not name',
        entry(1, 'Subject', status: QueueStatus.unknown),
        'Waiting for an update',
      ),
      (
        'a client warning without a reason',
        entry(1, 'Subject', status: QueueStatus.warning),
        'Downloading',
      ),
    ]) {
      testWidgets('says $label as "$sentence" and never the server text', (
        tester,
      ) async {
        await start(tester);
        films.items = [item];

        await open(tester);

        expect(texts(row('Subject')), ['Subject', sentence]);
        expect(find.textContaining('eligible'), findsNothing);
        expect(find.textContaining('/downloads'), findsNothing);
        expect(find.textContaining('0123456789abcdef'), findsNothing);
        expect(find.textContaining('Client One'), findsNothing);
        await app.stop(tester);
      });
    }

    testWidgets('has none of the old words for any state and status', (
      tester,
    ) async {
      await start(tester, size: const Size(400, 40000));
      final items = <QueueItem>[];
      final names = <String, String>{};
      var id = 0;
      for (final tracked in TrackedState.values) {
        for (final status in QueueStatus.values) {
          for (final severity in QueueSeverity.values) {
            id++;
            final title = 'Title $id';
            names[title] = '$tracked $status $severity';
            items.add(
              entry(
                id,
                title,
                trackedState: tracked,
                status: status,
                severity: severity,
                messages: [_log],
              ),
            );
          }
        }
      }
      films.items = items;

      await open(tester);

      expect(tester.takeException(), isNull);
      for (final MapEntry(key: title, value: which) in names.entries) {
        final shown = texts(row(title));
        expect(shown.length, 2, reason: '$which: $shown');
        final line = shown.last.toLowerCase();
        for (final word in _forbidden) {
          expect(line.contains(word), isFalse, reason: '$which: $line');
        }
        expect(line, isNotEmpty, reason: which);
      }
      await app.stop(tester);
    });

    testWidgets('tells a stuck row from a failed one by words and by icon', (
      tester,
    ) async {
      await start(tester);
      films.items = [
        entry(1, 'Fine'),
        entry(2, 'Stuck', status: QueueStatus.warning, messages: [_log]),
        entry(3, 'Broken', status: QueueStatus.failed, messages: [_log]),
        entry(
          4,
          'Choice',
          trackedState: TrackedState.importBlocked,
          messages: [_log],
        ),
      ];

      await open(tester);

      Finder icon(String title, IconData data) =>
          find.descendant(of: row(title), matching: find.byIcon(data));
      expect(icon('Fine', Icons.download_outlined), findsOneWidget);
      expect(icon('Stuck', Icons.warning_amber_outlined), findsOneWidget);
      expect(icon('Stuck', Icons.error_outline), findsNothing);
      expect(icon('Broken', Icons.error_outline), findsOneWidget);
      expect(icon('Broken', Icons.warning_amber_outlined), findsNothing);
      expect(icon('Choice', Icons.warning_amber_outlined), findsOneWidget);
      expect(texts(row('Stuck')).last, isNot(texts(row('Broken')).last));
      expect(texts(row('Choice')).last, isNot(texts(row('Stuck')).last));
      ItemState? stateOf(String title) => tester
          .widget<StateAccent>(
            find.ancestor(of: row(title), matching: find.byType(StateAccent)),
          )
          .state;
      expect(stateOf('Fine'), ItemState.downloading);
      expect(stateOf('Stuck'), ItemState.needsAttention);
      expect(stateOf('Broken'), ItemState.needsAttention);
      expect(stateOf('Choice'), ItemState.needsAttention);
      await app.stop(tester);
    });

    testWidgets('is spoken as the title and the same sentence, no log line', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await start(tester);
      films.items = [
        entry(1, 'Stuck', status: QueueStatus.warning, messages: [_log]),
        entry(2, 'Broken', status: QueueStatus.failed, messages: [_log]),
        entry(
          3,
          'Choice',
          trackedState: TrackedState.importBlocked,
          messages: [_log],
        ),
        entry(
          4,
          'Again',
          trackedState: TrackedState.failedPending,
          messages: [_log],
        ),
      ];

      await open(tester);

      for (final (title, line) in [
        ('Stuck', 'Taking longer than usual'),
        ('Broken', 'That copy did not download'),
        ('Choice', 'Needs a choice from you'),
        ('Again', 'Looking for another copy'),
      ]) {
        final spoken = tester.getSemantics(find.text(title));
        expect(spoken.label, '$title, 50 percent, $line');
        expect(spoken, isSemantics(isButton: true));
      }
      semantics.dispose();
      await app.stop(tester);
    });

    testWidgets('keeps a row at least 48 dp tall and tappable at 320 dp', (
      tester,
    ) async {
      useTextScale(tester, 2);
      final semantics = tester.ensureSemantics();
      await start(tester, size: const Size(320, 3000));
      films.items = [
        entry(1, 'Stuck', status: QueueStatus.warning, messages: [_log]),
        entry(2, 'Broken', status: QueueStatus.failed, messages: [_log]),
      ];

      await open(tester);

      for (final title in ['Stuck', 'Broken']) {
        final tile = tester.widget<ListTile>(row(title));
        expect(tile.minTileHeight ?? 48, greaterThanOrEqualTo(48));
        expect(tile.dense, isNot(isTrue));
        expect(tile.visualDensity, isNull);
        expect(tile.onTap, isNotNull);
        final tap = tester.getSize(
          find.descendant(of: row(title), matching: find.byType(InkWell)),
        );
        expect(tap.height, greaterThanOrEqualTo(48));
        expect(tap.width, greaterThanOrEqualTo(48));
        final size = tester.getSize(row(title));
        expect(size.height, greaterThanOrEqualTo(48));
        expect(size.width, greaterThanOrEqualTo(48));
      }
      await expectAccessibleThroughout(tester);
      semantics.dispose();
      await app.stop(tester);
    });
  });

  group('the details of an entry', () {
    testWidgets('give the server message verbatim, selectable, and the old '
        'state word', (tester) async {
      await start(tester);
      films.items = [
        entry(
          1,
          'Flagged',
          status: QueueStatus.warning,
          messages: [_log, 'A second reason'],
        ),
        entry(2, 'Broken', status: QueueStatus.failed, messages: [_log]),
      ];
      await open(tester);

      await tester.tap(find.text('Flagged'));
      await step(tester);

      for (final reason in [_log, 'A second reason']) {
        final shown = find.text(reason);
        expect(shown, findsOneWidget);
        expect(tester.widget<Text>(shown).maxLines, isNull);
        expect(
          find.ancestor(of: shown, matching: find.byType(SelectionArea)),
          findsOneWidget,
        );
        expect(SelectionContainer.maybeOf(tester.element(shown)), isNotNull);
      }
      expect(find.text('Warning · Download client warning'), findsOneWidget);
      expect(find.text('Taking longer than usual'), findsNothing);
      await app.stop(tester);
    });

    testWidgets('of a failed entry say Error and Failed in words', (
      tester,
    ) async {
      await start(tester);
      films.items = [
        entry(2, 'Broken', status: QueueStatus.failed, messages: [_log]),
      ];
      await open(tester);

      await tester.tap(find.text('Broken'));
      await step(tester);

      expect(find.text('Error · Failed'), findsOneWidget);
      expect(find.text(_log), findsOneWidget);
      await app.stop(tester);
    });
  });

  group('the Home summary of a download', () {
    testWidgets('says the calm sentence and not the server message', (
      tester,
    ) async {
      useScreen(tester, const Size(400, 800));
      await tester.pumpWidget(
        MaterialApp(
          theme: ArrTheme.light(),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Column(
              children: [
                for (final item in [
                  entry(
                    1,
                    'Stuck',
                    status: QueueStatus.warning,
                    messages: [_log],
                  ),
                  entry(
                    2,
                    'Broken',
                    status: QueueStatus.failed,
                    messages: [_log],
                  ),
                ])
                  QueueEntrySummary(item: item),
              ],
            ),
          ),
        ),
      );

      expect(find.text('Taking longer than usual'), findsOneWidget);
      expect(find.text('That copy did not download'), findsOneWidget);
      expect(find.textContaining('eligible'), findsNothing);
      expect(find.textContaining('Failed'), findsNothing);
    });

    for (final (direction, scale) in [
      for (final direction in TextDirection.values)
        for (final scale in [1.0, 1.5, 2.0, 2.5, 3.0]) (direction, scale),
    ]) {
      testWidgets('says the same in $direction at 320 dp and $scale x text', (
        tester,
      ) async {
        useTextScale(tester, scale);
        useScreen(tester, const Size(320, 3000));
        await tester.pumpWidget(
          MaterialApp(
            theme: ArrTheme.light(),
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            builder: (context, child) =>
                Directionality(textDirection: direction, child: child!),
            home: Scaffold(
              body: SingleChildScrollView(
                child: Column(
                  children: [
                    for (final item in [
                      entry(
                        1,
                        'Stuck',
                        status: QueueStatus.warning,
                        messages: [_log],
                      ),
                      entry(
                        2,
                        'Broken',
                        status: QueueStatus.failed,
                        messages: [_log],
                      ),
                    ])
                      QueueEntrySummary(item: item),
                  ],
                ),
              ),
            ),
          ),
        );

        expect(tester.takeException(), isNull);
        expect(find.text('Taking longer than usual'), findsOneWidget);
        expect(find.text('That copy did not download'), findsOneWidget);
        expectTextFits(find.text('Taking longer than usual'));
        expectTextFits(find.text('That copy did not download'));
        for (final line in [
          'Taking longer than usual',
          'That copy did not download',
        ]) {
          final text = tester.widget<Text>(find.text(line));
          expect(text.maxLines, isNull, reason: line);
          expect(text.overflow, isNull, reason: line);
          expect(
            tester
                .renderObject<RenderParagraph>(find.text(line))
                .didExceedMaxLines,
            isFalse,
            reason: line,
          );
        }
        final stuck = tester.getRect(find.text('Taking longer than usual'));
        final icon = tester.getRect(find.byIcon(Icons.warning_amber_outlined));
        expect(
          direction == TextDirection.ltr
              ? icon.right <= stuck.left
              : stuck.right <= icon.left,
          isTrue,
        );
      });
    }
  });

  group('the title page download block', () {
    Future<void> show(WidgetTester tester, List<QueueItem> items) async {
      useScreen(tester, const Size(400, 3000));
      await tester.pumpWidget(
        MaterialApp(
          theme: ArrTheme.light(),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: SingleChildScrollView(
              child: Column(
                children: [
                  for (final item in items)
                    QueueEntrySummary(item: item, withReasons: true),
                ],
              ),
            ),
          ),
        ),
      );
    }

    testWidgets('keeps the state in words and the first message', (
      tester,
    ) async {
      await show(tester, [
        entry(
          1,
          'Stuck',
          status: QueueStatus.warning,
          messages: ['Stuck first', 'Stuck second'],
        ),
        entry(
          2,
          'Broken',
          status: QueueStatus.failed,
          severity: QueueSeverity.error,
          messages: ['Broken first', 'Broken second'],
        ),
        entry(
          3,
          'Blocked',
          trackedState: TrackedState.importBlocked,
          status: QueueStatus.completed,
          severity: QueueSeverity.warning,
          messages: ['Blocked first', 'Blocked second'],
        ),
      ]);

      for (final text in [
        'Warning · Download client warning',
        'Stuck first',
        'Error · Failed',
        'Broken first',
        'Warning · Import blocked',
        'Blocked first',
      ]) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
      for (final text in ['Stuck second', 'Broken second', 'Blocked second']) {
        expect(find.text(text), findsNothing, reason: text);
      }
      expect(find.text('Taking longer than usual'), findsNothing);
      expect(find.text('Needs a choice from you'), findsNothing);
      final first = tester.widget<Text>(find.text('Stuck first'));
      expect(first.maxLines, 2);
      expect(first.overflow, TextOverflow.ellipsis);
    });

    testWidgets('shows no message for an item that is fine', (tester) async {
      await show(tester, [
        entry(1, 'Fine', messages: ['Fine first']),
      ]);

      expect(find.text('Fine first'), findsNothing);
      expect(find.text('Downloading'), findsOneWidget);
    });
  });

  group('large text', () {
    for (final (name, dark, trueBlack) in [
      ('light', false, false),
      ('dark', true, false),
      ('true black', true, true),
    ]) {
      for (final scale in [1.0, 1.5, 2.0, 2.5, 3.0]) {
        testWidgets('fits 320 dp at $scale x text in $name', (tester) async {
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          final semantics = tester.ensureSemantics();
          await start(tester, size: const Size(320, 4000));
          if (dark) {
            await app.services.preferences.setThemeMode(AppThemeMode.dark);
            await app.services.preferences.setTrueBlack(trueBlack);
          }
          films.items = [
            entry(1, 'Stuck', status: QueueStatus.warning, messages: [_log]),
            entry(2, 'Broken', status: QueueStatus.failed, messages: [_log]),
            entry(
              3,
              'Choice',
              trackedState: TrackedState.importBlocked,
              messages: [_log],
            ),
            entry(
              4,
              'Again',
              trackedState: TrackedState.failedPending,
              messages: [_log],
            ),
          ];

          await open(tester);

          expect(tester.takeException(), isNull);
          final inRows = written(find.byType(ListTile));
          expect(inRows, findsNWidgets(8));
          expectTextFits(inRows);
          for (final line in [
            'Taking longer than usual',
            'That copy did not download',
            'Needs a choice from you',
            'Looking for another copy',
          ]) {
            expect(
              tester.renderObject<RenderParagraph>(find.text(line)).size.height,
              greaterThan(0),
            );
            expect(
              tester
                  .renderObject<RenderParagraph>(find.text(line))
                  .didExceedMaxLines,
              isFalse,
            );
          }
          semantics.dispose();
          await app.stop(tester);
        });
      }
    }
  });
}
