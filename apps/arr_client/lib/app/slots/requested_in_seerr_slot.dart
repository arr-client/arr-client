library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import '../providers.dart';
import 'detail_refresh.dart';

sealed class _Read {
  const _Read();
}

final class _Nothing extends _Read {
  const _Nothing();
}

final class _Found extends _Read {
  const _Found(this.found, this.lookup, this.service);

  final TitleRequests found;

  final RequestLookup lookup;

  final String? service;
}

final class _Unread extends _Read {
  const _Unread();
}

class RequestedInSeerrSlot extends ConsumerStatefulWidget {
  const RequestedInSeerrSlot({
    required this.item,
    required this.tmdbId,
    super.key,
  });

  final ItemRef item;

  final int? tmdbId;

  @override
  ConsumerState<RequestedInSeerrSlot> createState() => _SlotState();
}

class _SlotState extends ConsumerState<RequestedInSeerrSlot> {
  _Read _read = const _Nothing();
  var _reads = 0;

  DiscoveryRef? get _ref {
    final id = widget.tmdbId;
    if (id == null || id <= 0) return null;
    return switch (widget.item.kind) {
      MediaKind.movie => DiscoveryRef(
        mediaType: DiscoveryMediaType.movie,
        tmdbId: id,
      ),
      MediaKind.series => DiscoveryRef(
        mediaType: DiscoveryMediaType.series,
        tmdbId: id,
      ),
      _ => null,
    };
  }

  @override
  void initState() {
    super.initState();
    unawaited(_ask());
  }

  Future<void> _ask() async {
    final number = ++_reads;
    final answer = await _find();
    if (!mounted || number != _reads) return;
    setState(() => _read = answer);
  }

  Future<_Read> _find() async {
    final title = _ref;
    final scope = ref.read(scopeProvider);
    if (title == null || scope == null) return const _Nothing();
    final services = [
      for (final (active, provider) in scope.providers(CapabilityKind.request))
        if (provider is RequestLookup) (active, provider),
    ];
    var unread = false;
    for (final (active, lookup) in services) {
      try {
        switch (await lookup.requestsOf(title)) {
          case Ok(:final value) when !value.isEmpty:
            return _Found(
              value,
              lookup,
              services.length > 1 ? active.instance.name : null,
            );
          case Ok() || Err(error: NotFound()):
            break;
          case Err():
            unread = true;
        }
      } on Object {
        unread = true;
      }
    }
    return unread ? const _Unread() : const _Nothing();
  }

  @override
  Widget build(BuildContext context) {
    ref
      ..listen(detailRefreshProvider(widget.item), (_, _) => unawaited(_ask()))
      ..listen(scopeProvider, (_, _) => unawaited(_ask()));
    final strings = AppLocalizations.of(context);
    return switch (_read) {
      _Nothing() => const SizedBox.shrink(),
      _Found(:final found, :final lookup, :final service) =>
        lookup.requestLines(found, service: service),
      _Unread() => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          children: [
            Semantics(
              liveRegion: true,
              child: StateChip(
                tone: ItemState.needsAttention.tone(context),
                icon: Icons.cloud_off,
                text: strings.requestedInSeerrUnread,
              ),
            ),
            TextButton(
              onPressed: () => unawaited(_ask()),
              child: Text(UiLocalizations.of(context).retry),
            ),
          ],
        ),
      ),
    };
  }
}
