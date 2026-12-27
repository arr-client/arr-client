import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

final _now = DateTime(2026, 11, 26, 12);

ItemRef _ref(int id, {MediaKind kind = MediaKind.episode}) =>
    ItemRef(instanceId: 'a', kind: kind, remoteId: id);

CalendarEvent _event(
  int id,
  DateTime date, {
  ItemState state = ItemState.missing,
  MediaKind kind = MediaKind.episode,
  bool timed = true,
}) => CalendarEvent(
  itemRef: _ref(id, kind: kind),
  title: 'Event $id',
  date: date,
  dateKind: CalendarDateKind.airDate,
  state: state,
  slot: timed
      ? EpisodeSlot(
          hasFile: state == ItemState.downloaded,
          downloading: false,
          monitored: true,
          runtime: const Duration(minutes: 30),
        )
      : null,
);

ImportedItem _import(
  int id,
  DateTime at, {
  MediaKind kind = MediaKind.movie,
  bool linked = true,
}) => ImportedItem(
  title: 'Import $id',
  importedAt: at,
  itemRef: linked ? _ref(id, kind: kind) : null,
);

List<TonightPick> _picks({
  List<CalendarEvent> events = const [],
  List<ImportedItem> imports = const [],
}) => tonightPicks(
  events: [for (final event in events) (instanceId: 'a', event: event)],
  imports: [for (final item in imports) (instanceId: 'a', item: item)],
  now: _now,
);

List<String> _titles(List<TonightPick> picks) => [
  for (final pick in picks) pick.title,
];

void main() {
  test('a downloaded episode of today leads, then arrivals, then airings', () {
    final picks = _picks(
      events: [
        _event(1, DateTime(2026, 11, 26, 21).toUtc()),
        _event(
          2,
          DateTime(2026, 11, 26, 8).toUtc(),
          state: ItemState.downloaded,
        ),
      ],
      imports: [
        _import(3, DateTime(2026, 11, 26, 9)),
        _import(4, DateTime(2026, 11, 20, 9)),
      ],
    );

    expect(_titles(picks), ['Event 2', 'Import 3', 'Event 1', 'Import 4']);
    expect(
      [for (final pick in picks) pick.reason],
      [
        TonightReason.newEpisode,
        TonightReason.arrivedToday,
        TonightReason.airsTonight,
        TonightReason.addedDaysAgo,
      ],
    );
    expect(
      [for (final pick in picks) pick.available],
      [true, true, false, true],
    );
    expect(picks.last.days, 6);
  });

  test('yesterday is yesterday and an old import is left out', () {
    final picks = _picks(
      imports: [
        _import(1, DateTime(2026, 11, 25, 23, 59)),
        _import(2, DateTime(2026, 11, 12, 11)),
        _import(3, DateTime(2026, 11, 11, 23)),
      ],
    );

    expect(_titles(picks), ['Import 1', 'Import 2']);
    expect(picks.first.reason, TonightReason.arrivedYesterday);
    expect(picks.last.days, 14);
  });

  test('an item that is both airing today and imported is listed once', () {
    final picks = _picks(
      events: [
        _event(
          1,
          DateTime(2026, 11, 26, 8).toUtc(),
          state: ItemState.downloaded,
        ),
      ],
      imports: [_import(1, DateTime(2026, 11, 26, 9), kind: MediaKind.episode)],
    );

    expect(picks, hasLength(1));
    expect(picks.single.fromImport, isFalse);
  });

  test('artists, tracks, books, unmonitored and unlinked are never picked', () {
    final picks = _picks(
      events: [
        _event(1, DateTime(2026, 11, 26, 20).toUtc(), kind: MediaKind.artist),
        _event(6, DateTime(2026, 11, 26, 20).toUtc(), kind: MediaKind.book),
        _event(
          2,
          DateTime(2026, 11, 26, 20).toUtc(),
          state: ItemState.unmonitored,
        ),
        _event(3, DateTime(2026, 11, 27, 20).toUtc()),
      ],
      imports: [
        _import(4, DateTime(2026, 11, 26, 9), kind: MediaKind.track),
        _import(7, DateTime(2026, 11, 26, 9), kind: MediaKind.author),
        _import(5, DateTime(2026, 11, 26, 9), linked: false),
      ],
    );

    expect(picks, isEmpty);
    expect(tonightHero(picks, 5), isNull);
  });

  group('albums', () {
    CalendarEvent album(
      int id,
      DateTime date, {
      ItemState state = ItemState.downloaded,
    }) => _event(id, date, kind: MediaKind.album, state: state, timed: false);

    test('an album imported today or yesterday arrived, older ones are added '
        'days ago up to a week', () {
      final picks = _picks(
        imports: [
          _import(1, DateTime(2026, 11, 26, 8), kind: MediaKind.album),
          _import(2, DateTime(2026, 11, 25, 23), kind: MediaKind.album),
          _import(3, DateTime(2026, 11, 19, 12), kind: MediaKind.album),
          _import(4, DateTime(2026, 11, 18, 12), kind: MediaKind.album),
        ],
      );

      expect(
        [for (final pick in picks) pick.reason],
        [
          TonightReason.arrivedToday,
          TonightReason.arrivedYesterday,
          TonightReason.addedDaysAgo,
        ],
      );
      expect(picks.last.days, 7);
      expect(picks.every((pick) => pick.available), isTrue);
    });

    test('a film still counts for 14 days while an album stops at 7', () {
      final picks = _picks(
        imports: [
          _import(1, DateTime(2026, 11, 14, 12)),
          _import(2, DateTime(2026, 11, 14, 12), kind: MediaKind.album),
        ],
      );

      expect(_titles(picks), ['Import 1']);
    });

    test('an album out this week with every track is a pick, with its day '
        'window', () {
      final picks = _picks(
        events: [
          album(1, DateTime(2026, 11, 26)),
          album(2, DateTime(2026, 12, 2)),
          album(3, DateTime(2026, 12, 3)),
          album(4, DateTime(2026, 11, 25)),
        ],
      );

      expect(_titles(picks), ['Event 1', 'Event 2']);
      expect(picks.first.reason, TonightReason.outThisWeek);
      expect(picks.first.available, isTrue);
      expect(picks.first.at, isNull);
    });

    test('an album that is not all on disk is never a pick', () {
      final picks = _picks(
        events: [
          for (final (id, state) in [
            (1, ItemState.missing),
            (2, ItemState.partial),
            (3, ItemState.downloading),
            (4, ItemState.unmonitored),
            (5, ItemState.unreleased),
            (6, ItemState.needsAttention),
          ])
            album(id, DateTime(2026, 11, 27), state: state),
        ],
      );

      expect(picks, isEmpty);
    });

    test('arrivals lead an album out this week and it is listed once', () {
      final picks = _picks(
        events: [
          album(1, DateTime(2026, 11, 28)),
          album(2, DateTime(2026, 11, 26)),
        ],
        imports: [
          _import(2, DateTime(2026, 11, 26, 9), kind: MediaKind.album),
          _import(3, DateTime(2026, 11, 26, 10)),
        ],
      );

      expect(_titles(picks), ['Import 3', 'Import 2', 'Event 1']);
    });

    test('the music filter keeps albums only and is empty when none came', () {
      final picks = _picks(
        events: [album(1, DateTime(2026, 11, 27))],
        imports: [_import(3, DateTime(2026, 11, 26, 10))],
      );

      expect(_titles(tonightFiltered(picks, kind: TonightKind.music)), [
        'Event 1',
      ]);
      expect(_titles(tonightFiltered(picks, kind: TonightKind.movies)), [
        'Import 3',
      ]);
      expect(
        tonightFiltered(
          _picks(imports: [_import(3, DateTime(2026, 11, 26, 10))]),
          kind: TonightKind.music,
        ),
        isEmpty,
      );
    });

    test('an album can be the hero of the day and steps with the seed', () {
      final picks = _picks(
        imports: [
          _import(1, DateTime(2026, 11, 26, 10), kind: MediaKind.album),
          _import(2, DateTime(2026, 11, 26, 9)),
        ],
      );

      expect(tonightHero(picks, 0)!.title, 'Import 1');
      expect(tonightHero(picks, 1)!.title, 'Import 2');
      expect(tonightHero(picks, 2)!.itemRef.kind, MediaKind.album);
    });
  });

  group('books', () {
    CalendarEvent book(
      int id,
      DateTime date, {
      ItemState state = ItemState.downloaded,
    }) => _event(id, date, kind: MediaKind.book, state: state, timed: false);

    test('a book imported today or yesterday arrived and nothing older is '
        'a pick', () {
      final picks = _picks(
        imports: [
          _import(1, DateTime(2026, 11, 26, 8), kind: MediaKind.book),
          _import(2, DateTime(2026, 11, 25, 23), kind: MediaKind.book),
          _import(3, DateTime(2026, 11, 24, 12), kind: MediaKind.book),
        ],
      );

      expect(
        [for (final pick in picks) pick.reason],
        [TonightReason.arrivedToday, TonightReason.arrivedYesterday],
      );
      expect(picks.every((pick) => pick.available), isTrue);
    });

    test('a book out this week and downloaded is a pick, any other state '
        'or day is not', () {
      final picks = _picks(
        events: [
          book(1, DateTime(2026, 11, 26)),
          book(2, DateTime(2026, 12, 2)),
          book(3, DateTime(2026, 12, 3)),
          book(4, DateTime(2026, 11, 25)),
          for (final (id, state) in [
            (5, ItemState.missing),
            (6, ItemState.partial),
            (7, ItemState.downloading),
            (8, ItemState.unmonitored),
            (9, ItemState.unreleased),
          ])
            book(id, DateTime(2026, 11, 27), state: state),
        ],
      );

      expect(_titles(picks), ['Event 1', 'Event 2']);
      expect(picks.first.reason, TonightReason.bookOutThisWeek);
    });

    test('the books filter keeps books only and is empty when none came', () {
      final picks = _picks(
        events: [book(1, DateTime(2026, 11, 27))],
        imports: [
          _import(3, DateTime(2026, 11, 26, 10)),
          _import(4, DateTime(2026, 11, 26, 10), kind: MediaKind.album),
        ],
      );

      expect(_titles(tonightFiltered(picks, kind: TonightKind.books)), [
        'Event 1',
      ]);
      expect(_titles(tonightFiltered(picks, kind: TonightKind.music)), [
        'Import 4',
      ]);
      expect(
        tonightFiltered(
          _picks(imports: [_import(3, DateTime(2026, 11, 26, 10))]),
          kind: TonightKind.books,
        ),
        isEmpty,
      );
    });

    test('authors are never picks', () {
      final picks = _picks(
        events: [_event(1, DateTime(2026, 11, 26), kind: MediaKind.author)],
        imports: [
          _import(2, DateTime(2026, 11, 26, 9), kind: MediaKind.author),
        ],
      );

      expect(picks, isEmpty);
    });
  });

  test('a date-only film of today is a release, not an air time', () {
    final picks = _picks(
      events: [
        _event(1, DateTime(2026, 11, 26), kind: MediaKind.movie, timed: false),
      ],
    );

    expect(picks.single.reason, TonightReason.releasesToday);
    expect(picks.single.at, isNull);
    expect(picks.single.available, isFalse);
  });

  test('the tense follows the air time against now, on both sides', () {
    TonightReason reasonAt(DateTime at) =>
        _picks(events: [_event(1, at.toUtc())]).single.reason;

    expect(reasonAt(DateTime(2026, 11, 26, 8)), TonightReason.airedToday);
    expect(reasonAt(DateTime(2026, 11, 26, 11, 59)), TonightReason.airedToday);
    expect(reasonAt(DateTime(2026, 11, 26, 12)), TonightReason.airedToday);
    expect(reasonAt(DateTime(2026, 11, 26, 12, 1)), TonightReason.airsTonight);
    expect(reasonAt(DateTime(2026, 11, 26, 22)), TonightReason.airsTonight);
  });

  test('a download under way is called that, not an air time', () {
    final picks = _picks(
      events: [
        _event(
          1,
          DateTime(2026, 11, 26, 8).toUtc(),
          state: ItemState.downloading,
        ),
        _event(2, DateTime(2026, 11, 26, 20).toUtc(), state: ItemState.partial),
      ],
    );

    expect(picks.first.reason, TonightReason.stillDownloading);
    expect(picks.last.reason, TonightReason.airsTonight);
    expect(picks.every((pick) => !pick.available), isTrue);
  });

  test('a film dated today has no time to speak of, downloaded or not', () {
    final picks = _picks(
      events: [
        _event(1, DateTime(2026, 11, 26), kind: MediaKind.movie, timed: false),
        _event(
          2,
          DateTime(2026, 11, 26),
          kind: MediaKind.movie,
          timed: false,
          state: ItemState.downloaded,
        ),
      ],
    );

    expect(picks.first.reason, TonightReason.outDownloaded);
    expect(picks.last.reason, TonightReason.releasesToday);
    expect(picks.last.at, isNull);
  });

  test('airings run soonest first, arrivals newest first', () {
    final picks = _picks(
      events: [
        _event(1, DateTime(2026, 11, 26, 22).toUtc()),
        _event(2, DateTime(2026, 11, 26, 19).toUtc()),
      ],
      imports: [
        _import(3, DateTime(2026, 11, 26, 7)),
        _import(4, DateTime(2026, 11, 26, 10)),
      ],
    );

    expect(_titles(picks), ['Import 4', 'Import 3', 'Event 2', 'Event 1']);
  });

  test('the filter keeps kind and what is downloaded', () {
    final picks = _picks(
      events: [
        _event(1, DateTime(2026, 11, 26, 21).toUtc()),
        _event(2, DateTime(2026, 11, 26), kind: MediaKind.movie, timed: false),
      ],
      imports: [_import(3, DateTime(2026, 11, 26, 9))],
    );

    expect(_titles(tonightFiltered(picks, kind: TonightKind.movies)), [
      'Import 3',
      'Event 2',
    ]);
    expect(_titles(tonightFiltered(picks, kind: TonightKind.series)), [
      'Event 1',
    ]);
    expect(_titles(tonightFiltered(picks, availableOnly: true)), ['Import 3']);
    expect(
      tonightFiltered(picks, kind: TonightKind.series, availableOnly: true),
      isEmpty,
    );
  });

  test('the hero is stable for a seed and rotates within the best tier', () {
    final picks = _picks(
      imports: [
        _import(1, DateTime(2026, 11, 26, 10)),
        _import(2, DateTime(2026, 11, 26, 9)),
        _import(3, DateTime(2026, 11, 20, 9)),
      ],
    );

    expect(tonightHero(picks, 0)!.title, 'Import 1');
    expect(tonightHero(picks, 1)!.title, 'Import 2');
    expect(tonightHero(picks, 2)!.title, 'Import 1');
    expect(tonightHero(picks, 1)!.title, tonightHero(picks, 1)!.title);
  });

  test('the hero never falls to an older reason for the sake of variety', () {
    final picks = _picks(
      imports: [
        _import(1, DateTime(2026, 11, 26, 9)),
        _import(2, DateTime(2026, 11, 25, 22)),
      ],
    );

    for (var seed = 0; seed < 4; seed++) {
      expect(tonightHero(picks, seed)!.title, 'Import 1');
    }
  });

  test('the seed changes with the local day and not within it', () {
    expect(tonightSeed(DateTime(2026, 11, 26, 0, 1)), tonightSeed(_now));
    expect(
      tonightSeed(DateTime(2026, 11, 27)),
      tonightSeed(DateTime(2026, 11, 26)) + 1,
    );
  });

  group('episodes of one series', () {
    ImportedItem episode(
      int id,
      DateTime at, {
      int series = 7,
      MediaKind parentKind = MediaKind.series,
      bool withParent = true,
    }) => ImportedItem(
      title: 'Show $series - E$id',
      groupTitle: 'Show $series',
      importedAt: at,
      itemRef: _ref(id),
      parentRef: withParent ? _ref(series, kind: parentKind) : null,
    );

    test('are one pick of the series, titled by the series', () {
      final picks = _picks(
        imports: [
          for (var i = 1; i <= 5; i++) episode(i, DateTime(2026, 11, 26, i)),
        ],
      );

      expect(picks, hasLength(1));
      expect(picks.single.itemRef, _ref(7, kind: MediaKind.series));
      expect(picks.single.title, 'Show 7');
      expect(picks.single.at, DateTime(2026, 11, 26, 5));
    });

    test('keep two series as two picks, the newest first', () {
      final picks = _picks(
        imports: [
          episode(1, DateTime(2026, 11, 26, 3), series: 7),
          episode(2, DateTime(2026, 11, 26, 9), series: 8),
          episode(3, DateTime(2026, 11, 26, 5), series: 7),
        ],
      );

      expect(_titles(picks), ['Show 8', 'Show 7']);
    });

    test('stay single picks when the series is unknown', () {
      final picks = _picks(
        imports: [
          episode(1, DateTime(2026, 11, 26, 3), withParent: false),
          episode(2, DateTime(2026, 11, 26, 4), withParent: false),
          episode(3, DateTime(2026, 11, 26, 5), parentKind: MediaKind.artist),
        ],
      );

      expect(picks, hasLength(3));
      expect(picks.map((pick) => pick.itemRef.kind), [
        MediaKind.episode,
        MediaKind.episode,
        MediaKind.episode,
      ]);
    });

    test('are the only imports gathered under a series', () {
      ImportedItem film(int id) => ImportedItem(
        title: 'Film $id',
        importedAt: DateTime(2026, 11, 26, id),
        itemRef: _ref(id, kind: MediaKind.movie),
        parentRef: _ref(7, kind: MediaKind.series),
      );

      expect(_titles(_picks(imports: [film(1), film(2)])), [
        'Film 2',
        'Film 1',
      ]);
    });

    test('leave a film beside the series', () {
      final picks = _picks(
        imports: [
          episode(1, DateTime(2026, 11, 26, 3)),
          episode(2, DateTime(2026, 11, 26, 4)),
          _import(9, DateTime(2026, 11, 26, 5)),
        ],
      );

      expect(_titles(picks), ['Import 9', 'Show 7']);
    });
  });

  test('something else steps on and wraps, capped at six', () {
    final picks = _picks(
      imports: [
        for (var i = 1; i <= 8; i++) _import(i, DateTime(2026, 11, 26, i)),
      ],
    );
    final all = tonightFiltered(picks);

    expect(tonightSuggestions(all, step: 0), hasLength(6));
    expect(tonightSuggestions(all, step: 1).first.title, all[1].title);
    expect(tonightSuggestions(all, step: 8).first.title, all[0].title);
    expect(tonightSuggestions(const [], step: 3), isEmpty);
    expect(
      tonightSuggestions(all.take(2).toList(), step: 1).map((p) => p.title),
      [all[1].title, all[0].title],
    );
  });
}
