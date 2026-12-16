import 'package:core/core.dart';

import '../json_reading.dart';
import '../servarr_client.dart';

final class ServarrWanted implements WantedProvider {
  ServarrWanted(this._client, {required this._item, required this._query});

  static const _pageSize = 50;

  final ServarrClient _client;
  final LibraryItem Function(JsonObject record) _item;
  final Map<String, List<String>> _query;

  @override
  ServiceResult<ResultPage<LibraryItem>> missing({
    int page = 1,
    Map<String, List<String>> query = const {},
  }) => _list('wanted/missing', page, query);

  @override
  ServiceResult<ResultPage<LibraryItem>> cutoffUnmet({
    int page = 1,
    Map<String, List<String>> query = const {},
  }) => _list('wanted/cutoff', page, query);

  ServiceResult<ResultPage<LibraryItem>> _list(
    String path,
    int page,
    Map<String, List<String>> extra,
  ) => _client.read(
    path,
    (json) {
      final answer = readPage(json, _item);
      return ResultPage(
        items: answer.records,
        page: page,
        hasMore: page * answer.pageSize < answer.totalRecords,
        total: answer.totalRecords,
      );
    },
    query: {
      ..._query,
      'page': ['$page'],
      'pageSize': ['$_pageSize'],
      'monitored': ['true'],
      ...extra,
    },
  );
}
