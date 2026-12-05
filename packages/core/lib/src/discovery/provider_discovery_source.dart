import '../models/availability.dart';
import '../models/discovery_category.dart';
import '../models/discovery_media_type.dart';
import '../models/discovery_ref.dart';
import '../models/discovery_title.dart';
import '../models/result_page.dart';
import '../module/capabilities/discovery_provider.dart';
import '../module/module_route.dart';
import '../module/result.dart';
import '../module/service_failure.dart';
import '../module/service_result.dart';
import 'discovery_logic.dart';
import 'discovery_shelf.dart';
import 'discovery_source.dart';

final class ProviderDiscoverySource implements DiscoverySource {
  ProviderDiscoverySource(this._provider);

  final DiscoveryProvider _provider;

  @override
  String get id => 'provider:$instanceId';

  @override
  String get instanceId => _provider.entryRoute().instanceId;

  @override
  List<DiscoveryShelfSpec> shelves(List<DiscoverySeed> library) {
    final seeds = pickSeeds(library);
    return [
      const DiscoveryShelfSpec(id: 'missed', kind: DiscoveryShelfKind.missedIt),
      const DiscoveryShelfSpec(
        id: 'upcoming',
        kind: DiscoveryShelfKind.upcoming,
      ),
      if (seeds.isNotEmpty)
        DiscoveryShelfSpec(
          id: 'because-you-have',
          kind: DiscoveryShelfKind.becauseYouHave,
          seeds: seeds,
        ),
    ];
  }

  @override
  ServiceResult<List<DiscoveryEntry>> load(DiscoveryShelfSpec spec) =>
      switch (spec.kind) {
        DiscoveryShelfKind.missedIt => _missed(),
        DiscoveryShelfKind.upcoming => _upcoming(),
        DiscoveryShelfKind.becauseYouHave => _because(spec.seeds),
        DiscoveryShelfKind.becauseYouWatched => Future.value(const Ok([])),
      };

  ServiceResult<List<DiscoveryEntry>> _missed() async {
    final answers = await Future.wait([
      _provider.discover(DiscoveryCategory.trending),
      _provider.discover(DiscoveryCategory.popularSeries),
    ]);
    return _combined(answers, mergeShelves);
  }

  ServiceResult<List<DiscoveryEntry>> _upcoming() async {
    final answer = await _provider.discover(DiscoveryCategory.upcomingSeries);
    return switch (answer) {
      Ok(:final value) => Ok(_series(value)),
      Err(:final error) => Err(error),
    };
  }

  ServiceResult<List<DiscoveryEntry>> _because(
    List<DiscoverySeed> seeds,
  ) async {
    final asked = [
      for (final seed in seeds)
        if (seed.tmdbId case final tmdbId?) (seed, tmdbId),
    ];
    final answers = await Future.wait([
      for (final (_, tmdbId) in asked)
        _provider.related(
          DiscoveryRef(mediaType: DiscoveryMediaType.series, tmdbId: tmdbId),
        ),
    ]);
    final read = <(DiscoverySeed, List<DiscoveryEntry>)>[];
    ServiceFailure? failure;
    for (final (at, answer) in answers.indexed) {
      switch (answer) {
        case Ok(:final value):
          read.add((asked[at].$1, _series(value)));
        case Err(:final error):
          failure ??= error;
      }
    }
    if (read.isEmpty && failure != null) return Err(failure);
    return Ok(rankByRecommenders(read));
  }

  Result<List<DiscoveryEntry>, ServiceFailure> _combined(
    List<Result<ResultPage<DiscoveryTitle>, ServiceFailure>> answers,
    List<DiscoveryEntry> Function(List<List<DiscoveryEntry>>) merge,
  ) {
    final lists = <List<DiscoveryEntry>>[];
    ServiceFailure? failure;
    for (final answer in answers) {
      switch (answer) {
        case Ok(:final value):
          lists.add(_series(value));
        case Err(:final error):
          failure ??= error;
      }
    }
    if (lists.isEmpty && failure != null) return Err(failure);
    return Ok(merge(lists));
  }

  List<DiscoveryEntry> _series(ResultPage<DiscoveryTitle> page) => [
    for (final title in page.items)
      if (title.mediaType == DiscoveryMediaType.series)
        DiscoveryEntry(
          tmdbId: title.tmdbId,
          mediaType: title.mediaType,
          title: title.title,
          tvdbId: title.tvdbId,
          year: title.year,
          poster: title.poster,
        ),
  ];

  @override
  ModuleRoute? detailRoute(DiscoveryEntry entry) => _provider.detailRoute(
    DiscoveryTitle(
      tmdbId: entry.tmdbId,
      mediaType: entry.mediaType,
      title: entry.title,
      availability: Availability.unknown,
      availability4k: Availability.unknown,
    ),
  );
}
