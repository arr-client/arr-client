import 'package:core/core.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/testing/text_fits.dart';
import 'package:ui/ui.dart';

import 'app.dart';

final _breakpoints = <double, double>{
  360: 16,
  599: 16,
  600: 24,
  839: 24,
  840: 24,
  1199: 179.5,
  1200: 180,
};

Widget _rail() => PosterRail(
  title: 'Recently added',
  itemCount: 6,
  onSeeAll: () {},
  itemBuilder: (context, index, width) => PosterCard(
    kind: MediaKind.series,
    images: const [MediaImage(type: MediaImageType.poster)],
    artwork: null,
    title: 'Title $index',
    detail: '2024, series',
    width: width,
    index: index,
    count: 6,
    onTap: () {},
  ),
);

class _PageRow extends StatelessWidget {
  const _PageRow();

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsetsDirectional.symmetric(horizontal: pageMargin(context)),
    child: const Text('A row on the page'),
  );
}

Widget _page(Widget body, {TextDirection direction = TextDirection.ltr}) =>
    testApp(
      Directionality(
        textDirection: direction,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [const _PageRow(), body],
          ),
        ),
      ),
      textScale: null,
    );

void main() {
  group('the page margin by width', () {
    _breakpoints.forEach((width, margin) {
      test('$width dp is $margin', () {
        expect(contentMargin(width), margin);
      });
    });
  });

  group('the rail edge is the page margin', () {
    _breakpoints.forEach((width, margin) {
      testWidgets('left to right at $width dp', (tester) async {
        useScreenSize(tester, width, 900);
        await tester.pumpWidget(_page(_rail()));
        final poster = tester.getRect(find.byType(PosterCard).first).left;
        final heading = tester.getTopLeft(find.text('Recently added')).dx;
        final row = tester.getTopLeft(find.text('A row on the page')).dx;
        expect(heading, margin);
        expect(poster, margin);
        expect(row, margin);
      });

      testWidgets('right to left at $width dp', (tester) async {
        useScreenSize(tester, width, 900);
        await tester.pumpWidget(_page(_rail(), direction: TextDirection.rtl));
        final poster = tester.getRect(find.byType(PosterCard).first).right;
        final heading = tester.getRect(find.text('Recently added')).right;
        final row = tester.getRect(find.text('A row on the page')).right;
        expect(heading, width - margin);
        expect(poster, width - margin);
        expect(row, width - margin);
      });
    });
  });

  group('the section heading', () {
    testWidgets('is a header in the rail heading style', (tester) async {
      await tester.pumpWidget(
        testApp(const SectionHeading('Health'), textScale: null),
      );
      final handle = tester.ensureSemantics();
      expect(
        tester.getSemantics(find.text('Health')),
        isSemantics(label: 'Health', isHeader: true),
      );
      final text = tester.widget<Text>(find.text('Health'));
      final context = tester.element(find.text('Health'));
      expect(text.style, CinemaText.railHeading(context));
      handle.dispose();
    });

    for (final (name, theme) in [
      ('light', ArrTheme.light()),
      ('dark', ArrTheme.dark()),
      ('true black', ArrTheme.dark(trueBlack: true)),
    ]) {
      testWidgets('is a header in the rail heading style in $name', (
        tester,
      ) async {
        final handle = tester.ensureSemantics();
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            localizationsDelegates: uiLocalizationsDelegates,
            supportedLocales: UiLocalizations.supportedLocales,
            home: const Scaffold(body: SectionHeading('Health')),
          ),
        );
        expect(
          tester.getSemantics(find.text('Health')),
          isSemantics(label: 'Health', isHeader: true),
        );
        final context = tester.element(find.text('Health'));
        expect(
          tester.widget<Text>(find.text('Health')).style,
          CinemaText.railHeading(context),
        );
        expect(CinemaText.railHeading(context).color, isNotNull);
        handle.dispose();
      });
    }

    testWidgets('a poster rail uses it for its title', (tester) async {
      await tester.pumpWidget(_page(_rail()));
      final heading = tester.widget<SectionHeading>(
        find.byType(SectionHeading),
      );
      expect(heading.text, 'Recently added');
    });

    test('the spacing is 8 dp under a heading and 24 dp between sections', () {
      expect(SectionSpacing.headingToContent, 8);
      expect(SectionSpacing.betweenSections, 24);
    });

    testWidgets('a rail leaves 8 dp between heading and posters', (
      tester,
    ) async {
      useScreenSize(tester, narrowWidth);
      await tester.pumpWidget(_page(_rail()));
      final heading = tester.getRect(find.byType(SectionHeading));
      final button = tester.getRect(find.byType(TextButton));
      final poster = tester.getRect(find.byType(PosterCard).first);
      expect(
        poster.top - (heading.bottom > button.bottom ? heading : button).bottom,
        8,
      );
    });

    testWidgets('a very long heading stops at three lines with an ellipsis', (
      tester,
    ) async {
      useScreenSize(tester, narrowWidth);
      const long =
          'Recently added to the library of every service on this phone '
          'and also everything the other people on the server added '
          'before this week and the weeks before that one as well';
      await tester.pumpWidget(
        testApp(
          const SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [SectionHeading('Health'), SectionHeading(long)],
            ),
          ),
          textScale: null,
        ),
      );
      final one = tester.getSize(find.text('Health')).height;
      final many = tester.getSize(find.text(long)).height;
      expect(many, closeTo(3 * one, 0.5));
      final paragraph = tester.renderObject<RenderParagraph>(find.text(long));
      expect(paragraph.didExceedMaxLines, isTrue);
      expect(paragraph.overflow, TextOverflow.ellipsis);
    });

    for (var step = 0; step <= 8; step++) {
      final scale = 1.0 + step * 0.25;
      testWidgets('a long heading fits at 320 dp, text $scale', (tester) async {
        useScreenSize(tester, narrowWidth);
        useTextScale(tester, scale);
        await tester.pumpWidget(
          testApp(
            const SingleChildScrollView(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: SectionHeading('Health'),
              ),
            ),
            textScale: null,
          ),
        );
        expectTextFits(find.byType(RichText));
        final shown = find.text('Health');
        expect(
          tester.getRect(shown).right,
          lessThanOrEqualTo(narrowWidth - 16),
        );
        final paragraph = tester.renderObject<RenderParagraph>(shown);
        expect(paragraph.didExceedMaxLines, isFalse);
        for (final word in const [(0, 6)]) {
          for (final box in paragraph.getBoxesForSelection(
            TextSelection(baseOffset: word.$1, extentOffset: word.$2),
          )) {
            expect(box.right, lessThanOrEqualTo(paragraph.size.width + 0.5));
          }
        }
        await expectAccessible(tester);
        expect(tester.takeException(), isNull);
      });
    }
  });
}
