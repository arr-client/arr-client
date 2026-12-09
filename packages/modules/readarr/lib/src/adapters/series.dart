library;

import 'package:core/core.dart';

import '../api/readarr_api.dart';
import '../models/series_record.dart';

final class ReadarrSeries {
  ReadarrSeries(this._api);

  final ReadarrApi _api;

  ServiceResult<List<AuthorSeries>> ofAuthor(ItemRef author) async {
    switch (await _api.series(author.remoteId)) {
      case Ok(:final value):
        try {
          return Ok(readSeries(value));
        } on FormatException {
          return const Err(MalformedResponse());
        }
      case Err(:final error):
        return Err(error);
    }
  }
}
