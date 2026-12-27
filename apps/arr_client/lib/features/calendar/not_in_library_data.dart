library;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'calendar_options_data.dart';
import 'service_answer.dart';
import 'service_read_notifier.dart';

const notInLibraryPages = 3;

final notInLibraryProvider =
    NotifierProvider<NotInLibraryNotifier, ServiceAnswers<DiscoveryTitle>?>(
      NotInLibraryNotifier.new,
    );

class NotInLibraryNotifier
    extends ServiceReadNotifier<DiscoveryProvider, DiscoveryTitle> {
  var _on = false;

  @override
  CapabilityKind<DiscoveryProvider> get kind => CapabilityKind.discovery;

  @override
  bool asks(ActiveInstance active) => _on;

  @override
  ServiceAnswers<DiscoveryTitle>? build() {
    _on = ref.watch(
      calendarOptionsProvider.select((options) => options.showNotInLibrary),
    );
    return super.build();
  }

  @override
  ServiceResult<List<DiscoveryTitle>> read(DiscoveryProvider provider) async {
    final answers = await Future.wait([
      _category(provider, DiscoveryCategory.upcomingMovies),
      _category(provider, DiscoveryCategory.upcomingSeries),
    ]);
    final titles = <DiscoveryTitle>[];
    for (final answer in answers) {
      switch (answer) {
        case Err(:final error):
          return Err(error);
        case Ok(:final value):
          titles.addAll(value);
      }
    }
    return Ok(titles);
  }

  ServiceResult<List<DiscoveryTitle>> _category(
    DiscoveryProvider provider,
    DiscoveryCategory category,
  ) async {
    final titles = <DiscoveryTitle>[];
    for (var page = 1; page <= notInLibraryPages; page++) {
      switch (await provider.discover(category, page: page)) {
        case Err(:final error):
          return Err(error);
        case Ok(:final value):
          titles.addAll(value.items);
          if (!value.hasMore) return Ok(titles);
      }
    }
    return Ok(titles);
  }
}
