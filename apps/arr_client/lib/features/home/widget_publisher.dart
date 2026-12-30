library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/platform/home_widget.dart';
import '../../app/providers.dart';
import '../../src/l10n/generated/app_localizations.dart';
import '../calendar/calendar_tiles.dart';
import 'widget_poster.dart';

class WidgetPublisher extends ConsumerStatefulWidget {
  const WidgetPublisher({
    required this.pick,
    required this.settled,
    required this.artwork,
    required this.child,
    super.key,
  });

  final TonightPick? pick;

  final bool settled;

  final ArtworkLoader? artwork;

  final Widget child;

  @override
  ConsumerState<WidgetPublisher> createState() => _WidgetPublisherState();
}

class _WidgetPublisherState extends ConsumerState<WidgetPublisher> {
  Object? _sent;

  @override
  void initState() {
    super.initState();
    _schedule();
  }

  @override
  void didUpdateWidget(WidgetPublisher oldWidget) {
    super.didUpdateWidget(oldWidget);
    _schedule();
  }

  void _schedule() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted) unawaited(_publish());
  });

  Future<void> _publish() async {
    final services = ref.read(appServicesProvider);
    if (!services.homeWidget.offered) return;
    final pick = widget.pick;
    if (services.lock.enabled) {
      _sent = null;
      await services.homeWidget.clear();
      return;
    }
    if (!widget.settled) return;
    final key = pick == null
        ? 'none'
        : (pick.instanceId, pick.itemRef, pick.title, pick.available);
    if (_sent == key) return;
    final strings = AppLocalizations.of(context);
    final route = pick == null
        ? null
        : widgetRouteOf(itemLocationOf(ref, pick.itemRef, pick.title));
    if (pick == null || route == null) {
      _sent = key;
      await services.homeWidget.clear();
      return;
    }
    _sent = key;
    final poster = await widgetPosterBytes(_posterOf(pick, widget.artwork));
    if (!mounted || services.lock.enabled) {
      _sent = null;
      return;
    }
    await services.homeWidget.show(
      WidgetPick(
        title: pick.title,
        state: pick.available ? strings.tonightReady : strings.tonightNotReady,
        ready: pick.available,
        route: route,
        poster: poster,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

ImageProvider<Object>? _posterOf(TonightPick pick, ArtworkLoader? loader) {
  if (loader == null) return null;
  final image =
      pick.images.where((i) => i.type == MediaImageType.poster).firstOrNull ??
      pick.images.where((i) => i.type == MediaImageType.cover).firstOrNull;
  return image == null ? null : loader.image(image);
}
