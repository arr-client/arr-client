import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../widgets/app.dart';

Episode _episode({
  SeriesType type = SeriesType.standard,
  int? absolute,
  DateTime? airDay,
}) => Episode(
  ref: const ItemRef(instanceId: 'i', kind: MediaKind.episode, remoteId: 1),
  title: 'T',
  sortTitle: 't',
  monitored: true,
  state: ItemState.missing,
  seasonNumber: 1,
  episodeNumber: 13,
  hasFile: false,
  seriesType: type,
  absoluteEpisodeNumber: absolute,
  airDay: airDay,
);

Future<BuildContext> _context(WidgetTester tester) async {
  late BuildContext context;
  await tester.pumpWidget(
    testApp(
      Builder(
        builder: (value) {
          context = value;
          return const SizedBox();
        },
      ),
    ),
  );
  return context;
}

void main() {
  testWidgets('names an episode by what its series is numbered by', (
    tester,
  ) async {
    final context = await _context(tester);
    String label(Episode episode) =>
        episodeNumbering(context, episode, 'S01E13');

    expect(
      label(_episode(type: SeriesType.anime, absolute: 1)),
      'S01E13 · absolute 1',
    );
    expect(label(_episode(type: SeriesType.anime)), 'S01E13');
    expect(
      label(
        _episode(type: SeriesType.daily, airDay: DateTime.utc(2026, 12, 1)),
      ),
      'Tuesday, December 1, 2026 · S01E13',
    );
    expect(label(_episode(type: SeriesType.daily)), 'S01E13');
    // Only the number of the series' own type counts.
    expect(
      label(_episode(absolute: 1, airDay: DateTime.utc(2026, 12, 1))),
      'S01E13',
    );
    expect(label(_episode(type: SeriesType.unknown, absolute: 1)), 'S01E13');
  });

  testWidgets('writes the numbers of a release, runs as ranges', (
    tester,
  ) async {
    final context = await _context(tester);
    Release release(ReleaseNumbering? numbering) => Release(
      guid: 'g',
      indexerId: 1,
      indexer: 'x',
      title: 't',
      protocol: DownloadProtocol.torrent,
      size: 1,
      ageHours: 1,
      rawJson: const {},
      numbering: numbering,
    );

    expect(releaseNumberingText(context, release(null)), isNull);
    expect(
      releaseNumberingText(
        context,
        release(
          const ReleaseNumbering(
            seasonNumber: 1,
            episodeNumbers: [5],
            absoluteEpisodeNumbers: [105],
          ),
        ),
      ),
      'Numbered season 1, episode 5, absolute 105',
    );
    expect(
      releaseNumberingText(
        context,
        release(const ReleaseNumbering(absoluteEpisodeNumbers: [2])),
      ),
      'Absolute episode 2',
    );
    expect(
      releaseNumberingText(
        context,
        release(const ReleaseNumbering(absoluteEpisodeNumbers: [1, 2, 3])),
      ),
      'Absolute episodes 1-3',
    );
    // Hand-made: a special of season 0 with its episode.
    expect(
      releaseNumberingText(
        context,
        release(
          const ReleaseNumbering(
            seasonNumber: 0,
            episodeNumbers: [3],
            absoluteEpisodeNumbers: [2],
          ),
        ),
      ),
      'Numbered season 0, episode 3, absolute 2',
    );
    expect(
      releaseNumberingText(
        context,
        release(
          const ReleaseNumbering(
            seasonNumber: 1,
            fullSeason: true,
            absoluteEpisodeNumbers: [1, 2],
          ),
        ),
      ),
      'Numbered season 1, full season, absolute 1, 2',
    );
    expect(
      numberRanges([107, 101, 102, 103, 104, 109, 110]),
      '101-104, 107, 109, 110',
    );
  });
}
