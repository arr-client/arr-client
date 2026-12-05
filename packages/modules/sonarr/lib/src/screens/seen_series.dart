library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'sonarr_controllers.dart';
import 'sonarr_sources.dart';

const seenAfter = Duration(seconds: 2);

final class OpenedSeen {
  const OpenedSeen(this.mark);

  final SeenMark? mark;
}

final seenOnOpenProvider = FutureProvider.autoDispose
    .family<OpenedSeen?, ItemKey>((ref, key) async {
      final seen = key.$1.seen;
      if (seen == null) return null;
      return OpenedSeen(await seen.read(key.$2.remoteId));
    });

SeriesNews? seriesNewsOf(Series? series, AsyncValue<OpenedSeen?> opened) {
  final read = opened.value;
  if (series == null || read == null) return null;
  return SeriesNews.of(series, read.mark, now: DateTime.now().toUtc());
}

class SeenAfterOpen extends StatefulWidget {
  const SeenAfterOpen({
    required this.sources,
    required this.series,
    required this.isStale,
    required this.child,
    this.delay = seenAfter,
    super.key,
  });

  final SonarrSources sources;

  final Series series;

  final bool isStale;

  final Duration delay;

  final Widget child;

  @override
  State<SeenAfterOpen> createState() => _SeenAfterOpenState();
}

class _SeenAfterOpenState extends State<SeenAfterOpen>
    with WidgetsBindingObserver {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _start();
  }

  @override
  void didUpdateWidget(SeenAfterOpen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isStale && !widget.isStale) _start();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _start();
    } else {
      _timer?.cancel();
    }
  }

  void _start() {
    _timer?.cancel();
    if (widget.isStale) return;
    _timer = Timer(widget.delay, _mark);
  }

  void _mark() {
    final seen = widget.sources.seen;
    if (seen == null || widget.isStale) return;
    unawaited(
      seen.mark(
        widget.series.ref.remoteId,
        SeenMark(
          seenAt: DateTime.now().toUtc(),
          fileCount: widget.series.episodeFileCount,
        ),
      ),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
