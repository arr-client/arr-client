import 'dart:async';

import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

class _Sharer implements TextSharer {
  final shared = <String>[];
  Exception? fails;

  @override
  Future<void> share(String text) async {
    shared.add(text);
    if (fails case final error?) throw error;
  }
}

class _Breaking implements TextSharer {
  @override
  Future<void> share(String text) async => throw StateError('broken');
}

class _Waiting implements TextSharer {
  _Waiting(this.later);

  final Completer<void> later;

  @override
  Future<void> share(String text) => later.future;
}

const _film = ShareTitle(
  title: 'Dune: Part Two',
  kind: ShareKind.film,
  year: 2024,
  link: null,
);

const _bare = ShareTitle(title: 'Untitled', kind: ShareKind.film);

Widget _app(
  TextSharer sharer,
  ShareTitle shared, {
  double scale = 1,
  TextDirection direction = TextDirection.ltr,
  ThemeData? theme,
}) => MaterialApp(
  theme: theme ?? ArrTheme.light(),
  localizationsDelegates: uiLocalizationsDelegates,
  supportedLocales: UiLocalizations.supportedLocales,
  builder: (context, child) => Directionality(
    textDirection: direction,
    child: MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(textScaler: TextScaler.linear(scale)),
      child: TextSharerScope(sharer: sharer, child: child!),
    ),
  ),
  home: Scaffold(
    appBar: AppBar(
      title: const Text('A very long title that wraps over several lines'),
      actions: [
        IconButton(
          icon: const Icon(Icons.refresh),
          tooltip: 'Refresh',
          onPressed: () {},
        ),
        ShareTitleButton(shared),
      ],
    ),
  ),
);

void _small(WidgetTester tester) {
  tester.view.physicalSize = const Size(320, 568);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets('a failure after the page is closed is dropped quietly', (
    tester,
  ) async {
    final later = Completer<void>();
    final sharer = _Waiting(later);
    await tester.pumpWidget(_app(sharer, _film));

    await tester.tap(find.byTooltip('Share title'));
    await tester.pump();
    await tester.pumpWidget(const SizedBox());
    later.completeError(Exception('closed'));
    await tester.pump();

    expect(tester.takeException(), isNull);
  });

  testWidgets('the system sharer sends the text on the channel Android reads', (
    tester,
  ) async {
    final calls = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemTextSharer.channel,
      (call) async {
        calls.add(call);
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemTextSharer.channel,
        null,
      ),
    );

    await const SystemTextSharer().share('Dune (2021)');

    expect(SystemTextSharer.channel.name, 'io.github.arrclient.app/share');
    expect(calls.single.method, 'shareText');
    expect(calls.single.arguments, 'Dune (2021)');
  });

  testWidgets('an error that is not an exception shows the message too', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_Breaking(), _film));

    await tester.tap(find.byTooltip('Share title'));
    await tester.pump();

    expect(
      find.text('Sharing is not available on this device'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('tapping Share hands the text over once', (tester) async {
    final sharer = _Sharer();
    await tester.pumpWidget(_app(sharer, _film));

    await tester.tap(find.byTooltip('Share title'));
    await tester.pump();

    expect(sharer.shared, ['Dune: Part Two (2024)']);
  });

  testWidgets('a title with no year and no page shares its name alone', (
    tester,
  ) async {
    final sharer = _Sharer();
    await tester.pumpWidget(_app(sharer, _bare));

    await tester.tap(find.byTooltip('Share title'));
    await tester.pump();

    expect(sharer.shared, ['Untitled']);
  });

  testWidgets('a share sheet that cannot open says so', (tester) async {
    final sharer = _Sharer()..fails = Exception('no sheet');
    await tester.pumpWidget(_app(sharer, _film));

    await tester.tap(find.byTooltip('Share title'));
    await tester.pump();

    expect(
      find.text('Sharing is not available on this device'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('the button is named Share title and is a 48 dp button', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_app(_Sharer(), _film));

    final node = tester.getSemantics(find.byTooltip('Share title'));
    expect(node.tooltip, 'Share title');
    expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
    final size = tester.getSize(find.byType(ShareTitleButton));
    expect(size.width, greaterThanOrEqualTo(48));
    expect(size.height, greaterThanOrEqualTo(48));
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    handle.dispose();
  });

  for (final direction in TextDirection.values) {
    for (final dark in [false, true]) {
      testWidgets(
        'fits 320 dp from 1.0 to 3.0 times text, $direction, dark $dark',
        (tester) async {
          _small(tester);
          for (var scale = 1.0; scale <= 3.0; scale += 0.25) {
            await tester.pumpWidget(
              _app(
                _Sharer(),
                _film,
                scale: scale,
                direction: direction,
                theme: dark ? ArrTheme.dark() : ArrTheme.light(),
              ),
            );

            final rect = tester.getRect(find.byType(ShareTitleButton));
            expect(rect.width, greaterThanOrEqualTo(48), reason: '$scale');
            expect(rect.height, greaterThanOrEqualTo(48), reason: '$scale');
            expect(rect.left, greaterThanOrEqualTo(0), reason: '$scale');
            expect(rect.right, lessThanOrEqualTo(320), reason: '$scale');
            expect(tester.takeException(), isNull, reason: '$scale');
          }
        },
      );
    }
  }

  testWidgets('in right to left the button sits at the left edge', (
    tester,
  ) async {
    _small(tester);
    await tester.pumpWidget(
      _app(_Sharer(), _film, direction: TextDirection.rtl),
    );

    final share = tester.getRect(find.byType(ShareTitleButton));
    final refresh = tester.getRect(find.byTooltip('Refresh'));
    expect(share.left, lessThan(refresh.left));
    expect(share.left, lessThan(160));
  });
}
