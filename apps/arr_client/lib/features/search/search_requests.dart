/// How the requests for the titles found stand. A search says only whether a
/// title is there; its requests are read from the title's own record.
library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import 'search_notifier.dart';

/// One title of one request service. The service is the provider itself, which
/// an edited instance has another of, so that nothing read before the edit is
/// shown after it.
typedef RequestKey = (DiscoveryProvider service, DiscoveryRef title);

/// What has been read of a title.
final class RequestRead {
  const RequestRead({this.title, this.reading = false, this.failed = false});

  /// As last read; null before a read has succeeded.
  final DiscoveryTitle? title;

  /// Whether a read is under way.
  final bool reading;

  /// Whether the newest read failed.
  final bool failed;
}

/// The titles read for the search on screen.
final searchRequestsProvider =
    NotifierProvider.autoDispose<SearchRequests, Map<RequestKey, RequestRead>>(
      SearchRequests.new,
    );

/// Reads titles one by one, as they are shown. Only the newest read of a title
/// is believed.
class SearchRequests extends Notifier<Map<RequestKey, RequestRead>> {
  final _newest = <RequestKey, int>{};
  var _reads = 0;

  @override
  Map<RequestKey, RequestRead> build() {
    // Another search reads anew.
    ref.watch(searchProvider.select((search) => search.term));
    _newest.clear();
    return const {};
  }

  /// Reads [key] unless that has been done or is under way.
  void readOnce(RequestKey key) {
    if (ref.mounted && !state.containsKey(key)) unawaited(read(key));
  }

  /// Reads [key] again; what was read before stays meanwhile.
  Future<void> read(RequestKey key) async {
    if (!ref.mounted) return;
    final number = _newest[key] = ++_reads;
    final before = state[key]?.title;
    state = {...state, key: RequestRead(title: before, reading: true)};
    final answer = await _detail(key);
    if (!ref.mounted || _newest[key] != number) return;
    state = {
      ...state,
      key: switch (answer) {
        Ok(:final value) => RequestRead(title: value),
        Err() => RequestRead(title: before, failed: true),
      },
    };
  }

  Future<Result<DiscoveryTitle, ServiceFailure>> _detail(RequestKey key) async {
    final (service, title) = key;
    try {
      return await service.detail(title);
    } catch (error) {
      // The type only: the text of an error may quote an address or a secret.
      if (ref.mounted) {
        ref
            .read(appServicesProvider)
            .log
            .log(
              LogLevel.error,
              'A request status failed (${error.runtimeType})',
            );
      }
      return const Err(MalformedResponse());
    }
  }
}

/// Opens [location], a screen of the request service of [key], and reads the
/// title again on the way back: it may have been requested there.
Future<void> openRequestScreen(
  BuildContext context,
  SearchRequests requests,
  String location,
  RequestKey key,
) async {
  FocusManager.instance.primaryFocus?.unfocus();
  await context.push<void>(location);
  await requests.read(key);
}
