library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import 'search_notifier.dart';

typedef RequestKey = (DiscoveryProvider service, DiscoveryRef title);

final class RequestRead {
  const RequestRead({
    this.title,
    this.reading = false,
    this.failed = false,
    this.sending = false,
  });

  final DiscoveryTitle? title;

  final bool reading;

  final bool failed;

  final bool sending;
}

final searchRequestsProvider =
    NotifierProvider.autoDispose<SearchRequests, Map<RequestKey, RequestRead>>(
      SearchRequests.new,
    );

class SearchRequests extends Notifier<Map<RequestKey, RequestRead>> {
  final _newest = <RequestKey, int>{};
  var _reads = 0;
  final _followed = <DiscoveryProvider, StreamSubscription<RequestSend>>{};

  final _sending = <RequestKey, Set<bool>>{};

  @override
  Map<RequestKey, RequestRead> build() {
    ref.listen(searchProvider.select((search) => search.term), (_, _) {
      _newest.clear();
      state = {
        for (final key in _sending.keys) key: const RequestRead(sending: true),
      };
    });
    ref.onDispose(_unfollow);
    return const {};
  }

  void follow(DiscoveryProvider service, RequestProvider requests) {
    if (!ref.mounted) return;
    _followed[service] ??= requests.sends.listen(
      (send) => _sent(service, send),
    );
  }

  void _sent(DiscoveryProvider service, RequestSend send) {
    if (!ref.mounted) return;
    final key = (service, send.title);
    if (send.sending) {
      (_sending[key] ??= {}).add(send.is4k);
      final before = state[key];
      state = {
        ...state,
        key: RequestRead(
          title: before?.title,
          reading: before?.reading ?? false,
          failed: before?.failed ?? false,
          sending: true,
        ),
      };
    } else {
      final variants = _sending[key]?..remove(send.is4k);
      if (variants != null && variants.isEmpty) _sending.remove(key);
      unawaited(read(key));
    }
  }

  void _unfollow() {
    for (final subscription in _followed.values) {
      unawaited(subscription.cancel());
    }
    _followed.clear();
  }

  void readOnce(RequestKey key) {
    if (ref.mounted && !_newest.containsKey(key)) unawaited(read(key));
  }

  Future<void> read(RequestKey key) async {
    if (!ref.mounted) return;
    final number = _newest[key] = ++_reads;
    final before = state[key]?.title;
    state = {
      ...state,
      key: RequestRead(
        title: before,
        reading: true,
        sending: _sending.containsKey(key),
      ),
    };
    final answer = await _detail(key);
    if (!ref.mounted || _newest[key] != number) return;
    state = {
      ...state,
      key: switch (answer) {
        Ok(:final value) => RequestRead(
          title: value,
          sending: _sending.containsKey(key),
        ),
        Err() => RequestRead(
          title: before,
          failed: true,
          sending: _sending.containsKey(key),
        ),
      },
    };
  }

  Future<Result<DiscoveryTitle, ServiceFailure>> _detail(RequestKey key) async {
    final (service, title) = key;
    try {
      return await service.detail(title);
    } catch (error) {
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
