library;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ui/ui.dart';

import '../models/series_file.dart';
import 'sonarr_controllers.dart';
import 'sonarr_sources.dart';

final seriesFilesProvider = FutureProvider.autoDispose
    .family<Result<List<SeriesFile>, ServiceFailure>, ItemKey>(
      (ref, key) => key.$1.files.read(key.$2),
    );

final fileChoicesProvider = FutureProvider.autoDispose
    .family<Result<FileChoices, ServiceFailure>, SonarrSources>(
      (ref, sources) => sources.files.choices(),
    );

ViewState<T> viewOf<T>(AsyncValue<Result<T, ServiceFailure>> read) =>
    switch (read.value) {
      Ok(:final value) => ViewData(value),
      Err(:final error) => ViewError(error),
      null => const ViewLoading(),
    };
