library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import 'library_fast_scroll_index.dart';
import 'library_fast_scroll_labels.dart';

const fastScrollHandleSize = 48.0;

const fastScrollMinimumInset = 16.0;

const _settleAttempts = 8;

class LibraryFastScroll extends StatefulWidget {
  const LibraryFastScroll({
    required this.controller,
    required this.index,
    required this.group,
    required this.child,
    super.key,
  });

  final ScrollController controller;

  final FastScrollIndex index;

  final FastScrollGroup group;

  final Widget child;

  @override
  State<LibraryFastScroll> createState() => _LibraryFastScrollState();
}

class _LibraryFastScrollState extends State<LibraryFastScroll> {
  ScrollMetrics? _metrics;
  double? _dragTop;
  int? _dragBucket;
  var _jump = 0;
  int? _landedBucket;
  var _landedPixels = 0.0;

  @override
  void didUpdateWidget(LibraryFastScroll oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.index, widget.index)) {
      _landedBucket = null;
      _dragBucket = null;
      _dragTop = null;
      _jump++;
    }
  }

  @override
  void dispose() {
    _jump++;
    super.dispose();
  }

  bool _scrolled(ScrollNotification notification) {
    if (notification.depth == 0) _measure(notification.metrics);
    return false;
  }

  bool _resized(ScrollMetricsNotification notification) {
    if (notification.depth == 0) _measure(notification.metrics);
    return false;
  }

  void _measure(ScrollMetrics metrics) {
    final before = _metrics;
    _metrics = metrics;
    if (_dragTop != null) return;
    if (before != null &&
        before.pixels == metrics.pixels &&
        before.maxScrollExtent == metrics.maxScrollExtent) {
      return;
    }
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() {});
      });
    } else if (mounted) {
      setState(() {});
    }
  }

  double _fraction(ScrollMetrics metrics) => metrics.maxScrollExtent <= 0
      ? 0
      : (metrics.pixels / metrics.maxScrollExtent).clamp(0.0, 1.0);

  int _currentBucket(ScrollMetrics metrics) {
    final landed = _landedBucket;
    if (landed != null && (metrics.pixels - _landedPixels).abs() < 2) {
      return landed;
    }
    return widget.index.bucketAtScroll(_fraction(metrics));
  }

  void _start(double top) => setState(() => _dragTop = top);

  void _drag(DragUpdateDetails details, double travel) {
    final top = ((_dragTop ?? 0) + details.delta.dy).clamp(0.0, travel);
    final bucket = widget.index.bucketAtFraction(
      travel <= 0 ? 0 : top / travel,
    );
    final changed = bucket != _dragBucket;
    setState(() {
      _dragTop = top;
      _dragBucket = bucket;
    });
    if (changed) {
      unawaited(HapticFeedback.selectionClick());
      _go(bucket);
    }
  }

  void _end() => setState(() {
    _dragTop = null;
    _dragBucket = null;
  });

  void _go(int bucket) {
    final controller = widget.controller;
    final index = widget.index;
    if (!controller.hasClients ||
        bucket < 0 ||
        bucket >= index.buckets.length) {
      return;
    }
    final position = controller.position;
    final target = index.buckets[bucket].first;
    final token = ++_jump;
    final content = position.maxScrollExtent + position.viewportDimension;
    position.jumpTo(
      (target / index.length * content).clamp(
        position.minScrollExtent,
        position.maxScrollExtent,
      ),
    );
    _settle(bucket, target, token, 0);
  }

  void _settle(int bucket, int target, int token, int attempt) {
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!mounted || token != _jump || !widget.controller.hasClients) return;
      final position = widget.controller.position;
      final root = position.context.storageContext.findRenderObject();
      final adaptor = root == null ? null : _adaptorUnder(root);
      if (adaptor == null) return;
      int? firstIndex;
      var firstStart = 0.0;
      var lastIndex = 0;
      var lastEnd = 0.0;
      double? targetStart;
      var child = adaptor.firstChild;
      while (child != null) {
        final at = adaptor.indexOf(child);
        final start =
            adaptor.constraints.precedingScrollExtent +
            (adaptor.childScrollOffset(child) ?? 0);
        if (firstIndex == null) {
          firstIndex = at;
          firstStart = start;
        }
        lastIndex = at;
        lastEnd = start + child.size.height;
        if (at == target) targetStart = start;
        child = adaptor.childAfter(child);
      }
      double clamped(double pixels) =>
          pixels.clamp(position.minScrollExtent, position.maxScrollExtent);
      if (targetStart != null) {
        final landed = clamped(targetStart);
        if ((landed - position.pixels).abs() > 0.5) position.jumpTo(landed);
        _landedBucket = bucket;
        _landedPixels = landed;
        if (mounted) setState(() {});
        return;
      }
      if (firstIndex == null || attempt >= _settleAttempts) return;
      final average = (lastEnd - firstStart) / (lastIndex - firstIndex + 1);
      position.jumpTo(clamped(firstStart + (target - firstIndex) * average));
      _settle(bucket, target, token, attempt + 1);
    });
    SchedulerBinding.instance.ensureVisualUpdate();
  }

  static RenderSliverMultiBoxAdaptor? _adaptorUnder(RenderObject root) {
    RenderSliverMultiBoxAdaptor? found;
    void visit(RenderObject object) {
      if (found != null) return;
      if (object is RenderSliverMultiBoxAdaptor) {
        found = object;
        return;
      }
      object.visitChildren(visit);
    }

    visit(root);
    return found;
  }

  Future<void> _choose(int current) async {
    final picked = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => FastScrollSheet(
        index: widget.index,
        group: widget.group,
        current: current,
      ),
    );
    if (picked != null && mounted) _go(picked);
  }

  @override
  Widget build(BuildContext context) {
    final metrics = _metrics;
    final shown =
        widget.index.isUseful && metrics != null && metrics.maxScrollExtent > 0;
    return Stack(
      fit: StackFit.expand,
      children: [
        NotificationListener<ScrollMetricsNotification>(
          onNotification: _resized,
          child: NotificationListener<ScrollNotification>(
            onNotification: _scrolled,
            child: widget.child,
          ),
        ),
        if (shown) Positioned.fill(child: _overlay(context, metrics)),
      ],
    );
  }

  Widget _overlay(BuildContext context, ScrollMetrics metrics) {
    final strings = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final index = widget.index;
    final current = (_dragBucket ?? _currentBucket(metrics)).clamp(
      0,
      index.buckets.length - 1,
    );
    final bucket = index.buckets[current];
    final last = index.buckets.length - 1;
    final gesture = MediaQuery.systemGestureInsetsOf(context);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final edge = math.max(
      fastScrollMinimumInset,
      rtl ? gesture.left : gesture.right,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final travel = math.max(
          0.0,
          constraints.maxHeight - fastScrollHandleSize,
        );
        final top = _dragTop ?? _fraction(metrics) * travel;
        return Stack(
          children: [
            if (_dragBucket != null)
              Positioned.fill(
                child: IgnorePointer(
                  child: Padding(
                    padding: EdgeInsetsDirectional.only(
                      end: edge + fastScrollHandleSize + 8,
                    ),
                    child: Align(
                      alignment: AlignmentDirectional(
                        1,
                        travel <= 0 ? -1 : -1 + 2 * top / travel,
                      ),
                      child: ExcludeSemantics(
                        child: _Bubble(label: bucket.shown),
                      ),
                    ),
                  ),
                ),
              ),
            PositionedDirectional(
              top: top,
              end: edge,
              width: fastScrollHandleSize,
              height: fastScrollHandleSize,
              child: Semantics(
                container: true,
                slider: true,
                label: strings.libraryFastScrollLabel(widget.group.name),
                value: bucket.spoken,
                increasedValue:
                    index.buckets[math.min(current + 1, last)].spoken,
                decreasedValue: index.buckets[math.max(current - 1, 0)].spoken,
                onIncrease: current < last ? () => _go(current + 1) : null,
                onDecrease: current > 0 ? () => _go(current - 1) : null,
                onTap: () => unawaited(_choose(current)),
                child: GestureDetector(
                  excludeFromSemantics: true,
                  behavior: HitTestBehavior.opaque,
                  dragStartBehavior: DragStartBehavior.down,
                  onTap: () => unawaited(_choose(current)),
                  onVerticalDragStart: (_) => _start(top),
                  onVerticalDragUpdate: (details) => _drag(details, travel),
                  onVerticalDragEnd: (_) => _end(),
                  onVerticalDragCancel: _end,
                  child: Center(
                    child: Material(
                      color: colors.surfaceContainerHigh,
                      elevation: 2,
                      shape: StadiumBorder(
                        side: BorderSide(color: colors.outline),
                      ),
                      child: SizedBox(
                        width: 28,
                        height: 40,
                        child: Icon(
                          Icons.unfold_more,
                          size: 20,
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Material(
      color: colors.inverseSurface,
      elevation: 4,
      borderRadius: BorderRadius.circular(24),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minWidth: fastScrollHandleSize,
          minHeight: fastScrollHandleSize,
          maxWidth: math.max(
            fastScrollHandleSize,
            MediaQuery.sizeOf(context).width * 0.6,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge?.copyWith(
                color: colors.onInverseSurface,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class FastScrollSheet extends StatelessWidget {
  const FastScrollSheet({
    required this.index,
    required this.group,
    required this.current,
    super.key,
  });

  final FastScrollIndex index;

  final FastScrollGroup group;

  final int current;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Semantics(
            header: true,
            child: Text(
              strings.libraryFastScrollLabel(group.name),
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
        ),
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var i = 0; i < index.buckets.length; i++)
                  ChoiceChip(
                    label: Text(
                      index.buckets[i].shown,
                      semanticsLabel: index.buckets[i].spoken,
                    ),
                    selected: i == current,
                    showCheckmark: true,
                    onSelected: (_) => Navigator.pop(context, i),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
