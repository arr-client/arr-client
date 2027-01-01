import 'dart:async';
import 'dart:io';

import 'package:arr_client/features/wanted/wanted_layout.dart';
import 'package:core/core.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../../text_fits.dart';
import '../home/support.dart' show ArtworkSpy;
import 'support.dart';

class _CountingHttp extends HttpOverrides {
  var clients = 0;

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    clients++;
    return super.createHttpClient(context);
  }
}

List<MediaImage> _poster(String name) => [
  MediaImage(
    type: MediaImageType.poster,
    remoteUrl: Uri.parse('https://images.invalid/$name.jpg'),
  ),
];

Finder get _cards => find.byType(PosterCard);

Finder get _look => find.widgetWithText(FilledButton, 'Look for these');

Finder _card(String title) => find.byWidgetPredicate(
  (widget) => widget is PosterCard && widget.title == title,
);

Future<WantedHarness> _start(
  WidgetTester tester, {
  List<String> names = const ['Films'],
  Size size = const Size(400, 900),
}) => WantedHarness.start(tester, names: names, size: size);

Future<void> _wall(
  WantedHarness wanted,
  WidgetTester tester, {
  double textScale = 1,
  bool trueBlack = false,
  TextDirection? direction,
  List<Override> overrides = const [],
  bool settle = true,
}) => wanted.pump(
  tester,
  layout: WantedLayout.wall,
  textScale: textScale,
  trueBlack: trueBlack,
  direction: direction,
  overrides: overrides,
  settle: settle,
);

SemanticsNode _node(WidgetTester tester, String title) => tester.getSemantics(
  find.descendant(
    of: _card(title),
    matching: find.byWidgetPredicate(
      (widget) =>
          widget is Semantics &&
          widget.container &&
          (widget.properties.label ?? '').isNotEmpty,
    ),
  ),
);

Future<void> _finish(WidgetTester tester, WantedHarness wanted) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 300)),
  );
  await tester.pump();
  await tester.pump(const Duration(seconds: 11));
  await wanted.stop(tester);
}

Future<void> _selectVia(WidgetTester tester, String title) async {
  await tester.longPress(_card(title));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Select'));
  await tester.pumpAndSettle();
}

void main() {
  group('the tabs', () {
    testWidgets('read Not here yet and Could look better, with counts, '
        'spoken the same', (tester) async {
      final semantics = tester.ensureSemantics();
      final wanted = await _start(tester);
      wanted.server('Films')
        ..missing = [
          [wanted.movie('Films', 1)],
        ]
        ..missingTotal = 12
        ..cutoff = [
          [wanted.movie('Films', 2, state: ItemState.downloaded)],
        ]
        ..cutoffTotal = 1;
      await _wall(wanted, tester);

      final tabs = find.byType(TabBar);
      expect(
        find.descendant(of: tabs, matching: find.text('Not here yet 12')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: tabs, matching: find.text('Could look better 1')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: tabs,
          matching: find.bySemanticsLabel(RegExp(r'^Not here yet, 12\n')),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: tabs,
          matching: find.bySemanticsLabel(RegExp(r'^Could look better, 1\n')),
        ),
        findsOneWidget,
      );
      for (final word in ['Missing', 'Cutoff', 'cutoff', 'unmet']) {
        expect(
          find.descendant(of: tabs, matching: find.textContaining(word)),
          findsNothing,
          reason: word,
        );
      }
      semantics.dispose();
      await _finish(tester, wanted);
    });

    testWidgets('say one and many in their own words', (tester) async {
      final wanted = await _start(tester);
      wanted.server('Films')
        ..missing = [
          [wanted.movie('Films', 1)],
        ]
        ..missingTotal = 1
        ..cutoff = [
          [wanted.movie('Films', 2, state: ItemState.downloaded)],
        ]
        ..cutoffTotal = 3;
      await _wall(wanted, tester);

      expect(find.text('1 movie missing'), findsOneWidget);
      await tester.tap(find.text('Could look better 3'));
      await tester.pumpAndSettle();
      expect(find.text('3 movies could look better'), findsOneWidget);
      expect(find.textContaining('below cutoff'), findsNothing);
      await _finish(tester, wanted);
    });
  });

  group('the wall', () {
    testWidgets('shows a poster card for every item, with its state and '
        'its date', (tester) async {
      final spy = ArtworkSpy();
      final wanted = await _start(tester, names: ['Films', 'Shows']);
      wanted.server('Films').missing = [
        [
          wanted.movie(
            'Films',
            1,
            title: 'Alpha',
            digitalRelease: DateTime(DateTime.now().year - 1, 3, 4),
            images: _poster('alpha'),
          ),
          wanted.movie(
            'Films',
            2,
            title: 'Beta',
            state: ItemState.unreleased,
            digitalRelease: DateTime(DateTime.now().year + 1, 3, 4),
          ),
        ],
      ];
      wanted.server('Shows').missing = [
        [wanted.episode('Shows', 3)],
      ];
      await _wall(wanted, tester, overrides: [spy.override]);

      expect(_cards, findsNWidgets(3));
      expect(find.byType(ListTile), findsNothing);
      expect(
        spy.asked,
        contains(Uri.parse('https://images.invalid/alpha.jpg')),
      );
      expect(find.byType(CoverStateChip), findsNWidgets(3));
      expect(
        find.descendant(of: _card('Alpha'), matching: find.text('Missing')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: _card('Beta'), matching: find.text('Unreleased')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: _card('Alpha'),
          matching: find.textContaining('4 Mar'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: _card('Beta'),
          matching: find.textContaining('4 Mar'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: _card('The Show'),
          matching: find.textContaining(
            RegExp(r'^S01E03 · .*[345] Mar \d{4}$'),
          ),
        ),
        findsOneWidget,
      );
      await _finish(tester, wanted);
    });

    testWidgets('a card says its title, state, date and place aloud and '
        'offers More actions', (tester) async {
      final semantics = tester.ensureSemantics();
      final wanted = await _start(tester);
      wanted.server('Films').missing = [
        [
          wanted.movie(
            'Films',
            1,
            title: 'Alpha',
            digitalRelease: DateTime(DateTime.now().year - 1, 3, 4),
          ),
          wanted.movie('Films', 2, title: 'Beta'),
        ],
      ];
      await _wall(wanted, tester);

      final node = _node(tester, 'Alpha');
      expect(node.label, startsWith('Alpha, '));
      expect(node.label, contains('Missing'));
      expect(node.label, contains('Digital release'));
      expect(node.label, contains('1 of 2'));
      final data = node.getSemanticsData();
      expect(data.hasAction(SemanticsAction.tap), isTrue);
      expect(data.hasAction(SemanticsAction.longPress), isTrue);
      expect(data.flagsCollection.isButton, isTrue);
      expect(data.customSemanticsActionIds, isNotEmpty);
      semantics.dispose();
      await _finish(tester, wanted);
    });

    testWidgets('a tap opens the item', (tester) async {
      final wanted = await _start(tester);
      wanted.server('Films').missing = [
        [wanted.movie('Films', 1, title: 'Alpha')],
      ];
      await _wall(wanted, tester);

      final card = tester.widget<PosterCard>(_card('Alpha'));
      expect(card.onTap, isNotNull);
      expect(card.onLongPress, isNotNull);
      expect(card.longPressLabel, 'More actions');
      await _finish(tester, wanted);
    });

    testWidgets('reads a further page when asked', (tester) async {
      final wanted = await _start(tester);
      final server = wanted.server('Films')
        ..missing = [
          [wanted.movie('Films', 1)],
          [wanted.movie('Films', 1), wanted.movie('Films', 2)],
        ]
        ..missingTotal = 2;
      await _wall(wanted, tester);

      expect(_cards, findsOneWidget);
      expect(find.text('Showing 1 of 2'), findsOneWidget);
      await tester.ensureVisible(find.text('Show more'));
      await tester.tap(find.text('Show more'));
      await tester.pumpAndSettle();
      expect(_cards, findsNWidgets(2));
      expect(find.text('Show more'), findsNothing);
      expect(server.reads, [1, 2]);
      await _finish(tester, wanted);
    });

    testWidgets('shows a poster skeleton while the first read is under '
        'way', (tester) async {
      final wanted = await _start(tester);
      final server = wanted.server('Films')
        ..missing = [
          [wanted.movie('Films', 1)],
        ]
        ..held = Completer<void>();
      await _wall(wanted, tester, settle: false);

      expect(find.byType(PosterGridSkeleton), findsWidgets);
      expect(_cards, findsNothing);

      server.held!.complete();
      await tester.pumpAndSettle();
      expect(find.byType(PosterGridSkeleton), findsNothing);
      expect(_cards, findsOneWidget);
      await _finish(tester, wanted);
    });

    testWidgets('says calmly that nothing is missing after a fresh read, '
        'and never after a failed one', (tester) async {
      final wanted = await _start(tester, names: ['Films', 'Shows']);
      wanted.server('Shows').failure = const Unreachable();
      await _wall(wanted, tester);

      expect(find.text('Nothing is missing.'), findsOneWidget);
      expect(find.textContaining('did not answer'), findsOneWidget);
      expect(_cards, findsNothing);
      await _finish(tester, wanted);
    });

    testWidgets('the list stays available as a toggle', (tester) async {
      final wanted = await _start(tester);
      wanted.server('Films').missing = [
        [wanted.movie('Films', 1, title: 'Alpha')],
      ];
      await _wall(wanted, tester);
      expect(_cards, findsOneWidget);

      await openOptions(tester);
      await tester.tap(find.text('Show as a list'));
      await tester.pumpAndSettle();
      expect(_cards, findsNothing);
      expect(find.widgetWithText(ListTile, 'Alpha'), findsOneWidget);

      await openOptions(tester);
      await tester.tap(find.text('Show as posters'));
      await tester.pumpAndSettle();
      expect(_cards, findsOneWidget);
      await _finish(tester, wanted);
    });
  });

  group('the one button', () {
    testWidgets('is the only filled button, and Search all is gone', (
      tester,
    ) async {
      final wanted = await _start(tester, names: ['Films', 'Shows']);
      wanted.server('Films').missing = [
        [wanted.movie('Films', 1)],
      ];
      wanted.server('Shows').missing = [
        [wanted.episode('Shows', 2)],
      ];
      await _wall(wanted, tester);

      expect(find.byType(FilledButton), findsOneWidget);
      expect(_look, findsOneWidget);
      expect(find.text('Search all'), findsNothing);
      expect(find.text('Select'), findsNothing);
      expect(find.textContaining('Sort:'), findsNothing);
      expect(find.byType(OutlinedButton), findsNothing);
      await _finish(tester, wanted);
    });

    testWidgets('looks for everything shown, after naming how many, on '
        'every service at once', (tester) async {
      final wanted = await _start(tester, names: ['Films', 'Shows']);
      wanted.server('Films').missing = [
        [wanted.movie('Films', 1)],
        [wanted.movie('Films', 2, state: ItemState.unreleased)],
      ];
      wanted.server('Shows').missing = [
        [wanted.episode('Shows', 3)],
      ];
      await _wall(wanted, tester);

      await tester.tap(_look);
      await tester.pumpAndSettle();
      expect(
        find.text('Look for everything that is not here yet?'),
        findsOneWidget,
      );
      expect(find.text('2 items on Films\n1 item on Shows'), findsOneWidget);
      expect(find.textContaining('1 not released yet.'), findsOneWidget);
      expect(find.text('Search for 3 items'), findsOneWidget);
      expect(wanted.server('Films').searches, isEmpty);

      await tester.tap(find.text('Search for 3 items'));
      await tester.pumpAndSettle();
      expect(wanted.server('Films').searches, [
        [1, 2],
      ]);
      expect(wanted.server('Shows').searches, [
        [3],
      ]);
      expect(
        find.text(
          'Films accepted a search for 2 items.\n'
          'Shows accepted a search for The Show S01E03.',
        ),
        findsOneWidget,
      );
      await _finish(tester, wanted);
    });

    testWidgets('sends nothing when it is cancelled', (tester) async {
      final wanted = await _start(tester);
      final server = wanted.server('Films')
        ..missing = [
          [wanted.movie('Films', 1)],
        ];
      await _wall(wanted, tester);

      await tester.tap(_look);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(server.searches, isEmpty);
      expect(find.byType(AlertDialog), findsNothing);
      await _finish(tester, wanted);
    });

    testWidgets('looks only for what the filter shows', (tester) async {
      final wanted = await _start(tester, names: ['Shows']);
      final server = wanted.server('Shows')
        ..controlled = true
        ..missing = [
          [wanted.episode('Shows', 7, monitored: false)],
        ];
      await _wall(wanted, tester);

      await openOptions(tester);
      await tester.ensureVisible(find.text('Unmonitored').last);
      await tester.tap(find.text('Unmonitored').last);
      await tester.pumpAndSettle();
      expect(server.queries.last.monitored, isFalse);

      await tester.tap(_look);
      await tester.pumpAndSettle();
      expect(server.queries.last.monitored, isFalse);
      expect(find.text('1 item on Shows'), findsOneWidget);
      await tester.tap(find.text('Search for 1 item'));
      await tester.pumpAndSettle();
      expect(server.searches, [
        [7],
      ]);
      await _finish(tester, wanted);
    });

    testWidgets('is off while a search is on its way, and sends once', (
      tester,
    ) async {
      final wanted = await _start(tester);
      final server = wanted.server('Films')
        ..missing = [
          [wanted.movie('Films', 1), wanted.movie('Films', 2)],
        ]
        ..sending = Completer<void>();
      await _wall(wanted, tester);

      await tester.tap(_look);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Search for 2 items'));
      await step(tester);

      expect(tester.widget<FilledButton>(_look).onPressed, isNull);
      await tester.tap(_look, warnIfMissed: false);
      await step(tester);
      expect(find.byType(AlertDialog), findsNothing);
      expect(server.searches, [
        [1, 2],
      ]);

      server.sending!.complete();
      await tester.pumpAndSettle();
      expect(tester.widget<FilledButton>(_look).onPressed, isNotNull);
      expect(server.searches, hasLength(1));
      await _finish(tester, wanted);
    });

    testWidgets('says accepted only when the server accepted, and says why '
        'when it did not', (tester) async {
      final wanted = await _start(tester);
      final server = wanted.server('Films')
        ..missing = [
          [wanted.movie('Films', 1)],
        ]
        ..answer = const Err(Unreachable());
      await _wall(wanted, tester);

      await tester.tap(_look);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Search for 1 item'));
      await tester.pumpAndSettle();
      expect(server.searches, hasLength(1));
      expect(find.textContaining('accepted'), findsNothing);
      expect(find.textContaining('Films: '), findsWidgets);
      await _finish(tester, wanted);
    });

    testWidgets('is not offered by a service that takes no commands', (
      tester,
    ) async {
      final wanted = await WantedHarness.start(
        tester,
        names: ['Films'],
        commands: false,
      );
      wanted.server('Films').missing = [
        [wanted.movie('Films', 1)],
      ];
      await _wall(wanted, tester);

      expect(_cards, findsOneWidget);
      expect(_look, findsNothing);
      await openOptions(tester);
      expect(find.text('Select'), findsNothing);
      expect(find.text('Show as a list'), findsOneWidget);
      await _finish(tester, wanted);
    });
  });

  group('selecting', () {
    testWidgets('a film poster carries the title page tag until choosing '
        'starts, and none while choosing', (tester) async {
      final wanted = await _start(tester);
      wanted.server('Films').missing = [
        [
          wanted.movie('Films', 1, title: 'Alpha'),
          wanted.movie('Films', 2, title: 'Beta'),
        ],
      ];
      await _wall(wanted, tester);

      final alpha = ItemRef(
        instanceId: wanted.ids['Films']!,
        kind: MediaKind.movie,
        remoteId: 1,
      );
      expect(tester.widget<PosterCard>(_card('Alpha')).heroTag, (
        'title-poster',
        alpha,
      ));
      expect(find.byType(Hero), findsNothing);

      await _selectVia(tester, 'Alpha');
      expect(tester.widget<PosterCard>(_card('Beta')).heroTag, isNull);
      await tester.tap(_card('Beta'));
      await tester.pump();
      expect(find.byType(Hero), findsNothing);
      await _finish(tester, wanted);
    });

    testWidgets('starts from a long press, and Look for these then covers '
        'only what was chosen', (tester) async {
      final wanted = await _start(tester);
      final server = wanted.server('Films')
        ..missing = [
          [
            wanted.movie('Films', 1, title: 'Alpha'),
            wanted.movie('Films', 2, title: 'Beta'),
            wanted.movie('Films', 3, title: 'Gamma'),
          ],
        ];
      await _wall(wanted, tester);

      await _selectVia(tester, 'Alpha');
      expect(find.textContaining('1 selected'), findsOneWidget);
      expect(tester.widget<FilledButton>(_look).onPressed, isNotNull);
      await tester.tap(_card('Gamma'));
      await tester.pump();
      expect(find.textContaining('2 selected'), findsOneWidget);
      expect(find.byIcon(Icons.check_circle), findsNWidgets(2));
      expect(find.byIcon(Icons.radio_button_unchecked), findsOneWidget);

      await tester.tap(_look);
      await tester.pumpAndSettle();
      expect(find.text('Search for 2 items?'), findsOneWidget);
      expect(find.text('2 items on Films'), findsOneWidget);
      expect(server.searches, isEmpty);
      await tester.tap(find.text('Search for 2 items'));
      await tester.pumpAndSettle();
      expect(server.searches, [
        [1, 3],
      ]);
      expect(find.textContaining('2 selected'), findsNothing);
      await _finish(tester, wanted);
    });

    testWidgets('is reachable from the menu, and Cancel leaves it', (
      tester,
    ) async {
      final wanted = await _start(tester);
      wanted.server('Films').missing = [
        [wanted.movie('Films', 1, title: 'Alpha')],
      ];
      await _wall(wanted, tester);

      await startSelecting(tester);
      expect(find.textContaining('0 selected'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.textContaining('0 selected'), findsNothing);
      expect(_card('Alpha'), findsOneWidget);
      await _finish(tester, wanted);
    });

    testWidgets('keeps Monitor selected within reach', (tester) async {
      final wanted = await _start(tester, names: ['Shows']);
      final server = wanted.server('Shows')
        ..controlled = true
        ..missing = [
          [wanted.episode('Shows', 1, title: 'One')],
        ];
      await _wall(wanted, tester);

      await startSelecting(tester);
      expect(find.text('Unmonitor selected'), findsOneWidget);
      await tester.tap(_card('The Show'));
      await tester.pump();
      await tester.tap(find.text('Unmonitor selected'));
      await tester.pumpAndSettle();
      expect(find.text('Unmonitor 1 episode?'), findsOneWidget);
      await tester.tap(find.text('Unmonitor 1 episode'));
      await tester.pumpAndSettle();
      expect(server.monitoring, ['unmonitor 1']);
      await _finish(tester, wanted);
    });

    testWidgets('can be reached and used from the keyboard', (tester) async {
      final wanted = await _start(tester);
      final server = wanted.server('Films')
        ..missing = [
          [wanted.movie('Films', 1, title: 'Alpha')],
        ];
      await _wall(wanted, tester);

      for (var i = 0; i < 12; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        final focus = FocusManager.instance.primaryFocus?.context;
        final onMore =
            focus != null &&
            find
                .descendant(
                  of: find.byTooltip('More options'),
                  matching: find.byType(Icon),
                )
                .evaluate()
                .isNotEmpty &&
            focus.findAncestorWidgetOfExactType<Tooltip>()?.message ==
                'More options';
        if (onMore) break;
      }
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.text('Select'), findsOneWidget);
      await tester.tap(find.text('Select'));
      await tester.pumpAndSettle();
      expect(find.textContaining('0 selected'), findsOneWidget);
      expect(server.searches, isEmpty);
      await _finish(tester, wanted);
    });
  });

  group('the actions of one poster', () {
    testWidgets('look for it', (tester) async {
      final wanted = await _start(tester);
      final server = wanted.server('Films')
        ..missing = [
          [wanted.movie('Films', 1, title: 'Alpha')],
        ];
      await _wall(wanted, tester);

      await tester.longPress(_card('Alpha'));
      await tester.pumpAndSettle();
      expect(find.text('Select'), findsOneWidget);
      await tester.tap(find.text('Look for Alpha'));
      await tester.pumpAndSettle();
      expect(server.searches, [
        [1],
      ]);
      expect(find.text('Films accepted a search for Alpha.'), findsOneWidget);
      await _finish(tester, wanted);
    });

    testWidgets('unmonitor it, where the service can', (tester) async {
      final wanted = await _start(tester, names: ['Shows']);
      final server = wanted.server('Shows')
        ..controlled = true
        ..missing = [
          [wanted.episode('Shows', 1)],
        ];
      await _wall(wanted, tester);

      await tester.longPress(_card('The Show'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Unmonitor The Show S01E01'));
      await tester.pumpAndSettle();
      expect(find.text('Unmonitor 1 episode?'), findsOneWidget);
      await tester.tap(find.text('Unmonitor 1 episode'));
      await tester.pumpAndSettle();
      expect(server.monitoring, ['unmonitor 1']);
      await _finish(tester, wanted);
    });

    testWidgets('offer no monitoring where the service cannot', (tester) async {
      final wanted = await _start(tester);
      wanted.server('Films').missing = [
        [wanted.movie('Films', 1, title: 'Alpha')],
      ];
      await _wall(wanted, tester);

      await tester.longPress(_card('Alpha'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Unmonitor'), findsNothing);
      expect(find.textContaining('Monitor '), findsNothing);
      await _finish(tester, wanted);
    });
  });

  group('artwork', () {
    testWidgets('asks for the poster when it is on', (tester) async {
      final spy = ArtworkSpy();
      final wanted = await _start(tester);
      wanted.server('Films').missing = [
        [wanted.movie('Films', 1, images: _poster('one'))],
      ];
      await _wall(wanted, tester, overrides: [spy.override]);

      expect(spy.asked, contains(Uri.parse('https://images.invalid/one.jpg')));
      await _finish(tester, wanted);
    });

    testWidgets('off makes no request and draws no picture from the network', (
      tester,
    ) async {
      final counter = _CountingHttp();
      final previous = HttpOverrides.current;
      HttpOverrides.global = counter;
      addTearDown(() => HttpOverrides.global = previous);
      final spy = ArtworkSpy();
      final wanted = await _start(tester);
      await wanted.app.services.preferences.setLoadThirdPartyArtwork(false);
      wanted.server('Films').missing = [
        [
          wanted.movie('Films', 1, title: 'Alpha', images: _poster('one')),
          wanted.movie('Films', 2, title: 'Beta', images: _poster('two')),
        ],
      ];
      await _wall(wanted, tester, overrides: [spy.override]);

      expect(_cards, findsNWidgets(2));
      expect(spy.served, isEmpty);
      expect(counter.clients, 0);
      final pictures = find.byWidgetPredicate((widget) {
        if (widget is Image || widget is FadeInImage) return true;
        if (widget is DecoratedBox) {
          final decoration = widget.decoration;
          return decoration is BoxDecoration && decoration.image != null;
        }
        return false;
      }, skipOffstage: false);
      for (final element in pictures.evaluate()) {
        final widget = element.widget;
        if (widget is Image) {
          var provider = widget.image;
          while (provider is ResizeImage) {
            provider = provider.imageProvider;
          }
          expect(provider, isA<AssetImage>());
        } else {
          fail('a picture other than a bundled asset: $widget');
        }
      }
      expect(find.text('Alpha'), findsWidgets);
      await _finish(tester, wanted);
    });
  });

  group('the targets', () {
    testWidgets('are 48 dp, with the tap target as well', (tester) async {
      final wanted = await _start(tester);
      wanted.server('Films').missing = [
        [wanted.movie('Films', 1)],
      ];
      await _wall(wanted, tester);

      expect(tester.getSize(_look).height, greaterThanOrEqualTo(48));
      expect(tester.getSize(_look).width, greaterThanOrEqualTo(48));
      final more = find.byTooltip('More options');
      expect(tester.getSize(more).height, greaterThanOrEqualTo(48));
      expect(tester.getSize(more).width, greaterThanOrEqualTo(48));

      await startSelecting(tester);
      for (final label in ['Cancel']) {
        final size = tester.getSize(
          find.ancestor(
            of: find.text(label),
            matching: find.byType(TextButton),
          ),
        );
        expect(size.height, greaterThanOrEqualTo(48), reason: label);
        expect(size.width, greaterThanOrEqualTo(48), reason: label);
      }
      await _finish(tester, wanted);
    });

    testWidgets('are labelled and reachable by a screen reader', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final wanted = await _start(tester, size: const Size(320, 640));
      wanted.server('Films').missing = [
        [wanted.movie('Films', 1, title: 'Alpha')],
      ];
      await _wall(wanted, tester);

      expect(
        find.bySemanticsLabel('Look for everything on this list'),
        findsOneWidget,
      );
      expect(find.byTooltip('More options'), findsOneWidget);
      await expectAccessibleThroughout(tester);
      await startSelecting(tester);
      await tester.tap(_card('Alpha'));
      await tester.pump();
      expect(
        find.bySemanticsLabel('Look for the 1 selected item'),
        findsOneWidget,
      );
      expect(_node(tester, 'Alpha').label, contains('Selected'));
      await expectAccessibleThroughout(tester);
      semantics.dispose();
      await _finish(tester, wanted);
    });
  });

  group('large text at 320 dp', () {
    const scales = [1.0, 1.15, 1.3, 1.5, 2.0, 2.5, 3.0];
    for (final (name, dark, black) in [
      ('light', false, false),
      ('dark', true, false),
      ('true black', true, true),
    ]) {
      for (final scale in scales) {
        testWidgets('fits at $scale times text, $name', (tester) async {
          tester.platformDispatcher.platformBrightnessTestValue = dark
              ? Brightness.dark
              : Brightness.light;
          addTearDown(tester.platformDispatcher.clearAllTestValues);
          final wanted = await _start(
            tester,
            names: ['Films', 'Shows'],
            size: const Size(320, 900),
          );
          wanted.server('Films').missing = [
            [
              wanted.movie(
                'Films',
                1,
                title: 'A film with a title long enough to wrap twice',
                digitalRelease: DateTime(DateTime.now().year - 1, 3, 4),
              ),
              wanted.movie('Films', 2, state: ItemState.unreleased),
            ],
          ];
          wanted.server('Shows').missing = [
            [
              wanted.episode(
                'Shows',
                3,
                series: 'A series with a title long enough to wrap',
              ),
            ],
          ];
          await _wall(wanted, tester, textScale: scale, trueBlack: black);

          expect(tester.takeException(), isNull);
          final text = find.descendant(
            of: _cards,
            matching: find.byType(RichText),
          );
          expectTextFits(text);
          for (final element in text.evaluate()) {
            final paragraph = element.renderObject! as RenderParagraph;
            if (paragraph.text.toPlainText().contains('long enough')) continue;
            expect(
              paragraph.didExceedMaxLines,
              isFalse,
              reason: '"${paragraph.text.toPlainText()}" is cut off',
            );
          }
          expectTextFits(
            find.descendant(
              of: find.byType(FilledButton),
              matching: find.byType(RichText),
            ),
          );
          await startSelecting(tester);
          expect(tester.takeException(), isNull);
          await _finish(tester, wanted);
        });
      }
    }
  });

  group('the edges', () {
    for (final (width, margin) in [
      (360.0, 16.0),
      (600.0, 24.0),
      (1000.0, 80.0),
      (1200.0, 180.0),
    ]) {
      for (final direction in TextDirection.values) {
        testWidgets('are $margin dp at $width wide, $direction', (
          tester,
        ) async {
          final wanted = await _start(tester, size: Size(width, 900));
          wanted.server('Films').missing = [
            [wanted.movie('Films', 1, title: 'Alpha')],
          ];
          await _wall(wanted, tester, direction: direction);

          final heading = tester.getRect(find.text('Films').first);
          final button = tester.getRect(_look);
          final card = tester.getRect(_card('Alpha'));
          final ltr = direction == TextDirection.ltr;
          for (final (what, rect) in [
            ('heading', heading),
            ('button', button),
            ('card', card),
          ]) {
            final edge = ltr ? rect.left : width - rect.right;
            expect(edge, margin, reason: what);
          }
          await _finish(tester, wanted);
        });
      }
    }
  });
}
