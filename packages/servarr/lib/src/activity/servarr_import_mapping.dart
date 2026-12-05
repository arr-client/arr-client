import 'package:core/core.dart';

typedef ServarrMatch = ({
  ItemRef? item,
  List<int> episodeIds,
  List<MediaImage> images,
});

typedef ServarrImportMapping = ({
  ServarrMatch Function(JsonObject record) match,
  JsonObject Function(ManualImportCandidate candidate) ids,
});
