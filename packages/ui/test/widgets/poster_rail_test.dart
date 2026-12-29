import 'dart:convert';

import 'package:core/core.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import 'app.dart';

class _Spy implements ArtworkLoader {
  _Spy({this.provider});

  final ImageProvider<Object>? provider;

  final asked = <MediaImage>[];

  @override
  ImageProvider<Object>? image(MediaImage image) {
    asked.add(image);
    return provider;
  }
}

final _pixel = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
);

const _poster = MediaImage(type: MediaImageType.poster);

const _chip = PosterChip(icon: Icons.check_circle, label: 'In library');

class _Rail {
  final built = <int>[];
  final tapped = <int>[];
  var seeAll = 0;

  Widget widget({
    int count = 12,
    ArtworkLoader? artwork,
    bool withStamp = false,
    bool seeAllButton = true,
  }) => PosterRail(
    title: 'Recently added',
    itemCount: count,
    withReason: true,
    readAt: withStamp ? DateTime(2026, 12, 19, 20, 4) : null,
    onSeeAll: seeAllButton ? () => seeAll++ : null,
    itemBuilder: (context, index, width) {
      built.add(index);
      return PosterCard(
        kind: MediaKind.series,
        images: const [_poster],
        artwork: artwork,
        title: 'Title $index',
        detail: '2024, series',
        reason: 'New episode tonight',
        chip: _chip,
        width: width,
        index: index,
        count: count,
        onTap: () => tapped.add(index),
      );
    },
  );
}

Widget _page(Widget body, {TextDirection? direction}) => testApp(
  direction == null
      ? SingleChildScrollView(child: body)
      : Directionality(
          textDirection: direction,
          child: SingleChildScrollView(child: body),
        ),
  textScale: null,
);

void main() {
  testWidgets('builds only the cards near the screen', (tester) async {
    useScreenSize(tester, narrowWidth);
    final rail = _Rail();
    await tester.pumpWidget(_page(rail.widget(count: 400)));
    final first = find.byType(PosterCard, skipOffstage: false);
    expect(first, findsWidgets);
    expect(first.evaluate().length, lessThan(12));
    expect(rail.built.toSet().length, lessThan(12));
    expect(rail.built, isNot(contains(399)));

    await tester.drag(find.byType(ListView), const Offset(-50000, 0));
    await tester.pumpAndSettle();
    expect(rail.built, contains(399));
    expect(
      find.byType(PosterCard, skipOffstage: false).evaluate().length,
      lessThan(12),
    );
    expect(find.text('Title 399'), findsWidgets);
    expect(find.text('Title 0'), findsNothing);
  });

  testWidgets('the rail is a labelled list with a heading', (tester) async {
    useScreenSize(tester, narrowWidth);
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_page(_Rail().widget()));
    expect(find.bySemanticsLabel('Recently added, 12 titles'), findsOneWidget);
    expect(
      tester.getSemantics(find.text('Recently added')).flagsCollection.isHeader,
      isTrue,
    );
    expect(find.bySemanticsLabel('See all Recently added'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('a one title rail says title, not titles', (tester) async {
    useScreenSize(tester, narrowWidth);
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_page(_Rail().widget(count: 1)));
    expect(find.bySemanticsLabel('Recently added, 1 title'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('each card says its title, state in words and place', (
    tester,
  ) async {
    useScreenSize(tester, narrowWidth);
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_page(_Rail().widget()));
    expect(
      find.bySemanticsLabel(
        'Title 2, In library, New episode tonight, 3 of 12',
      ),
      findsOneWidget,
    );
    expect(
      tester
          .getSemantics(
            find.bySemanticsLabel(
              'Title 0, In library, New episode tonight, 1 of 12',
            ),
          )
          .flagsCollection
          .isButton,
      isTrue,
    );
    handle.dispose();
  });

  testWidgets('the corner chip has an icon and a word from 104 dp', (
    tester,
  ) async {
    Widget card(double width) => testApp(
      Center(
        child: PosterCard(
          kind: MediaKind.movie,
          images: const [_poster],
          artwork: null,
          title: 'Heat',
          chip: _chip,
          width: width,
        ),
      ),
    );
    await tester.pumpWidget(card(104));
    expect(find.text('In library'), findsOneWidget);
    expect(find.byIcon(Icons.check_circle), findsOneWidget);
    await tester.pumpWidget(card(90));
    expect(find.text('In library'), findsNothing);
    expect(find.byIcon(Icons.check_circle), findsOneWidget);
  });

  testWidgets('a card with no state or place says its title', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      testApp(
        const PosterCard(
          kind: MediaKind.movie,
          images: [_poster],
          artwork: null,
          title: 'Heat',
          width: 104,
        ),
      ),
    );
    expect(find.bySemanticsLabel('Heat'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('cards and See all are at least 48 dp and can be tapped', (
    tester,
  ) async {
    useScreenSize(tester, narrowWidth);
    final rail = _Rail();
    await tester.pumpWidget(_page(rail.widget()));
    final card = tester.getSize(find.byType(PosterCard).first);
    expect(card.width, greaterThanOrEqualTo(48));
    expect(card.height, greaterThanOrEqualTo(48));
    final button = tester.getSize(find.byType(TextButton));
    expect(button.height, greaterThanOrEqualTo(48));
    await tester.tap(find.text('Title 1').last);
    expect(rail.tapped, [1]);
    await tester.tap(find.text('See all'));
    expect(rail.seeAll, 1);
  });

  testWidgets('without a See all handler there is no button', (tester) async {
    await tester.pumpWidget(_page(_Rail().widget(seeAllButton: false)));
    expect(find.text('See all'), findsNothing);
  });

  testWidgets('the next card peeks at the edge at 320 dp', (tester) async {
    useScreenSize(tester, narrowWidth);
    await tester.pumpWidget(_page(_Rail().widget()));
    final edges = [
      for (final card in find.byType(PosterCard).evaluate())
        tester.getRect(find.byWidget(card.widget)),
    ];
    expect(
      edges.where(
        (rect) => rect.left < narrowWidth && rect.right > narrowWidth,
      ),
      isNotEmpty,
    );
    expect(edges.where((rect) => rect.right <= narrowWidth).length, 2);
  });

  testWidgets('posters are 104 dp wide on a phone and 128 from 600 dp', (
    tester,
  ) async {
    useScreenSize(tester, narrowWidth);
    await tester.pumpWidget(_page(_Rail().widget()));
    expect(tester.getSize(find.byType(PosterCard).first).width, 104);
    useScreenSize(tester, 700);
    await tester.pumpWidget(_page(_Rail().widget()));
    expect(tester.getSize(find.byType(PosterCard).first).width, 128);
  });

  testWidgets('tab walks See all, then the cards in order', (tester) async {
    useScreenSize(tester, narrowWidth);
    await tester.pumpWidget(_page(_Rail().widget()));
    final seen = <String>[];
    for (var i = 0; i < 4; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      final context = FocusManager.instance.primaryFocus!.context!;
      final card = context.findAncestorWidgetOfExactType<PosterCard>();
      seen.add(card?.title ?? 'other');
    }
    expect(seen, ['other', 'Title 0', 'Title 1', 'Title 2']);
  });

  testWidgets('enter opens the focused card', (tester) async {
    useScreenSize(tester, narrowWidth);
    final rail = _Rail();
    await tester.pumpWidget(_page(rail.widget()));
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(rail.tapped, [0]);
  });

  testWidgets('the rail starts at the right edge in right to left', (
    tester,
  ) async {
    useScreenSize(tester, narrowWidth);
    await tester.pumpWidget(
      _page(_Rail().widget(), direction: TextDirection.rtl),
    );
    final first = tester.getRect(find.byType(PosterCard).first);
    expect(first.right, narrowWidth - screenMargin(narrowWidth));
    final heading = tester.getRect(find.text('Recently added'));
    expect(heading.right, narrowWidth - screenMargin(narrowWidth));
    final button = tester.getRect(find.byType(TextButton));
    expect(button.left, lessThan(heading.left));
  });

  testWidgets('shows the read stamp beside the heading when given one', (
    tester,
  ) async {
    await tester.pumpWidget(_page(_Rail().widget(withStamp: true)));
    expect(find.byType(ReadStamp), findsOneWidget);
    expect(find.textContaining('Read at'), findsOneWidget);
    await tester.pumpWidget(_page(_Rail().widget()));
    expect(find.byType(ReadStamp), findsNothing);
  });

  group('artwork', () {
    testWidgets('off: no image is asked for and the tile has the title', (
      tester,
    ) async {
      useScreenSize(tester, narrowWidth);
      await tester.pumpWidget(_page(_Rail().widget()));
      expect(find.byType(Image), findsNothing);
      expect(find.text('Title 0'), findsWidgets);
      expect(find.text('2024, series'), findsWidgets);
    });

    testWidgets('refused by the loader: no image, a typographic tile', (
      tester,
    ) async {
      useScreenSize(tester, narrowWidth);
      final spy = _Spy();
      await tester.pumpWidget(_page(_Rail().widget(artwork: spy)));
      expect(find.byType(Image), findsNothing);
      expect(
        find.descendant(
          of: find.byType(ArtworkPlaceholder).first,
          matching: find.text('Title 0'),
        ),
        findsOneWidget,
      );
      expect(
        tester
            .widget<ArtworkPlaceholder>(find.byType(ArtworkPlaceholder).first)
            .typographic,
        isTrue,
      );
    });

    testWidgets('a picture that fails falls back to the typographic tile', (
      tester,
    ) async {
      useScreenSize(tester, narrowWidth);
      final spy = _Spy(provider: MemoryImage(Uint8List.fromList([1, 2, 3])));
      await tester.pumpWidget(_page(_Rail().widget(artwork: spy)));
      for (var i = 0; i < 4; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump(const Duration(milliseconds: 200));
      }
      expect(tester.takeException(), isNull);
      expect(
        find.descendant(
          of: find.byType(ArtworkPlaceholder).first,
          matching: find.text('Title 0'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('the size asked for is bounded to the shown size', (
      tester,
    ) async {
      useScreenSize(tester, narrowWidth * 3, 1920);
      tester.view.devicePixelRatio = 3;
      final spy = _Spy(provider: MemoryImage(_pixel));
      await tester.pumpWidget(_page(_Rail().widget(artwork: spy)));
      final images = tester.widgetList<Image>(find.byType(Image)).toList();
      expect(images, isNotEmpty);
      for (final image in images) {
        final provider = image.image;
        expect(provider, isA<ResizeImage>());
        final width = (provider as ResizeImage).width!;
        expect(width, greaterThanOrEqualTo(104 * 3));
        expect(width, lessThanOrEqualTo(104 * 3 + 64));
      }
    });

    testWidgets('pictures fade in, and do not when motion is reduced', (
      tester,
    ) async {
      Future<int> fades({required bool reduced}) async {
        await tester.pumpWidget(
          MediaQuery(
            data: MediaQueryData(disableAnimations: reduced),
            child: _page(
              _Rail().widget(artwork: _Spy(provider: MemoryImage(_pixel))),
            ),
          ),
        );
        return find
            .descendant(
              of: find.byType(PosterCard).first,
              matching: find.byType(AnimatedOpacity),
            )
            .evaluate()
            .length;
      }

      expect(await fades(reduced: false), 1);
      expect(await fades(reduced: true), 0);
    });
  });

  group('square covers', () {
    Widget rail({bool square = true}) => PosterRail(
      title: 'New for you',
      itemCount: 3,
      square: square,
      itemBuilder: (context, index, width) => PosterCard(
        kind: MediaKind.album,
        images: const [],
        artwork: null,
        title: 'Album $index',
        width: width,
        square: square,
        chip: const PosterChip(
          icon: Icons.check_circle,
          label: 'Downloaded',
          color: Color(0xFF00AA00),
        ),
      ),
    );

    testWidgets('a square cover is as tall as it is wide', (tester) async {
      useScreenSize(tester, narrowWidth);
      await tester.pumpWidget(_page(rail()));
      final cover = tester.getSize(find.byType(ArtworkPoster).first);
      expect(cover.width, 104);
      expect(cover.height, 104);
    });

    testWidgets('a poster is still two thirds', (tester) async {
      useScreenSize(tester, narrowWidth);
      await tester.pumpWidget(_page(rail(square: false)));
      final cover = tester.getSize(find.byType(ArtworkPoster).first);
      expect(cover.height, 156);
    });

    testWidgets('the rail is only as tall as its square cards', (tester) async {
      useScreenSize(tester, narrowWidth);
      await tester.pumpWidget(_page(rail()));
      final card = tester.getSize(find.byType(PosterCard).first);
      final list = tester.getSize(find.byType(ListView));
      expect(list.height, greaterThanOrEqualTo(card.height));
      expect(list.height, lessThan(card.height + 8));
    });

    testWidgets('the chip icon takes the colour it is given', (tester) async {
      useScreenSize(tester, narrowWidth);
      await tester.pumpWidget(_page(rail()));
      final icon = tester.widget<Icon>(find.byIcon(Icons.check_circle).first);
      expect(icon.color, const Color(0xFF00AA00));
      expect(find.text('Downloaded'), findsWidgets);
    });
  });

  group('accessible', () {
    for (var step = 0; step <= 8; step++) {
      final scale = 1.0 + step * 0.25;
      for (final artwork in [false, true]) {
        testWidgets(
          'at 320 dp, text $scale, ${artwork ? 'pictures' : 'no pictures'}',
          (tester) async {
            useScreenSize(tester, narrowWidth);
            useTextScale(tester, scale);
            await tester.pumpWidget(
              _page(
                _Rail().widget(
                  withStamp: true,
                  artwork: artwork ? _Spy(provider: MemoryImage(_pixel)) : null,
                ),
              ),
            );
            await expectAccessible(tester);
            expect(tester.takeException(), isNull);
          },
        );
      }
    }

    testWidgets('after scrolling to the last card', (tester) async {
      useScreenSize(tester, narrowWidth);
      useTextScale(tester, 3);
      await tester.pumpWidget(_page(_Rail().widget()));
      await tester.drag(find.byType(ListView), const Offset(-50000, 0));
      await tester.pumpAndSettle();
      await expectAccessible(tester);
    });
  });

  double listHeight(WidgetTester tester) => tester
      .getSize(
        find
            .ancestor(
              of: find.byType(ListView),
              matching: find.byType(SizedBox),
            )
            .first,
      )
      .height;

  Widget extras({String? note, double? extraHeight}) => PosterRail(
    title: 'Missed it?',
    itemCount: 2,
    note: note,
    extraHeight: extraHeight ?? 0,
    itemBuilder: (context, index, width) => SizedBox(width: width),
  );

  testWidgets('a note shows under the heading', (tester) async {
    useScreenSize(tester, narrowWidth);
    await tester.pumpWidget(_page(extras(note: 'Popular and trending')));
    expect(find.text('Popular and trending'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Popular and trending')).dy,
      greaterThanOrEqualTo(tester.getBottomLeft(find.text('Missed it?')).dy),
    );
  });

  testWidgets('without a note nothing extra is built', (tester) async {
    useScreenSize(tester, narrowWidth);
    await tester.pumpWidget(_page(extras()));
    final heading = tester.getSize(find.text('Missed it?').first).height;
    final column = find.ancestor(
      of: find.text('Missed it?'),
      matching: find.byType(Column),
    );
    expect(
      tester.getSize(column.first).height,
      moreOrLessEquals(heading, epsilon: 1),
    );
    expect(
      find.descendant(of: column.first, matching: find.byType(Text)),
      findsOneWidget,
    );
  });

  testWidgets('extra height makes the list exactly that much taller', (
    tester,
  ) async {
    useScreenSize(tester, narrowWidth);
    await tester.pumpWidget(_page(extras()));
    final plain = listHeight(tester);
    await tester.pumpWidget(_page(extras(extraHeight: 48)));
    expect(listHeight(tester), plain + 48);
  });

  testWidgets('an extra reason line makes the list one line taller and '
      'lets the reason use it', (tester) async {
    useScreenSize(tester, narrowWidth);
    Widget rail({int extra = 0}) => PosterRail(
      title: 'Missed it?',
      itemCount: 1,
      withReason: true,
      extraReasonLines: extra,
      itemBuilder: (context, index, width) => PosterCard(
        kind: MediaKind.movie,
        images: const [],
        artwork: null,
        title: 'Film',
        width: width,
        reason: 'A reason that is long enough to need more than one line',
        extraReasonLines: extra,
      ),
    );
    await tester.pumpWidget(_page(rail()));
    final plain = listHeight(tester);
    final reason = find.textContaining('A reason that');
    expect(tester.renderObject<RenderParagraph>(reason).maxLines, 1);
    await tester.pumpWidget(_page(rail(extra: 1)));
    final context = tester.element(find.byType(PosterRail));
    final width = PosterCard.widthFor(narrowWidth);
    expect(
      listHeight(tester),
      PosterCard.heightFor(
        context,
        width: width,
        reason: true,
        extraReasonLines: 1,
      ),
    );
    expect(listHeight(tester), greaterThan(plain));
    expect(tester.renderObject<RenderParagraph>(reason).maxLines, 2);
  });

  for (final scale in [1.5, 2.0, 3.0]) {
    testWidgets('a long heading is cut at three lines unless the rail asks for '
        'more, at $scale times the text', (tester) async {
      useScreenSize(tester, narrowWidth);
      useTextScale(tester, scale);
      const title = 'More by An Artist With A Rather Long Name Indeed';

      RenderParagraph heading() => tester.renderObject<RenderParagraph>(
        find.descendant(
          of: find.byType(PosterRail),
          matching: find.text(title),
        ),
      );

      Widget rail({int? lines}) => _page(
        PosterRail(
          title: title,
          itemCount: 1,
          titleLines: lines ?? 3,
          itemBuilder: (context, index, width) => const SizedBox.shrink(),
        ),
      );

      await tester.pumpWidget(rail());
      expect(heading().didExceedMaxLines, isTrue);

      await tester.pumpWidget(rail(lines: 12));
      expect(heading().didExceedMaxLines, isFalse);
      expect(heading().maxLines, 12);
    });
  }

  testWidgets('a spoken title replaces the heading in the spoken name only', (
    tester,
  ) async {
    useScreenSize(tester, narrowWidth);
    final semantics = tester.ensureSemantics();
    Widget rail({String? spoken}) => PosterRail(
      title: 'New since Tuesday: 2 titles',
      spokenTitle: spoken,
      itemCount: 2,
      itemBuilder: (context, index, width) => PosterCard(
        kind: MediaKind.movie,
        images: const [],
        artwork: null,
        title: 'Film $index',
        width: width,
      ),
    );
    await tester.pumpWidget(_page(rail()));
    expect(
      find.bySemanticsLabel('New since Tuesday: 2 titles, 2 titles'),
      findsOneWidget,
    );
    await tester.pumpWidget(_page(rail(spoken: 'New since Tuesday')));
    expect(
      find.bySemanticsLabel('New since Tuesday, 2 titles'),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel('New since Tuesday: 2 titles, 2 titles'),
      findsNothing,
    );
    expect(find.text('New since Tuesday: 2 titles'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('the heading keeps three lines unless more are asked for', (
    tester,
  ) async {
    useScreenSize(tester, narrowWidth);
    Widget rail({int? lines}) => PosterRail(
      title: 'A heading that is long enough to need many lines of the page',
      itemCount: 1,
      titleLines: lines ?? 3,
      itemBuilder: (context, index, width) => PosterCard(
        kind: MediaKind.movie,
        images: const [],
        artwork: null,
        title: 'Film',
        width: width,
      ),
    );
    int linesOf() => tester
        .renderObject<RenderParagraph>(find.textContaining('A heading that'))
        .maxLines!;
    await tester.pumpWidget(_page(rail()));
    expect(linesOf(), 3);
    await tester.pumpWidget(_page(rail(lines: 9)));
    expect(linesOf(), 9);
  });

  testWidgets('the default leaves the list height unchanged', (tester) async {
    useScreenSize(tester, narrowWidth);
    await tester.pumpWidget(_page(extras()));
    final width = PosterCard.widthFor(narrowWidth);
    final context = tester.element(find.byType(PosterRail));
    expect(listHeight(tester), PosterCard.heightFor(context, width: width));
  });
}
