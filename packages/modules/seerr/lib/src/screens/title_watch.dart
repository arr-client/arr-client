library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/seerr_localizations.dart';

const _target = 48.0;

const _logoSize = 32.0;

final watchRegionProvider = NotifierProvider.autoDispose
    .family<WatchRegionController, String?, WatchHost>(
      WatchRegionController.new,
    );

abstract interface class WatchHost {
  WatchRegionScope? get watchRegion;

  ArtworkLoader get artwork;
}

class WatchRegionController extends Notifier<String?> {
  WatchRegionController(this.source);

  final WatchHost source;

  var _chosen = false;

  @override
  String? build() {
    unawaited(_load());
    return null;
  }

  Future<void> _load() async {
    final scope = source.watchRegion;
    if (scope == null) return;
    String? saved;
    try {
      saved = await scope.read();
    } on Object {
      return;
    }
    if (ref.mounted && !_chosen && isRegionCode(saved)) state = saved;
  }

  Future<void> choose(String code) {
    _chosen = true;
    state = code;
    return _save(code);
  }

  Future<void> _save(String code) async {
    try {
      await source.watchRegion?.save(code);
    } on Object {
      return;
    }
  }
}

String? deviceRegionOf(BuildContext context) {
  final code = View.of(context).platformDispatcher.locale.countryCode;
  final upper = code?.toUpperCase();
  return isRegionCode(upper) ? upper : null;
}

class WhereToWatch extends ConsumerWidget {
  const WhereToWatch({
    required this.source,
    required this.regions,
    this.readAt,
    super.key,
  });

  final WatchHost source;

  final List<WatchRegion> regions;

  final DateTime? readAt;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (regions.isEmpty) return const SizedBox.shrink();
    final strings = SeerrLocalizations.of(context);
    final theme = Theme.of(context);
    final listed = {for (final region in regions) region.code: region};
    final saved = ref.watch(watchRegionProvider(source));
    final device = deviceRegionOf(context);
    final named = saved ?? device;
    final shown = listed[named];
    Future<void> change() async {
      final picked = await showModalBottomSheet<String>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (context) => _Countries(
          codes: [for (final region in regions) region.code]..sort(),
          current: shown?.code,
        ),
      );
      if (picked != null) {
        await ref.read(watchRegionProvider(source).notifier).choose(picked);
      }
    }

    final changeButton = TextButton.icon(
      style: TextButton.styleFrom(minimumSize: const Size(_target, _target)),
      onPressed: () => unawaited(change()),
      icon: const Icon(Icons.public),
      label: Text(strings.watchChange),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 24),
        Semantics(
          header: true,
          child: Text(strings.watchHeading, style: theme.textTheme.titleMedium),
        ),
        const SizedBox(height: 4),
        Text(strings.watchSource, style: theme.textTheme.bodySmall),
        if (readAt case final stamp?) ReadStamp(readAt: stamp),
        if (shown != null) ...[
          const SizedBox(height: 8),
          Text(strings.watchCountry(shown.code)),
          if (shown.stream.isNotEmpty)
            _Group(
              heading: strings.watchStream,
              providers: shown.stream,
              region: shown,
              source: source,
            ),
          if (shown.buy.isNotEmpty)
            _Group(
              heading: strings.watchBuy,
              providers: shown.buy,
              region: shown,
              source: source,
            ),
        ] else ...[
          const SizedBox(height: 8),
          Text(
            named == null ? strings.watchNoCountry : strings.watchNone(named),
          ),
        ],
        Align(alignment: AlignmentDirectional.centerStart, child: changeButton),
      ],
    );
  }
}

class _Group extends StatelessWidget {
  const _Group({
    required this.heading,
    required this.providers,
    required this.region,
    required this.source,
  });

  final String heading;

  final List<WatchProvider> providers;

  final WatchRegion region;

  final WatchHost source;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(heading, style: Theme.of(context).textTheme.titleSmall),
        ),
        const SizedBox(height: 4),
        Semantics(
          container: true,
          label: heading,
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final provider in providers)
                _Provider(provider: provider, region: region, source: source),
            ],
          ),
        ),
      ],
    ),
  );
}

class _Provider extends StatelessWidget {
  const _Provider({
    required this.provider,
    required this.region,
    required this.source,
  });

  final WatchProvider provider;

  final WatchRegion region;

  final WatchHost source;

  Future<void> _open(BuildContext context, Uri link) async {
    final strings = SeerrLocalizations.of(context);
    final confirmed = await showConfirmDialog(
      context,
      title: strings.watchAskTitle,
      target: strings.watchAskTarget(region.code, link.host),
      consequence: strings.watchAskConsequence,
      confirmLabel: strings.watchAskOpen,
      destructive: false,
    );
    if (!confirmed || !context.mounted) return;
    await openExternalPage(context, link, failedMessage: strings.watchFailed);
  }

  @override
  Widget build(BuildContext context) {
    final strings = SeerrLocalizations.of(context);
    final picture = switch (provider.logo) {
      final logo? => artworkImageOf(context, source.artwork, logo),
      null => null,
    };
    final label = Flexible(child: Text(provider.name));
    final content = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (picture != null) ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: Image(
              image: ResizeImage(
                picture,
                width: (_logoSize * 3).round(),
                policy: ResizeImagePolicy.fit,
              ),
              width: _logoSize,
              height: _logoSize,
              fit: BoxFit.cover,
              excludeFromSemantics: true,
              errorBuilder: (context, error, stackTrace) =>
                  const SizedBox(width: _logoSize, height: _logoSize),
            ),
          ),
          const SizedBox(width: 8),
        ],
        label,
      ],
    );
    final link = region.link;
    if (link == null) {
      return ConstrainedBox(
        constraints: const BoxConstraints(minHeight: _target),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: content,
        ),
      );
    }
    return OutlinedButton(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(_target, _target),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      ),
      onPressed: () => unawaited(_open(context, link)),
      child: Semantics(
        hint: strings.watchProviderOpen(region.code),
        child: content,
      ),
    );
  }
}

class _Countries extends StatelessWidget {
  const _Countries({required this.codes, required this.current});

  final List<String> codes;

  final String? current;

  @override
  Widget build(BuildContext context) {
    final strings = SeerrLocalizations.of(context);
    final theme = Theme.of(context);
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Semantics(
              header: true,
              child: Text(
                strings.watchChooseTitle,
                style: theme.textTheme.titleMedium,
              ),
            ),
          ),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final code in codes)
                  Semantics(
                    button: true,
                    selected: code == current,
                    label: code == current ? strings.watchChosen(code) : code,
                    excludeSemantics: true,
                    child: InkWell(
                      onTap: () => Navigator.of(context).pop(code),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: _target),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          child: Row(
                            children: [
                              Expanded(child: Text(code)),
                              if (code == current) const Icon(Icons.check),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
