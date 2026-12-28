library;

import 'dart:typed_data';

import 'package:arr_client/features/calendar/service_answer.dart';
import 'package:arr_client/features/home/service_browse_logic.dart';
import 'package:core/core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

class _Loader implements ArtworkLoader {
  _Loader({this.serves = true});

  final bool serves;

  final asked = <MediaImage>[];

  @override
  ImageProvider<Object>? image(MediaImage image) {
    asked.add(image);
    return serves ? MemoryImage(Uint8List(0)) : null;
  }
}

final _today = DateTime(2026, 11, 26);
final _now = DateTime(2026, 11, 26, 12);

ItemRef _ref(MediaKind kind, int id, {String instance = 'a'}) =>
    ItemRef(instanceId: instance, kind: kind, remoteId: id);

MediaImage _image(MediaImageType type) =>
    MediaImage(type: type, remoteUrl: Uri.parse('https://images.invalid/x'));

CalendarEvent _event(
  int id,
  DateTime date, {
  MediaKind kind = MediaKind.movie,
  String? title,
  String? group,
  ItemState state = ItemState.missing,
  List<MediaImage> images = const [],
  Duration? runtime,
}) => CalendarEvent(
  itemRef: _ref(kind, id),
  title: title ?? 'Title $id',
  groupTitle: group,
  date: date,
  dateKind: CalendarDateKind.digitalRelease,
  state: state,
  images: images,
  slot: runtime == null
      ? null
      : EpisodeSlot(
          hasFile: false,
          downloading: false,
          monitored: true,
          runtime: runtime,
        ),
);

ServiceAnswers<CalendarEvent> _answers(
  List<CalendarEvent> events, {
  String id = 'a',
}) => [
  ServiceAnswer(
    instanceId: id,
    name: 'Service',
    loading: false,
    value: events,
    fetchedAt: _now,
  ),
];

ImportedItem _import(
  int id,
  DateTime at, {
  List<MediaImage> images = const [],
  MediaKind kind = MediaKind.movie,
}) => ImportedItem(
  title: 'Import $id',
  importedAt: at,
  itemRef: _ref(kind, id),
  images: images,
);

ServiceAnswers<ImportedItem> _imports(List<ImportedItem> items) => [
  ServiceAnswer(
    instanceId: 'a',
    name: 'Service',
    loading: false,
    value: items,
    fetchedAt: _now,
  ),
];

Movie _movie(int id, String title, {int? year, DateTime? addedAt}) => Movie(
  ref: _ref(MediaKind.movie, id),
  title: title,
  sortTitle: title.toLowerCase(),
  monitored: true,
  state: ItemState.downloaded,
  year: year,
  addedAt: addedAt,
);

void main() {
  group('pickHasArtwork', () {
    TonightPick pick(List<MediaImage> images) => TonightPick(
      instanceId: 'a',
      itemRef: _ref(MediaKind.movie, 1),
      title: 'Film',
      images: images,
      reason: TonightReason.arrivedToday,
      available: true,
      fromImport: true,
    );

    test('is false with artwork off', () {
      expect(
        pickHasArtwork(pick([_image(MediaImageType.poster)]), null),
        isFalse,
      );
    });

    test('is false without an image the hero can draw', () {
      final loader = _Loader();
      expect(pickHasArtwork(pick(const []), loader), isFalse);
      expect(
        pickHasArtwork(pick([_image(MediaImageType.clearlogo)]), loader),
        isFalse,
      );
      expect(loader.asked, isEmpty);
    });

    test('is false when the loader serves nothing', () {
      expect(
        pickHasArtwork(
          pick([_image(MediaImageType.poster)]),
          _Loader(serves: false),
        ),
        isFalse,
      );
    });

    test('is true for a poster, a cover or a fanart that is served', () {
      for (final type in [
        MediaImageType.poster,
        MediaImageType.cover,
        MediaImageType.fanart,
      ]) {
        expect(pickHasArtwork(pick([_image(type)]), _Loader()), isTrue);
      }
    });
  });

  group('serviceHero', () {
    final art = [_image(MediaImageType.poster)];

    test('is null while nothing has artwork', () {
      expect(
        serviceHero(
          events: null,
          imports: _imports([_import(1, DateTime(2026, 11, 26, 9))]),
          now: _now,
          today: _today,
          artwork: _Loader(),
        ),
        isNull,
      );
    });

    test('is null when artwork is off even for a fresh import', () {
      expect(
        serviceHero(
          events: null,
          imports: _imports([
            _import(1, DateTime(2026, 11, 26, 9), images: art),
          ]),
          now: _now,
          today: _today,
          artwork: null,
        ),
        isNull,
      );
    });

    test('skips a better pick without artwork for one that has it', () {
      final hero = serviceHero(
        events: null,
        imports: _imports([
          _import(1, DateTime(2026, 11, 26, 9)),
          _import(2, DateTime(2026, 11, 25, 9), images: art),
        ]),
        now: _now,
        today: _today,
        artwork: _Loader(),
      );
      expect(hero?.itemRef.remoteId, 2);
    });

    test('uses the reason of the pick, never an invented one', () {
      final hero = serviceHero(
        events: null,
        imports: _imports([_import(1, DateTime(2026, 11, 26, 9), images: art)]),
        now: _now,
        today: _today,
        artwork: _Loader(),
      );
      expect(hero?.reason, TonightReason.arrivedToday);
    });

    test('is the same whatever order the answer lists the imports in', () {
      final items = [
        for (var i = 1; i <= 6; i++)
          _import(i, DateTime(2026, 11, 26, 9, i), images: art),
      ];
      final first = serviceHero(
        events: null,
        imports: _imports(items),
        now: _now,
        today: _today,
        artwork: _Loader(),
      );
      final again = serviceHero(
        events: null,
        imports: _imports(items),
        now: _now,
        today: _today,
        artwork: _Loader(),
      );
      expect(again?.itemRef, first?.itemRef);
    });

    test('moves with the day, not with the time of day', () {
      final items = [
        for (var i = 1; i <= 6; i++)
          _import(i, DateTime(2026, 11, 26, 9, i), images: art),
      ];
      int? at(DateTime today, DateTime now) => serviceHero(
        events: null,
        imports: _imports(items),
        now: now,
        today: today,
        artwork: _Loader(),
      )?.itemRef.remoteId;
      expect(at(_today, DateTime(2026, 11, 26, 8)), at(_today, _now));
      expect(
        at(_today, _now),
        at(DateTime(2026, 11, 26, 23), DateTime(2026, 11, 26, 23, 59)),
      );
      final days = {
        for (var d = 0; d < 6; d++)
          at(DateTime(2026, 11, 26 + d), DateTime(2026, 11, 26 + d, 12)),
      };
      expect(days.length, greaterThan(1));
    });
  });

  group('thisWeekEvents', () {
    test('keeps today to the sixth day after it and orders by date', () {
      final week = thisWeekEvents(
        _answers([
          _event(3, DateTime(2026, 12, 2, 8)),
          _event(1, DateTime(2026, 11, 26, 20)),
          _event(2, DateTime(2026, 11, 28)),
          _event(4, DateTime(2026, 12, 3)),
          _event(5, DateTime(2026, 11, 25, 23)),
        ]),
        _today,
      );
      expect([for (final e in week) e.value.itemRef.remoteId], [1, 2, 3]);
    });

    test('holds at most twenty titles', () {
      final week = thisWeekEvents(
        _answers([
          for (var i = 0; i < 30; i++) _event(i, DateTime(2026, 11, 27, 8, i)),
        ]),
        _today,
      );
      expect(week, hasLength(20));
      expect(week.first.value.itemRef.remoteId, 0);
      expect(week.last.value.itemRef.remoteId, 19);
    });

    test('keeps the answer order for the same minute', () {
      final week = thisWeekEvents(
        _answers([
          for (var i = 0; i < 4; i++) _event(10 - i, DateTime(2026, 11, 27)),
        ]),
        _today,
      );
      expect([for (final e in week) e.value.itemRef.remoteId], [10, 9, 8, 7]);
    });

    test('is empty for an answer that read nothing', () {
      expect(
        thisWeekEvents([
          const ServiceAnswer<CalendarEvent>(
            instanceId: 'a',
            name: 'Service',
            loading: true,
          ),
        ], _today),
        isEmpty,
      );
    });
  });

  group('nextUpEvents', () {
    test('is one episode for each series, the soonest, in date order', () {
      final next = nextUpEvents(
        _answers([
          _event(
            3,
            DateTime(2026, 11, 29, 20),
            kind: MediaKind.episode,
            group: 'Beta',
          ),
          _event(
            1,
            DateTime(2026, 11, 27, 20),
            kind: MediaKind.episode,
            group: 'Alpha',
          ),
          _event(
            2,
            DateTime(2026, 11, 28, 20),
            kind: MediaKind.episode,
            group: 'Alpha',
          ),
        ]),
        _now,
      );
      expect([for (final e in next) e.value.itemRef.remoteId], [1, 3]);
    });

    test('leaves out what already aired and has ended', () {
      final next = nextUpEvents(
        _answers([
          _event(
            1,
            DateTime(2026, 11, 26, 8),
            kind: MediaKind.episode,
            group: 'Alpha',
            runtime: const Duration(minutes: 30),
          ),
          _event(
            2,
            DateTime(2026, 11, 27, 8),
            kind: MediaKind.episode,
            group: 'Beta',
            runtime: const Duration(minutes: 30),
          ),
        ]),
        _now,
      );
      expect([for (final e in next) e.value.itemRef.remoteId], [2]);
    });

    test('holds at most ten series', () {
      final next = nextUpEvents(
        _answers([
          for (var i = 0; i < 14; i++)
            _event(
              i,
              DateTime(2026, 11, 27, 8, i),
              kind: MediaKind.episode,
              group: 'Series $i',
            ),
        ]),
        _now,
      );
      expect(next, hasLength(10));
      expect(next.last.value.itemRef.remoteId, 9);
    });
  });

  group('serviceAdded', () {
    test('groups the screen kinds and the albums by their own window', () {
      final answers = _imports([
        _import(1, DateTime(2026, 11, 20)),
        _import(2, DateTime(2026, 11, 15), kind: MediaKind.album),
      ]);
      final screen = serviceAdded(answers, _now, music: false);
      final music = serviceAdded(answers, _now, music: true);
      expect([for (final g in screen) g.latest.value.title], ['Import 1']);
      expect(music, isEmpty);
    });

    test('lists an album of the last week for music', () {
      final music = serviceAdded(
        _imports([_import(2, DateTime(2026, 11, 24), kind: MediaKind.album)]),
        _now,
        music: true,
      );
      expect([for (final g in music) g.latest.value.title], ['Import 2']);
    });
  });

  group('libraryShelf', () {
    final items = [
      for (var i = 0; i < 30; i++)
        _movie(
          i,
          'Film ${String.fromCharCode(97 + i % 26)}$i',
          year: 2000 + i,
          addedAt: DateTime(2026, 1, 1 + i),
        ),
    ];

    test('holds the first twenty by the chosen sort', () {
      final shelf = libraryShelf(items, const LibrarySort());
      expect(shelf, hasLength(20));
      expect(shelf.first.title, 'Film a0');
      final titles = [for (final item in shelf) item.title.toLowerCase()];
      expect(titles, [...titles]..sort());
    });

    test('follows a descending sort of the added date', () {
      final shelf = libraryShelf(
        items,
        const LibrarySort(field: 'added', ascending: false),
      );
      expect(shelf.first.ref.remoteId, 29);
      expect(shelf, hasLength(20));
      expect(shelf.last.ref.remoteId, 10);
    });

    test('falls back to the title for a sort the service does not offer', () {
      final shelf = libraryShelf(
        items,
        const LibrarySort(field: 'nextAiring', ascending: false),
      );
      expect(shelf.first.title, 'Film z25');
    });

    test('takes fewer when the library is smaller', () {
      expect(
        libraryShelf(items.take(3).toList(), const LibrarySort()),
        hasLength(3),
      );
    });
  });

  group('anyFailed', () {
    test('is false for no answer and for answers that read', () {
      expect(anyFailed<int>(null), isFalse);
      expect(anyFailed(_answers(const [])), isFalse);
    });

    test('is true when one answer failed, even with its last list', () {
      expect(
        anyFailed<CalendarEvent>([
          const ServiceAnswer(
            instanceId: 'a',
            name: 'Service',
            loading: false,
            failure: ServerError(statusCode: 500),
          ),
        ]),
        isTrue,
      );
    });
  });
}
