library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/navigation/destinations.dart';
import '../../app/providers.dart';
import '../calendar/service_answer.dart';
import '../calendar/service_read_notifier.dart';

enum HomeRequests { pending, own }

final homeRequestsProvider = NotifierProvider.autoDispose
    .family<
      ServiceReadNotifier<RequestProvider, MediaRequest>,
      ServiceAnswers<MediaRequest>?,
      HomeRequests
    >(_Requests.new);

class _Requests extends ServiceReadNotifier<RequestProvider, MediaRequest> {
  _Requests(this.which);

  final HomeRequests which;

  @override
  CapabilityKind<RequestProvider> get kind => CapabilityKind.request;

  @override
  bool asks(ActiveInstance active) =>
      offersTab(DiscoverTab.requests, active.permissions) &&
      active.permissions.contains(ServicePermission.manageRequests) ==
          (which == HomeRequests.pending);

  @override
  ServiceAnswers<MediaRequest>? build() {
    final answers = super.build();
    for (final (active, requests)
        in ref.read(scopeProvider)?.providers(kind) ??
            const <(ActiveInstance, RequestProvider)>[]) {
      if (asks(active)) _follow(active.instance.id, requests);
    }
    return answers;
  }

  void _follow(String instanceId, RequestProvider requests) {
    final subscription = requests.sends.listen((send) {
      if (!send.sending) unawaited(reload(instanceId: instanceId));
    });
    ref.onDispose(() => unawaited(subscription.cancel()));
  }

  @override
  ServiceResult<List<MediaRequest>> read(RequestProvider provider) async {
    final answer = await provider.list(
      pendingOnly: which == HomeRequests.pending,
      ownOnly: which == HomeRequests.own,
    );
    return switch (answer) {
      Ok(:final value) => Ok(value.items),
      Err(:final error) => Err(error),
    };
  }
}

typedef HomeTitleKey = ({
  HomeRequests which,
  String instanceId,
  DiscoveryRef title,
});

final homeRequestTitleProvider = FutureProvider.autoDispose
    .family<DiscoveryTitle?, HomeTitleKey>(_readTitle);

Future<DiscoveryTitle?> _readTitle(Ref ref, HomeTitleKey key) async {
  ref.watch(
    scopeProvider.select(
      (scope) =>
          identityHashCode(scope?.instance(key.instanceId)?.context.http),
    ),
  );
  var failed = false;
  ref.listen(
    homeRequestsProvider(key.which)
        .select((answers) => answers?.any((answer) => answer.loading) ?? false),
    (_, reading) {
      if (reading && failed) ref.invalidateSelf();
    },
  );
  final discovery = ref
      .read(scopeProvider)
      ?.instance(key.instanceId)
      ?.capability(CapabilityKind.discovery);
  if (discovery == null) return null;
  try {
    if (await discovery.detail(key.title) case Ok(:final value)) return value;
  } catch (error) {
    if (ref.mounted) {
      ref
          .read(appServicesProvider)
          .log
          .log(LogLevel.error, 'A title failed to read (${error.runtimeType})');
    }
  }
  failed = true;
  return null;
}
