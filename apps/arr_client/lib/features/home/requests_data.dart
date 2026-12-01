/// The requests Home lists, and the titles they are for.
library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/navigation/destinations.dart';
import '../../app/providers.dart';
import '../calendar/service_answer.dart';
import '../calendar/service_read_notifier.dart';

/// Which requests a section of Home lists (contracts/navigation.md).
enum HomeRequests {
  /// Those waiting for approval, from the services where the identity manages
  /// requests.
  pending,

  /// The identity's own, from the other services where it may request.
  own,
}

/// The newest requests of every service that [HomeRequests] applies to, by
/// what its identity may do as of the last probe. One page of each is read,
/// and a service's again once a request sent to it has been answered.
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

/// One title that a section names.
typedef HomeTitleKey = ({
  HomeRequests which,
  String instanceId,
  DiscoveryRef title,
});

/// The title of a request, which names none itself; null where it cannot be
/// read. A title that could not be read is asked for again when the section's
/// requests are.
final homeRequestTitleProvider = FutureProvider.autoDispose
    .family<DiscoveryTitle?, HomeTitleKey>(_readTitle);

Future<DiscoveryTitle?> _readTitle(Ref ref, HomeTitleKey key) async {
  // Read anew after an edit of the instance.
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
    // The type only: the text of an error may quote an address or a secret.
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
