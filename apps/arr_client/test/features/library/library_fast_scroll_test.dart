library;

import 'package:arr_client/app/localization.dart';
import 'package:arr_client/features/library/library_entry.dart';
import 'package:arr_client/features/library/library_fast_scroll.dart';
import 'package:arr_client/features/library/library_fast_scroll_index.dart';
import 'package:arr_client/features/library/library_fast_scroll_labels.dart';
import 'package:arr_client/features/library/library_query.dart';
import 'package:arr_client/features/library/library_tiles.dart';
import 'package:arr_client/src/l10n/generated/app_localizations.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';

import '../../app/fake_library.dart';
import '../../app/navigation_test.dart' show usePhone;
import '../../app/support.dart';
import 'library_screen_test.dart'
    show addServer, movie, openLibrary, pumpSome, start;
import 'ordering_support.dart';

const _letters = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';

List<Movie> _movies({int perLetter = 20, int? year}) => [
  for (var l = 0; l < _letters.length; l++)
    for (var n = 0; n < perLetter; n++)
      movie(
        '${_letters[l]}ale ${n.toString().padLeft(2, '0')}',
        id: l * 1000 + n + 1,
        year: year ?? 1980 + (l * perLetter + n) % 40,
        size: ((l * perLetter + n) % 7) * 6 * 1024 * 1024 * 1024,
      ),
];

LibraryEntry _entry(String title, {int? year}) => LibraryEntry(
  Movie(
    ref: ItemRef(
      instanceId: 'a',
      kind: MediaKind.movie,
      remoteId: title.hashCode,
    ),
    title: title,
    sortTitle: title.toLowerCase(),
    monitored: true,
    state: ItemState.downloaded,
    year: year,
  ),
);

FastScrollLabel _first(LibraryEntry entry) {
  final letter = fastScrollLetter(entry.sortKey);
  return (shown: letter, spoken: letter);
}

Finder get _handle => find.byIcon(Icons.unfold_more);

Finder get _scrollView => find.byType(CustomScrollView);

Finder _tileOf(String title) =>
    find.ancestor(of: find.text(title), matching: find.byType(LibraryGridTile));

Future<void> _openMovies(
  WidgetTester tester,
  List<Movie> items, {
  Size? size,
}) async {
  final app = await start(tester, size);
  await addServer(app, 'Films', FakeLibrary(items: items));
  await openLibrary(tester, app);
  await pumpSome(tester);
}

Future<void> _dragToBucket(WidgetTester tester, int bucket, int buckets) async {
  final area = tester.getSize(find.byType(LibraryFastScroll)).height;
  final travel = area - fastScrollHandleSize;
  final top = tester.getTopLeft(find.byType(LibraryFastScroll)).dy;
  final at = tester.getCenter(_handle).dy - fastScrollHandleSize / 2 - top;
  final gesture = await tester.startGesture(tester.getCenter(_handle));
  await gesture.moveBy(Offset(0, bucket / (buckets - 1) * travel - at));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
  _held = gesture;
}

TestGesture? _held;

Future<void> _release(WidgetTester tester) async {
  await _held!.up();
  _held = null;
  await pumpSome(tester);
}

double _tileOffset(WidgetTester tester, String title) =>
    tester.getTopLeft(_tileOf(title)).dy - tester.getTopLeft(_scrollView).dy;

Future<void> _chooseSort(WidgetTester tester, String label) async {
  await tester.tap(find.byTooltip('Sort'));
  await tester.pumpAndSettle();
  final item = find.widgetWithText(CheckedPopupMenuItem<LibrarySort>, label);
  await tester.ensureVisible(item);
  await tester.pumpAndSettle();
  await tester.tap(item);
  await pumpSome(tester);
}

void main() {
  group('the letter of a title', () {
    test('is the first letter, upper case', () {
      expect(fastScrollLetter('alpha'), 'A');
      expect(fastScrollLetter('émile'), 'É');
      expect(fastScrollLetter('zulu'), 'Z');
    });

    test('is a hash for digits, symbols and an empty title', () {
      expect(fastScrollLetter('24'), '#');
      expect(fastScrollLetter('(500) days'), '#');
      expect(fastScrollLetter(''), '#');
    });
  });

  group('the group of a path', () {
    test('is the root folder and the first letter of the series folder', () {
      expect(fastScrollPathLabel('/tv/Alpha'), 'tv · A');
      expect(fastScrollPathLabel('/tv/Zulu/'), 'tv · Z');
      expect(fastScrollPathLabel('/anime/Naruto'), 'anime · N');
      expect(fastScrollPathLabel('/data/media/tv/Beta'), 'data · B');
    });

    test('reads a Windows path and a trailing separator', () {
      expect(fastScrollPathLabel(r'C:\TV\Alpha'), 'c: · A');
      expect(fastScrollPathLabel('D:\\Anime\\Naruto\\'), 'd: · N');
    });

    test('keeps roots apart, so several roots make several groups', () {
      final labels = {
        for (final path in ['/anime/Bleach', '/tv/Alpha', '/tv/Beta'])
          fastScrollPathLabel(path),
      };

      expect(labels, {'anime · B', 'tv · A', 'tv · B'});
    });

    test('gives a library under two roots a handle', () {
      final paths = [
        for (var i = 0; i < 20; i++) '/anime/Show $i',
        for (var i = 0; i < 20; i++) '/tv/Show $i',
      ];
      final index = FastScrollIndex.build(
        [for (final path in paths) _entry(path)],
        (entry) {
          final label = fastScrollPathLabel(entry.item.title);
          return (shown: label, spoken: label);
        },
      );

      expect([for (final b in index.buckets) b.shown], ['anime · S', 'tv · S']);
      expect(index.isUseful, isTrue);
    });

    test('is a letter for one folder and a hash for none', () {
      expect(fastScrollPathLabel('/tv'), 'T');
      expect(fastScrollPathLabel('/'), '#');
      expect(fastScrollPathLabel(''), '#');
    });
  });

  group('the paths of a library through the labeler', () {
    testWidgets('give a handle and group by root and folder letter', (
      tester,
    ) async {
      final paths = {
        for (var i = 0; i < 20; i++) 'Anime $i': '/anime/Naruto $i',
        for (var i = 0; i < 20; i++) 'Show $i': '/tv/Alpha $i',
      };
      final ordering = ScriptedOrdering(
        facts: {
          'path': {for (final e in paths.entries) e.key: TextFact(e.value)},
        },
      );
      late FastScrollIndex index;
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) {
              final entries = sortEntries([
                for (final title in paths.keys)
                  LibraryEntry(_entry(title).item, ordering: ordering),
              ], const LibrarySort(field: 'path'));
              index = FastScrollIndex.build(
                entries,
                fastScrollLabeler(
                  context,
                  LibrarySortField.path,
                  (_) => const LibraryNames(),
                ),
              );
              return const SizedBox();
            },
          ),
        ),
      );

      expect([for (final b in index.buckets) b.shown], ['anime · N', 'tv · A']);
      expect(index.isUseful, isTrue);
    });

    test('compare the root without regard to case', () {
      expect(
        fastScrollPathLabel('/TV/Alpha'),
        fastScrollPathLabel('/tv/Alpha'),
      );
      expect(fastScrollPathLabel('/tv/~backup'), 'tv · #');
    });
  });

  group('the index of buckets', () {
    final entries = [
      for (final title in [
        '24',
        'Alpha',
        'Atlas',
        'Beta',
        'Bravo',
        'Bridge',
        'Delta',
      ])
        _entry(title),
    ];
    final index = FastScrollIndex.build(entries, _first);

    test('starts a bucket where the label changes, with its first item', () {
      expect([for (final b in index.buckets) b.shown], ['#', 'A', 'B', 'D']);
      expect([for (final b in index.buckets) b.first], [0, 1, 3, 6]);
    });

    test('finds the bucket of an item', () {
      expect(
        [for (var i = 0; i < 7; i++) index.bucketOfItem(i)],
        [0, 1, 1, 2, 2, 2, 3],
      );
    });

    test('spreads the buckets evenly over the track', () {
      expect(index.bucketAtFraction(0), 0);
      expect(index.bucketAtFraction(0.34), 1);
      expect(index.bucketAtFraction(0.67), 2);
      expect(index.bucketAtFraction(1), 3);
      expect(index.bucketAtFraction(5), 3);
      expect(index.bucketAtFraction(-1), 0);
    });

    test('follows a descending order as it comes', () {
      final reversed = FastScrollIndex.build(entries.reversed.toList(), _first);

      expect([for (final b in reversed.buckets) b.shown], ['D', 'B', 'A', '#']);
    });

    test('is useful only for a long list with two buckets or more', () {
      expect(index.isUseful, isFalse);
      final many = [
        for (var i = 0; i < fastScrollMinimumItems; i++)
          _entry('${i < 15 ? 'A' : 'B'}$i'),
      ];
      expect(FastScrollIndex.build(many, _first).isUseful, isTrue);
      expect(
        FastScrollIndex.build(
          many.take(fastScrollMinimumItems - 1).toList(),
          _first,
        ).isUseful,
        isFalse,
      );
      expect(
        FastScrollIndex.build([
          for (var i = 0; i < 60; i++) _entry('A$i'),
        ], _first).isUseful,
        isFalse,
      );
      expect(FastScrollIndex.empty.isUseful, isFalse);
    });
  });

  group('the group named by the sort', () {
    test('is a letter for text, a month for dates, a size for bytes', () {
      expect(
        FastScrollGroup.of(LibrarySortField.title),
        FastScrollGroup.letter,
      );
      expect(
        FastScrollGroup.of(LibrarySortField.network),
        FastScrollGroup.letter,
      );
      expect(FastScrollGroup.of(LibrarySortField.year), FastScrollGroup.year);
      expect(FastScrollGroup.of(LibrarySortField.added), FastScrollGroup.month);
      expect(
        FastScrollGroup.of(LibrarySortField.nextAiring),
        FastScrollGroup.month,
      );
      expect(FastScrollGroup.of(LibrarySortField.size), FastScrollGroup.size);
      expect(
        FastScrollGroup.of(LibrarySortField.seasons),
        FastScrollGroup.group,
      );
    });
  });

  group('the fast scroll of the library', () {
    testWidgets('is hidden for a short library', (tester) async {
      await _openMovies(tester, _movies(perLetter: 1));

      expect(find.byType(LibraryGridTile), findsWidgets);
      expect(_handle, findsNothing);
    });

    testWidgets('is hidden when everything fits on the screen', (tester) async {
      await _openMovies(
        tester,
        _movies(perLetter: 2).take(40).toList(),
        size: const Size(400, 9000),
      );

      expect(_handle, findsNothing);
    });

    testWidgets(
      'shows the letter while dragging and jumps to its first title',
      (tester) async {
        await _openMovies(tester, _movies());
        expect(_handle, findsOneWidget);
        expect(find.text('M'), findsNothing);

        await _dragToBucket(tester, 12, 26);

        expect(find.text('M'), findsOneWidget);
        await _release(tester);
        expect(find.text('M'), findsNothing);
        expect(find.text('Male 00'), findsOneWidget);
        expect(_tileOffset(tester, 'Male 00'), lessThan(8));
        expect(find.text('Lale 19'), findsNothing);
      },
    );

    testWidgets('follows the finger back to the start', (tester) async {
      await _openMovies(tester, _movies());

      await _dragToBucket(tester, 25, 26);
      expect(find.text('Z'), findsOneWidget);
      await _release(tester);
      expect(find.text('Zale 00'), findsOneWidget);

      await _dragToBucket(tester, 0, 26);
      await _release(tester);
      expect(find.text('Aale 00'), findsOneWidget);
    });

    testWidgets('reaches a letter in the list layout too', (tester) async {
      final app = await start(tester);
      await addServer(app, 'Films', FakeLibrary(items: _movies()));
      await app.services.preferences.saveView(
        await app.activeProfile,
        MediaKind.movie,
        const LibraryView(layout: LibraryLayout.list),
      );
      await openLibrary(tester, app);
      await pumpSome(tester);

      await _dragToBucket(tester, 17, 26);
      expect(find.text('R'), findsOneWidget);
      await _release(tester);

      expect(find.byType(LibraryGridTile), findsNothing);
      expect(find.text('Rale 00'), findsOneWidget);
      expect(find.text('Qale 19'), findsNothing);
    });

    testWidgets('a tap on the handle opens the list of letters', (
      tester,
    ) async {
      await _openMovies(tester, _movies());

      await tester.tap(_handle);
      await tester.pumpAndSettle();

      expect(find.text('Jump to letter'), findsOneWidget);
      for (final letter in _letters.split('')) {
        expect(find.widgetWithText(ChoiceChip, letter), findsOneWidget);
      }
      expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'A'))
            .selected,
        isTrue,
      );

      await tester.tap(find.widgetWithText(ChoiceChip, 'Q'));
      await pumpSome(tester);

      expect(find.text('Jump to letter'), findsNothing);
      expect(find.text('Qale 00'), findsOneWidget);
      expect(_tileOffset(tester, 'Qale 00'), lessThan(8));
    });

    testWidgets('a change of sort changes the groups', (tester) async {
      await _openMovies(tester, _movies());
      final semantics = tester.ensureSemantics();
      expect(find.bySemanticsLabel('Jump to letter'), findsOneWidget);

      await _chooseSort(tester, 'Year');

      expect(find.bySemanticsLabel('Jump to letter'), findsNothing);
      expect(find.bySemanticsLabel('Jump to year'), findsOneWidget);
      await tester.tap(_handle);
      await tester.pumpAndSettle();
      expect(find.text('Jump to year'), findsOneWidget);
      expect(find.widgetWithText(ChoiceChip, '1980'), findsOneWidget);
      expect(find.widgetWithText(ChoiceChip, '2019'), findsOneWidget);
      expect(find.widgetWithText(ChoiceChip, 'A'), findsNothing);
      await tester.tap(find.widgetWithText(ChoiceChip, '2000'));
      await pumpSome(tester);

      final top = find.byType(LibraryGridTile).evaluate().first;
      expect(
        tester.getTopLeft(find.byWidget(top.widget)).dy,
        lessThan(tester.getTopLeft(_scrollView).dy + 8),
      );
      semantics.dispose();
    });

    testWidgets('groups a size sort in bands and puts no size last', (
      tester,
    ) async {
      await _openMovies(tester, _movies());
      final semantics = tester.ensureSemantics();

      await _chooseSort(tester, 'Size on disk');
      await tester.tap(_handle);
      await tester.pumpAndSettle();

      expect(find.text('Jump to size'), findsOneWidget);
      expect(find.widgetWithText(ChoiceChip, '1 to 10 GB'), findsOneWidget);
      expect(find.widgetWithText(ChoiceChip, '10 to 50 GB'), findsOneWidget);
      expect(find.widgetWithText(ChoiceChip, '–'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('can be used with the actions of a screen reader', (
      tester,
    ) async {
      await _openMovies(tester, _movies());
      final semantics = tester.ensureSemantics();

      final label = find.bySemanticsLabel('Jump to letter');
      expect(label, findsOneWidget);
      expect(tester.getSemantics(label).value, 'A');
      expect(tester.getSemantics(label).label, 'Jump to letter');

      tester.semantics.increase(find.semantics.byLabel('Jump to letter'));
      await pumpSome(tester);
      expect(tester.getSemantics(label).value, 'B');
      expect(find.text('Bale 00'), findsOneWidget);
      expect(_tileOffset(tester, 'Bale 00'), lessThan(8));

      tester.semantics.increase(find.semantics.byLabel('Jump to letter'));
      await pumpSome(tester);
      tester.semantics.decrease(find.semantics.byLabel('Jump to letter'));
      await pumpSome(tester);
      expect(tester.getSemantics(label).value, 'B');

      tester.semantics.tap(find.semantics.byLabel('Jump to letter'));
      await tester.pumpAndSettle();
      expect(find.text('Jump to letter'), findsNWidgets(1));
      semantics.dispose();
    });

    testWidgets('has a handle of 48 dp on the end side', (tester) async {
      await _openMovies(tester, _movies());

      final box = find.ancestor(
        of: _handle,
        matching: find.byType(GestureDetector),
      );
      expect(tester.getSize(box.first), const Size(48, 48));
      final area = tester.getRect(find.byType(LibraryFastScroll));
      expect(
        tester.getRect(box.first).right,
        area.right - fastScrollMinimumInset,
      );
    });

    testWidgets('stays while selecting and the selection survives a jump', (
      tester,
    ) async {
      await _openMovies(tester, _movies());
      await tester.longPress(find.text('Aale 00'));
      await tester.pumpAndSettle();
      expect(find.text('1 selected'), findsOneWidget);
      expect(_handle, findsOneWidget);

      await _dragToBucket(tester, 12, 26);
      await _release(tester);

      expect(find.text('Male 00'), findsOneWidget);
      expect(find.text('1 selected'), findsOneWidget);
    });

    testWidgets('does not trap the back gesture', (tester) async {
      await _openMovies(tester, _movies());
      await tester.tap(_handle);
      await tester.pumpAndSettle();
      expect(find.text('Jump to letter'), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(find.text('Jump to letter'), findsNothing);
      expect(_handle, findsOneWidget);
    });

    for (final (width, scale) in [
      (narrowWidth, largestTextScale),
      (412.0, 1.0),
    ]) {
      for (final trueBlack in [false, true]) {
        testWidgets('is accessible at $scale x text on $width dp'
            '${trueBlack ? ', in true black' : ''}', (tester) async {
          useTextScale(tester, scale);
          final app = await start(tester, Size(width, 700));
          await addServer(
            app,
            'Films',
            FakeLibrary(items: _movies(perLetter: 4)),
          );
          if (trueBlack) {
            await app.services.preferences.setThemeMode(AppThemeMode.dark);
            await app.services.preferences.setTrueBlack(true);
          }
          final semantics = tester.ensureSemantics();
          await openLibrary(tester, app);
          await pumpSome(tester);
          expect(_handle, findsOneWidget);

          await expectAccessibleThroughout(
            tester,
            bothThemes: !trueBlack,
            pages: 200,
          );

          await _dragToBucket(tester, 5, 26);
          expect(tester.takeException(), isNull);
          await expectAccessible(tester, bothThemes: !trueBlack);
          await _release(tester);

          await tester.tap(_handle);
          await tester.pumpAndSettle();
          await expectAccessibleThroughout(
            tester,
            bothThemes: !trueBlack,
            scrollable: find.descendant(
              of: find.byType(BottomSheet),
              matching: find.byType(Scrollable),
            ),
          );
          semantics.dispose();
          await app.stop(tester);
        });
      }
    }
  });

  group('the fast scroll on its own', () {
    for (final direction in TextDirection.values) {
      testWidgets('sits on the end side in ${direction.name}', (tester) async {
        await tester.pumpWidget(_harness(direction));
        await tester.pumpAndSettle();

        final box = find.ancestor(
          of: _handle,
          matching: find.byType(GestureDetector),
        );
        final area = tester.getRect(find.byType(LibraryFastScroll));
        final handle = tester.getRect(box.first);
        expect(handle.size, const Size(48, 48));
        expect(
          direction == TextDirection.rtl
              ? handle.left == area.left + fastScrollMinimumInset
              : handle.right == area.right - fastScrollMinimumInset,
          isTrue,
        );
      });
    }

    for (final direction in TextDirection.values) {
      testWidgets(
        'keeps clear of the system gesture zone in ${direction.name}',
        (tester) async {
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetDevicePixelRatio);
          tester.view.systemGestureInsets = const FakeViewPadding(
            left: 40,
            right: 40,
          );
          addTearDown(tester.view.resetSystemGestureInsets);
          await tester.pumpWidget(_harness(direction));
          await tester.pumpAndSettle();

          final box = find.ancestor(
            of: _handle,
            matching: find.byType(GestureDetector),
          );
          final area = tester.getRect(find.byType(LibraryFastScroll));
          final handle = tester.getRect(box.first);
          expect(handle.size, const Size(48, 48));
          final gap = direction == TextDirection.rtl
              ? handle.left - area.left
              : area.right - handle.right;
          expect(gap, greaterThanOrEqualTo(40));
        },
      );
    }

    testWidgets('corrects the jump when the target row is not built yet', (
      tester,
    ) async {
      await tester.pumpWidget(_harness(TextDirection.ltr, heights: _uneven));
      await tester.pumpAndSettle();

      final area = tester.getSize(find.byType(LibraryFastScroll)).height;
      final gesture = await tester.startGesture(tester.getCenter(_handle));
      await gesture.moveBy(Offset(0, area));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();

      expect(find.text(_names[60]), findsOneWidget);
      final top = tester.getTopLeft(find.byType(ListView)).dy;
      expect(tester.getTopLeft(find.text(_names[60])).dy - top, lessThan(56));
    });

    testWidgets('schedules nothing more once it is gone mid-jump', (
      tester,
    ) async {
      await tester.pumpWidget(_harness(TextDirection.ltr, heights: _uneven));
      await tester.pumpAndSettle();

      final area = tester.getSize(find.byType(LibraryFastScroll)).height;
      final gesture = await tester.startGesture(tester.getCenter(_handle));
      await gesture.moveBy(Offset(0, area));
      await gesture.up();
      await tester.pumpWidget(const SizedBox());
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testWidgets('puts the bubble on the inside of the handle', (tester) async {
      await tester.pumpWidget(_harness(TextDirection.rtl));
      await tester.pumpAndSettle();
      final gesture = await tester.startGesture(tester.getCenter(_handle));
      await gesture.moveBy(const Offset(0, 100));
      await tester.pump();

      final bubble = tester.getRect(find.text(_names[0].substring(0, 1)).first);
      expect(bubble.left, greaterThan(tester.getRect(_handle).right));
      await gesture.up();
      await tester.pumpAndSettle();
    });
  });

  group('the group of a movie sort', () {
    test('is a month for a release date and a band for a runtime', () {
      for (final field in [
        LibrarySortField.inCinemas,
        LibrarySortField.digitalRelease,
        LibrarySortField.physicalRelease,
      ]) {
        expect(FastScrollGroup.of(field), FastScrollGroup.month);
      }
      expect(
        FastScrollGroup.of(LibrarySortField.runtime),
        FastScrollGroup.group,
      );
      expect(
        FastScrollGroup.of(LibrarySortField.rating),
        FastScrollGroup.group,
      );
      expect(
        FastScrollGroup.of(LibrarySortField.monitoredStatus),
        FastScrollGroup.group,
      );
      expect(FastScrollGroup.of(LibrarySortField.path), FastScrollGroup.letter);
      expect(FastScrollGroup.of(LibrarySortField.tags), FastScrollGroup.letter);
    });

    for (final (field, fact, shown, spoken)
        in <(LibrarySortField, LibraryFact?, String, String)>[
          (
            LibrarySortField.runtime,
            const CountFact(95),
            '90 to 119',
            '90 to 119',
          ),
          (LibrarySortField.runtime, const CountFact(8), '0 to 29', '0 to 29'),
          (
            LibrarySortField.runtime,
            const CountFact(120),
            '120 to 149',
            '120 to 149',
          ),
          (LibrarySortField.runtime, null, '–', 'None'),
          (
            LibrarySortField.inCinemas,
            DateFact(DateTime.utc(2008, 4, 10)),
            'April 2008',
            'April 2008',
          ),
          (
            LibrarySortField.digitalRelease,
            DateFact(DateTime.utc(2010, 9, 10, 12)),
            'September 2010',
            'September 2010',
          ),
          (
            LibrarySortField.physicalRelease,
            DateFact(DateTime.utc(1984, 10, 13, 12)),
            'October 1984',
            'October 1984',
          ),
          (LibrarySortField.physicalRelease, null, '–', 'None'),
          (LibrarySortField.rating, const RatingFact(7.8), '7+', '7 and up'),
          (LibrarySortField.rating, null, '–', 'None'),
          (
            LibrarySortField.qualityProfile,
            const TextFact('HD-1080p'),
            'H',
            'H',
          ),
          (LibrarySortField.qualityProfile, null, '–', 'None'),
          (LibrarySortField.tags, const TextFact('kids, anime'), 'K', 'K'),
          (
            LibrarySortField.path,
            const TextFact('/films/Alpha'),
            'films · A',
            'films · A',
          ),
          (LibrarySortField.path, null, '–', 'None'),
          (
            LibrarySortField.monitoredStatus,
            const MovieStatusFact(
              monitored: true,
              status: MovieStatus.released,
            ),
            'Monitored, Released',
            'Monitored, Released',
          ),
          (
            LibrarySortField.monitoredStatus,
            const MovieStatusFact(
              monitored: false,
              status: MovieStatus.inCinemas,
            ),
            'Not monitored, In cinemas',
            'Not monitored, In cinemas',
          ),
          (
            LibrarySortField.monitoredStatus,
            const MovieStatusFact(monitored: true, status: MovieStatus.unknown),
            'Monitored',
            'Monitored',
          ),
        ]) {
      testWidgets('the bubble for $field with $fact is $shown', (tester) async {
        final ordering = ScriptedOrdering(
          facts: {
            field.name: {'Alpha': ?fact},
          },
          sorts: radarrFields,
        );
        late FastScrollLabel label;
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Builder(
              builder: (context) {
                label = fastScrollLabeler(
                  context,
                  field,
                  (_) => const LibraryNames(),
                )(LibraryEntry(_entry('Alpha').item, ordering: ordering));
                return const SizedBox();
              },
            ),
          ),
        );

        expect((label.shown, label.spoken), (shown, spoken));
      });
    }
  });

  group('the fast scroll of the movies of Radarr', () {
    List<Movie> films() => [
      for (var i = 0; i < 60; i++)
        movie('Movie ${i.toString().padLeft(2, '0')}', id: i + 1),
    ];

    Map<String, LibraryFact> by(LibraryFact Function(int group) make) => {
      for (var i = 0; i < 60; i++)
        if (i ~/ 20 < 2) 'Movie ${i.toString().padLeft(2, '0')}': make(i ~/ 20),
    };

    final cases = <(String, String, Map<String, LibraryFact>, List<String>)>[
      (
        'In cinemas',
        'Jump to month',
        by((g) => DateFact(DateTime.utc(2020 + g, 3 + g * 4, 12))),
        ['March 2020', 'July 2021', '–'],
      ),
      (
        'Digital release',
        'Jump to month',
        by((g) => DateFact(DateTime.utc(2019 + g, 5, 12))),
        ['May 2019', 'May 2020', '–'],
      ),
      (
        'Physical release',
        'Jump to month',
        by((g) => DateFact(DateTime.utc(2000 + g, 11, 12))),
        ['November 2000', 'November 2001', '–'],
      ),
      (
        'Runtime',
        'Jump to group',
        by((g) => CountFact(95 + g * 30)),
        ['90 to 119', '120 to 149', '–'],
      ),
      (
        'Rating',
        'Jump to group',
        by((g) => RatingFact(6.4 + g * 1.5)),
        ['6+', '7+', '–'],
      ),
      (
        'Quality profile',
        'Jump to letter',
        by((g) => TextFact(g == 0 ? 'HD-1080p' : 'Any')),
        ['A', 'H', '–'],
      ),
      (
        'Tags',
        'Jump to letter',
        by((g) => TextFact(g == 0 ? 'kids' : 'classic')),
        ['C', 'K', '–'],
      ),
      (
        'Path',
        'Jump to letter',
        by((g) => TextFact(g == 0 ? '/films/Alpha' : '/kids/Alpha')),
        ['films · A', 'kids · A', '–'],
      ),
      (
        'Monitored status',
        'Jump to group',
        by(
          (g) => MovieStatusFact(
            monitored: g == 0,
            status: g == 0 ? MovieStatus.released : MovieStatus.announced,
          ),
        ),
        ['Monitored, Released', 'Not monitored, Announced'],
      ),
    ];
    for (final (sort, kind, facts, chips) in cases) {
      testWidgets('groups the order by $sort', (tester) async {
        final app = await start(tester);
        await addServer(
          app,
          'Films',
          ScriptedOrdering(
            items: films(),
            sorts: radarrFields,
            facets: const {},
            facts: {
              switch (sort) {
                'In cinemas' => 'inCinemas',
                'Digital release' => 'digitalRelease',
                'Physical release' => 'physicalRelease',
                'Quality profile' => 'qualityProfile',
                'Monitored status' => 'monitoredStatus',
                _ => sort.toLowerCase(),
              }: facts,
            },
          ),
        );
        await openLibrary(tester, app);
        await pumpSome(tester);
        final semantics = tester.ensureSemantics();

        await _chooseSort(tester, sort);

        expect(find.bySemanticsLabel(kind), findsOneWidget);
        await tester.tap(_handle);
        await tester.pumpAndSettle();
        expect(find.text(kind), findsOneWidget);
        for (final chip in chips) {
          expect(find.widgetWithText(ChoiceChip, chip), findsOneWidget);
        }
        semantics.dispose();
        await app.stop(tester);
      });
    }
  });

  group('the fast scroll of the library of series', () {
    testWidgets('jumps in the overview view, where rows differ in height', (
      tester,
    ) async {
      usePhone(tester, const Size(400, 800));
      final app = await TestApp.start(tester, modules: [_showsModule]);
      final library = FakeLibrary(itemKind: MediaKind.series);
      _shows['Shows'] = library;
      final id = await app.add(_showsModule, 'Shows');
      library.items = [
        for (var l = 0; l < _letters.length; l++)
          for (var n = 0; n < 20; n++)
            _series(
              '${_letters[l]}ale ${n.toString().padLeft(2, '0')}',
              id,
              l * 1000 + n + 1,
              longPlot: (l + n) % 3 == 0,
            ),
      ];
      await app.services.preferences.saveView(
        await app.activeProfile,
        MediaKind.series,
        const LibraryView(layout: LibraryLayout.overview),
      );
      await openLibrary(tester, app);
      await pumpSome(tester);

      await _dragToBucket(tester, 12, 26);
      expect(find.text('M'), findsOneWidget);
      await _release(tester);

      final tile = find.text('Male 00');
      expect(tile, findsOneWidget);
      expect(
        tester.getTopLeft(tile).dy - tester.getTopLeft(_scrollView).dy,
        lessThan(60),
      );
      await app.stop(tester);
    });
  });
}

final _shows = <String, FakeLibrary>{};

final _showsModule = FakeModule(
  'shows',
  offers: {CapabilityKind.library},
  itemKind: MediaKind.series,
  category: ModuleCategory.series,
  library: (context) => _shows[context.instance.name]!,
);

Series _series(
  String title,
  String instance,
  int id, {
  bool longPlot = false,
}) => Series(
  ref: ItemRef(instanceId: instance, kind: MediaKind.series, remoteId: id),
  title: title,
  sortTitle: title.toLowerCase(),
  monitored: true,
  state: ItemState.downloaded,
  year: 2019,
  overview: longPlot
      ? 'A long plot that goes on and on about the people of a small '
            'town, their secrets, and the winter that changed all of them.'
      : null,
  seasonCount: 3,
  episodeFileCount: 5,
  episodeCount: 10,
  totalEpisodeCount: 12,
);

final _names = [
  for (var i = 0; i < 120; i++)
    '${i < 60 ? 'Alpha' : 'Beta'} ${i.toString().padLeft(3, '0')}',
];

Widget _harness(TextDirection direction, {double Function(int)? heights}) {
  final controller = ScrollController();
  final index = FastScrollIndex.build([
    for (final name in _names) _entry(name),
  ], _first);
  final list = heights == null
      ? ListView.builder(
          controller: controller,
          itemExtent: 56,
          itemCount: _names.length,
          itemBuilder: (context, i) => ListTile(title: Text(_names[i])),
        )
      : ListView.builder(
          controller: controller,
          itemCount: _names.length,
          itemBuilder: (context, i) => SizedBox(
            height: heights(i),
            child: ListTile(title: Text(_names[i])),
          ),
        );
  return MaterialApp(
    localizationsDelegates: appLocalizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    builder: (context, child) =>
        Directionality(textDirection: direction, child: child!),
    home: Scaffold(
      body: LibraryFastScroll(
        controller: controller,
        index: index,
        group: FastScrollGroup.letter,
        child: list,
      ),
    ),
  );
}

double _uneven(int i) => switch (i) {
  < 30 => 2000,
  < 60 => 56,
  < 90 => 1000,
  _ => 56,
};
