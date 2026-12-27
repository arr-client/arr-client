library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/calendar/today.dart';
import '../../features/discover/discover_data.dart';
import '../../features/discover/discover_rails_data.dart';
import '../providers.dart';

const castShown = 12;

typedef CastAndTrailerKey = ({ItemRef item, DiscoveryRef title});

TitleCast? titleCastOf(Object provider) =>
    provider is TitleCast ? provider : null;

final class CastAndTrailer {
  const CastAndTrailer({
    this.discoveryId,
    this.read,
    this.readAt,
    this.reading = false,
    this.failure,
  });

  final String? discoveryId;

  final TitleCastAndTrailer? read;

  final DateTime? readAt;

  final bool reading;

  final ServiceFailure? failure;

  CastAndTrailer loading() => CastAndTrailer(
    discoveryId: discoveryId,
    read: read,
    readAt: readAt,
    reading: true,
  );

  CastAndTrailer failed(ServiceFailure failure) => CastAndTrailer(
    discoveryId: discoveryId,
    read: read,
    readAt: readAt,
    failure: failure,
  );

  DateTime? staleSince(DateTime now) {
    final at = readAt;
    if (read == null || at == null) return null;
    if (failure != null || now.difference(at) > discoverRailStale) return at;
    return null;
  }
}

final castAndTrailerProvider = NotifierProvider.autoDispose
    .family<CastAndTrailerNotifier, CastAndTrailer, CastAndTrailerKey>(
      CastAndTrailerNotifier.new,
    );

class CastAndTrailerNotifier extends Notifier<CastAndTrailer> {
  CastAndTrailerNotifier(this.key);

  final CastAndTrailerKey key;

  var _round = 0;

  @override
  CastAndTrailer build() {
    final link = ref.keepAlive();
    final timer = Timer(ref.read(discoverCacheTtlProvider), link.close);
    ref
      ..onDispose(timer.cancel)
      ..listen(scopeProvider, (_, _) => unawaited(reload()));
    Future.microtask(reload);
    return const CastAndTrailer(reading: true);
  }

  Future<void> reload() async {
    if (!ref.mounted) return;
    final round = ++_round;
    state = state.loading();
    final scope = ref.read(scopeProvider);
    final source = scope?.providers(CapabilityKind.discovery).firstOrNull;
    final cast = source == null ? null : titleCastOf(source.$2);
    if (source == null || cast == null) {
      state = state.failed(const NotFound());
      return;
    }
    Result<TitleCastAndTrailer, ServiceFailure> answer;
    try {
      answer = await cast.castAndTrailer(key.title);
    } on Object {
      answer = const Err(MalformedResponse());
    }
    if (!ref.mounted || round != _round) return;
    state = switch (answer) {
      Err(:final error) => state.failed(error),
      Ok(:final value) => CastAndTrailer(
        discoveryId: source.$1.instance.id,
        read: value,
        readAt: ref.read(clockProvider)(),
      ),
    };
  }
}
