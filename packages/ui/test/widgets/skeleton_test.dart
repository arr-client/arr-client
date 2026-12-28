import 'package:core/core.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

const _lightTheme = 0;
const _darkTheme = 1;
const _blackTheme = 2;

Widget app(
  Widget body, {
  double scale = 1,
  bool still = false,
  bool navigation = false,
  TextDirection direction = TextDirection.ltr,
  int theme = _lightTheme,
  bool system = false,
}) => MaterialApp(
  theme: ArrTheme.light(),
  darkTheme: ArrTheme.dark(trueBlack: theme == _blackTheme),
  themeMode: system
      ? ThemeMode.system
      : theme == _lightTheme
      ? ThemeMode.light
      : ThemeMode.dark,
  localizationsDelegates: uiLocalizationsDelegates,
  supportedLocales: UiLocalizations.supportedLocales,
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(
      textScaler: TextScaler.linear(scale),
      disableAnimations: still,
      accessibleNavigation: navigation,
    ),
    child: Directionality(textDirection: direction, child: child!),
  ),
  home: Scaffold(body: body),
);

StateScaffold<List<String>> scaffold(
  ViewState<List<String>> state, {
  WidgetBuilder? skeleton,
}) => StateScaffold<List<String>>(
  state: state,
  onRetry: () {},
  skeleton: skeleton,
  isEmpty: (items) => items.isEmpty,
  emptyMessage: 'Nothing here',
  builder: (context, items, {required isStale}) =>
      ListView(children: [for (final item in items) Text(item)]),
);

Widget rail(BuildContext context) => const PosterRailSkeleton();

Color blockColor(WidgetTester tester) =>
    (tester
                .widget<DecoratedBox>(
                  find
                      .descendant(
                        of: find.byType(SkeletonBlock).first,
                        matching: find.byType(DecoratedBox),
                      )
                      .first,
                )
                .decoration
            as BoxDecoration)
        .color!;

void main() {
  group('StateScaffold with a skeleton', () {
    testWidgets('loading shows the skeleton and no spinner', (tester) async {
      await tester.pumpWidget(
        app(scaffold(const ViewLoading(), skeleton: rail)),
      );

      expect(find.byType(PosterRailSkeleton), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    testWidgets('loading without a skeleton keeps the spinner', (tester) async {
      await tester.pumpWidget(app(scaffold(const ViewLoading())));

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.byType(LoadingSkeleton), findsNothing);
    });

    testWidgets('a failure shows the failure with Retry, never a skeleton', (
      tester,
    ) async {
      await tester.pumpWidget(
        app(scaffold(const ViewError(Unreachable()), skeleton: rail)),
      );

      expect(find.byType(LoadingSkeleton), findsNothing);
      expect(find.byType(SkeletonBlock), findsNothing);
      expect(find.widgetWithText(FilledButton, 'Retry'), findsOneWidget);
      expect(
        tester.getSize(find.widgetWithText(FilledButton, 'Retry')).height,
        greaterThanOrEqualTo(48),
      );
    });

    testWidgets('stale data keeps its content and shows no skeleton', (
      tester,
    ) async {
      await tester.pumpWidget(
        app(
          scaffold(
            ViewData(
              const ['Alien'],
              staleness: Staleness(
                fetchedAt: DateTime.now().subtract(const Duration(hours: 1)),
              ),
            ),
            skeleton: rail,
          ),
        ),
      );

      expect(find.text('Alien'), findsOneWidget);
      expect(find.byType(LoadingSkeleton), findsNothing);
    });

    testWidgets('current data replaces the skeleton', (tester) async {
      await tester.pumpWidget(
        app(scaffold(const ViewLoading(), skeleton: rail)),
      );
      await tester.pumpWidget(
        app(scaffold(const ViewData(['Alien']), skeleton: rail)),
      );

      expect(find.text('Alien'), findsOneWidget);
      expect(find.byType(LoadingSkeleton), findsNothing);
      expect(find.byType(SkeletonBlock), findsNothing);
    });

    testWidgets('empty data shows the empty message, not the skeleton', (
      tester,
    ) async {
      await tester.pumpWidget(
        app(scaffold(const ViewData(<String>[]), skeleton: rail)),
      );

      expect(find.text('Nothing here'), findsOneWidget);
      expect(find.byType(LoadingSkeleton), findsNothing);
    });
  });

  group('pulse', () {
    testWidgets('pulses while animations are allowed', (tester) async {
      await tester.pumpWidget(
        app(scaffold(const ViewLoading(), skeleton: rail)),
      );
      final first = blockColor(tester);
      await tester.pump(SkeletonPulse.period ~/ 2);

      expect(blockColor(tester), isNot(first));
      expect(tester.binding.hasScheduledFrame, isTrue);
    });

    testWidgets('starts on the raised surface colour', (tester) async {
      await tester.pumpWidget(
        app(scaffold(const ViewLoading(), skeleton: rail)),
      );

      expect(blockColor(tester), CinemaColors.light.raised);
    });

    testWidgets('is still with disableAnimations', (tester) async {
      await tester.pumpWidget(
        app(scaffold(const ViewLoading(), skeleton: rail), still: true),
      );
      final first = blockColor(tester);
      await tester.pump(SkeletonPulse.period ~/ 2);

      expect(blockColor(tester), first);
      expect(first, CinemaColors.light.raised);
      expect(tester.binding.hasScheduledFrame, isFalse);
      await tester.pumpAndSettle();
    });

    testWidgets('is still with accessibleNavigation', (tester) async {
      await tester.pumpWidget(
        app(scaffold(const ViewLoading(), skeleton: rail), navigation: true),
      );
      await tester.pump(SkeletonPulse.period ~/ 2);

      expect(blockColor(tester), CinemaColors.light.raised);
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testWidgets('stops when animations are switched off while shown', (
      tester,
    ) async {
      await tester.pumpWidget(
        app(scaffold(const ViewLoading(), skeleton: rail)),
      );
      await tester.pump(SkeletonPulse.period ~/ 3);
      await tester.pumpWidget(
        app(scaffold(const ViewLoading(), skeleton: rail), still: true),
      );
      await tester.pump(SkeletonPulse.period ~/ 2);

      expect(blockColor(tester), CinemaColors.light.raised);
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testWidgets('one animation drives every block', (tester) async {
      await tester.pumpWidget(
        app(
          const LoadingSkeleton(
            child: SingleChildScrollView(
              child: Column(
                children: [
                  PosterRailSkeleton(),
                  PosterRailSkeleton(),
                  PosterRailSkeleton(),
                ],
              ),
            ),
          ),
        ),
      );

      expect(
        find.byType(SkeletonBlock).evaluate().length,
        3 * (PosterRailSkeleton.count + 1),
      );
      expect(tester.binding.transientCallbackCount, 1);
    });

    testWidgets('leaves no ticker or frame behind once removed', (
      tester,
    ) async {
      await tester.pumpWidget(
        app(scaffold(const ViewLoading(), skeleton: rail)),
      );
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpWidget(app(const SizedBox()));
      await tester.pump(const Duration(seconds: 1));

      expect(tester.binding.transientCallbackCount, 0);
      expect(tester.binding.hasScheduledFrame, isFalse);
    });
  });

  group('semantics', () {
    testWidgets('the skeleton is one Loading live region', (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        app(
          scaffold(const ViewLoading(), skeleton: (_) => const TitleSkeleton()),
        ),
      );

      expect(find.bySemanticsLabel('Loading'), findsOneWidget);
      final node = tester.getSemantics(find.bySemanticsLabel('Loading'));
      expect(node.hasFlag(SemanticsFlag.isLiveRegion), isTrue);
      var labelled = 0;
      void walk(SemanticsNode node) {
        if (node.label.isNotEmpty) labelled++;
        node.visitChildren((child) {
          walk(child);
          return true;
        });
      }

      walk(tester.getSemantics(find.byType(Scaffold).first));
      expect(labelled, 1);
      semantics.dispose();
    });

    testWidgets('nothing under the skeleton is read on its own', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        app(
          const LoadingSkeleton(
            child: Column(
              children: [Text('Tile one'), Text('Tile two'), SkeletonBlock()],
            ),
          ),
        ),
      );

      expect(find.bySemanticsLabel('Loading'), findsOneWidget);
      expect(find.bySemanticsLabel('Tile one'), findsNothing);
      expect(find.bySemanticsLabel('Tile two'), findsNothing);
      semantics.dispose();
    });

    testWidgets('a grid of tiles is still one node', (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        app(
          scaffold(
            const ViewLoading(),
            skeleton: (_) => const PosterGridSkeleton(
              columns: 3,
              posterWidth: 90,
              extent: 180,
              padding: EdgeInsets.all(16),
            ),
          ),
        ),
      );

      expect(find.bySemanticsLabel('Loading'), findsOneWidget);
      semantics.dispose();
    });
  });

  group('layout', () {
    for (final width in [320.0, 599.0, 600.0, 840.0, 1200.0]) {
      testWidgets('rail posters match PosterCard at $width dp', (tester) async {
        useScreenSize(tester, width, 800);
        await tester.pumpWidget(app(const PosterRailSkeleton(), still: true));

        final poster = find.byType(SkeletonBlock).at(1);
        expect(
          tester.getSize(poster),
          Size(
            PosterCard.widthFor(width),
            PosterCard.widthFor(width) * PosterCard.aspect,
          ),
        );
      });
    }

    testWidgets('grid posters take the size and rows they are given', (
      tester,
    ) async {
      useScreenSize(tester, 400, 700);
      await tester.pumpWidget(
        app(
          const PosterGridSkeleton(
            columns: 3,
            posterWidth: 100,
            extent: 200,
            padding: EdgeInsets.fromLTRB(16, 4, 16, 16),
            mainSpacing: 16,
          ),
          still: true,
        ),
      );

      final posters = find.byWidgetPredicate(
        (widget) =>
            widget is SkeletonBlock &&
            widget.height == 150 &&
            widget.width == 100,
      );
      expect(posters, findsWidgets);
      expect(tester.getSize(posters.first), const Size(100, 150));
      expect(
        tester.getTopLeft(posters.at(1)).dx -
            tester.getTopLeft(posters.at(0)).dx,
        closeTo(100 + 8 + (400 - 32 - 3 * 100 - 2 * 8) / 3, 0.001),
      );
      expect(
        tester.getTopLeft(posters.at(3)).dy -
            tester.getTopLeft(posters.at(0)).dy,
        200 + 16,
      );
      expect(posters.evaluate().length % 3, 0);
    });

    for (final width in [320.0, 700.0, 1000.0, 1400.0]) {
      testWidgets('the title skeleton matches the title header at $width dp', (
        tester,
      ) async {
        useScreenSize(tester, width, 900);
        await tester.pumpWidget(app(const TitleSkeleton(), still: true));

        final margin = screenMargin(width);
        final inner = width - 2 * margin;
        final band = tester.getSize(find.byKey(TitleSkeleton.backdropKey));
        expect(band.width, inner);
        expect(
          band.height,
          inner * 9 / 16 > TitleHeader.maxBackdropHeight
              ? TitleHeader.maxBackdropHeight
              : inner * 9 / 16,
        );
        expect(
          tester.getSize(find.byKey(TitleSkeleton.posterKey)),
          const Size(TitleHeader.posterWidth, TitleHeader.posterWidth * 1.5),
        );
        expect(
          tester.getTopLeft(find.byKey(TitleSkeleton.backdropKey)).dx,
          margin,
        );
      });
    }

    testWidgets('the list skeleton rows keep the extent they are given', (
      tester,
    ) async {
      useScreenSize(tester, 400, 600);
      await tester.pumpWidget(
        app(
          const PosterListSkeleton(itemExtent: 120, posterWidth: 64),
          still: true,
        ),
      );

      final posters = find.byWidgetPredicate(
        (widget) => widget is SkeletonBlock && widget.width == 64,
      );
      expect(tester.getSize(posters.first), const Size(64, 96));
      expect(
        tester.getTopLeft(posters.at(1)).dy -
            tester.getTopLeft(posters.first).dy,
        120,
      );
      expect(posters.evaluate().length, 5);
    });
  });

  group('large text, themes, widths and direction', () {
    final shapes = <String, Widget>{
      'title': const TitleSkeleton(),
      'rails': const Column(
        children: [PosterRailSkeleton(), PosterRailSkeleton()],
      ),
      'grid': const PosterGridSkeleton(
        columns: 2,
        posterWidth: 120,
        extent: 220,
        padding: EdgeInsets.all(16),
      ),
      'list': const PosterListSkeleton(itemExtent: 140, posterWidth: 64),
    };
    for (final MapEntry(:key, :value) in shapes.entries) {
      for (final scale in [1.0, 1.5, 2.0, 2.5, 3.0]) {
        for (final theme in [_lightTheme, _darkTheme, _blackTheme]) {
          testWidgets('$key at 320 dp, ${scale}x text, theme $theme', (
            tester,
          ) async {
            useScreenSize(tester, 320, 568);
            await tester.pumpWidget(
              app(
                LoadingSkeleton(child: value),
                scale: scale,
                theme: theme,
              ),
            );
            await tester.pump(SkeletonPulse.period ~/ 2);

            expect(tester.takeException(), isNull);
          });
        }
      }

      for (final width in [600.0, 840.0, 1200.0]) {
        testWidgets('$key at $width dp', (tester) async {
          useScreenSize(tester, width, 800);
          await tester.pumpWidget(app(LoadingSkeleton(child: value)));
          await tester.pump(SkeletonPulse.period ~/ 2);

          expect(tester.takeException(), isNull);
        });
      }

      testWidgets('$key reads right to left', (tester) async {
        useScreenSize(tester, 320, 568);
        await tester.pumpWidget(
          app(LoadingSkeleton(child: value), direction: TextDirection.rtl),
        );

        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('right to left puts the rail start on the right', (
      tester,
    ) async {
      useScreenSize(tester, 320, 568);
      await tester.pumpWidget(
        app(
          const PosterRailSkeleton(),
          direction: TextDirection.rtl,
          still: true,
        ),
      );

      final first = tester.getTopRight(find.byType(SkeletonBlock).at(1));
      expect(first.dx, 320 - PosterRail.margin);
    });

    testWidgets('meets the accessibility guidelines', (tester) async {
      useScreenSize(tester, narrowWidth, 568);
      useTextScale(tester, largestTextScale);
      await tester.pumpWidget(
        app(
          scaffold(const ViewLoading(), skeleton: (_) => const TitleSkeleton()),
          still: true,
          system: true,
          scale: largestTextScale,
        ),
      );

      await expectAccessible(tester);
    });
  });
}
