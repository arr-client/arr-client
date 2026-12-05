import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sonarr/src/screens/season_progress.dart';

void main() {
  const missing = Season(
    number: 1,
    monitored: true,
    episodeCount: 10,
    episodeFileCount: 3,
    totalEpisodeCount: 10,
  );

  test('a season is read from its episode counts', () {
    expect(seasonState(missing), ItemState.partial);
    expect(
      seasonState(
        const Season(
          number: 1,
          monitored: true,
          episodeCount: 10,
          totalEpisodeCount: 10,
        ),
      ),
      ItemState.missing,
    );
    expect(
      seasonState(
        const Season(
          number: 1,
          monitored: true,
          episodeCount: 10,
          episodeFileCount: 10,
          totalEpisodeCount: 10,
        ),
      ),
      ItemState.downloaded,
    );
  });

  test('a season with an episode downloading is downloading', () {
    expect(seasonState(missing, downloading: true), ItemState.downloading);
  });
}
