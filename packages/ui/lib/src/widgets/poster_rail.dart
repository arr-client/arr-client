import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:material_ui/material_ui.dart';

import '../l10n/generated/ui_localizations.dart';
import '../theme/cinema_colors.dart';
import '../theme/cinema_text.dart';
import 'poster_card.dart';
import 'read_stamp.dart';
import 'screen_margin.dart';
import 'section_heading.dart';

typedef PosterRailItem = Widget Function(
  BuildContext context,
  int index,
  double width,
);

class PosterRail extends StatefulWidget {
  const PosterRail({
    required this.title,
    required this.itemCount,
    required this.itemBuilder,
    this.onSeeAll,
    this.readAt,
    this.withReason = false,
    this.square = false,
    this.extraHeight = 0,
    this.extraReasonLines = 0,
    this.note,
    this.spokenTitle,
    this.titleLines = 3,
    super.key,
  });

  final String title;

  final int titleLines;

  final String? spokenTitle;

  final int itemCount;

  final PosterRailItem itemBuilder;

  final VoidCallback? onSeeAll;

  final DateTime? readAt;

  final bool withReason;

  final bool square;

  final double extraHeight;

  final int extraReasonLines;

  final String? note;

  static const _largeText = 2.0;

  static const arrowSize = 48.0;

  static const pageShare = 0.85;

  static const dragDevices = {
    PointerDeviceKind.touch,
    PointerDeviceKind.mouse,
    PointerDeviceKind.stylus,
    PointerDeviceKind.invertedStylus,
    PointerDeviceKind.trackpad,
  };

  @override
  State<PosterRail> createState() => _PosterRailState();
}

class _PosterRailState extends State<PosterRail> {
  final _controller = ScrollController();

  final _arrows = ValueNotifier<int>(0);

  late final _policy = ReadingOrderTraversalPolicy(
    requestFocusCallback: _focusAndReveal,
  );

  bool _hovered = false;

  bool _focused = false;

  bool _before = false;

  bool _after = false;

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addHighlightModeListener(_onHighlightMode);
  }

  @override
  void dispose() {
    FocusManager.instance.removeHighlightModeListener(_onHighlightMode);
    _controller.dispose();
    _arrows.dispose();
    super.dispose();
  }

  void _onHighlightMode(FocusHighlightMode mode) {
    if (mounted) _arrows.value++;
  }

  void _focusAndReveal(
    FocusNode node, {
    ScrollPositionAlignmentPolicy? alignmentPolicy,
    double? alignment,
    Duration? duration,
    Curve? curve,
  }) {
    node.requestFocus();
    final target = node.context;
    if (target == null) return;
    Scrollable.ensureVisible(
      target,
      alignment: alignment ?? 1,
      alignmentPolicy:
          alignmentPolicy ?? ScrollPositionAlignmentPolicy.explicit,
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 200),
      curve: Curves.easeOut,
    );
  }

  bool _read(ScrollMetrics metrics) {
    final before = metrics.extentBefore > 0.5;
    final after = metrics.extentAfter > 0.5;
    if (before != _before || after != _after) {
      _before = before;
      _after = after;
      _arrows.value++;
    }
    return false;
  }

  void _page(int direction) {
    final position = _controller.position;
    final target =
        (position.pixels +
                direction * position.viewportDimension * PosterRail.pageShare)
            .clamp(position.minScrollExtent, position.maxScrollExtent);
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.jumpTo(target);
      return;
    }
    _controller.animateTo(
      target,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
    );
  }

  Widget _arrow(
    BuildContext context, {
    required bool left,
    required double top,
    required bool rtl,
  }) {
    final l10n = UiLocalizations.of(context);
    final dark = CinemaColors.dark;
    final direction = (left ? -1 : 1) * (rtl ? -1 : 1);
    return Positioned(
      left: left ? 4 : null,
      right: left ? null : 4,
      top: top,
      child: ExcludeFocus(
        child: IconButton(
          tooltip: left
              ? l10n.posterRailScrollLeft
              : l10n.posterRailScrollRight,
          style: IconButton.styleFrom(
            minimumSize: const Size.square(PosterRail.arrowSize),
            fixedSize: const Size.square(PosterRail.arrowSize),
            tapTargetSize: MaterialTapTargetSize.padded,
            backgroundColor: dark.scrim,
            foregroundColor: dark.text,
          ),
          onPressed: () => _page(direction),
          icon: Icon(left ? Icons.chevron_left : Icons.chevron_right),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = UiLocalizations.of(context);
    final title = widget.title;
    final margin = pageMargin(context);
    final width = PosterCard.widthFor(MediaQuery.sizeOf(context).width);
    final height = PosterCard.heightFor(
      context,
      width: width,
      reason: widget.withReason,
      square: widget.square,
      extraReasonLines: widget.extraReasonLines,
    );
    final stacked =
        MediaQuery.textScalerOf(context).scale(14) / 14 >=
        PosterRail._largeText;
    final seeAll = widget.onSeeAll;
    final stamp = widget.readAt;
    final heading = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeading(title, maxLines: widget.titleLines),
        if (widget.note case final note?)
          Text(note, style: CinemaText.reason(context)),
        if (stamp != null) ReadStamp(readAt: stamp),
      ],
    );
    final button = seeAll == null
        ? null
        : TextButton(
            onPressed: seeAll,
            child: Semantics(
              label: l10n.posterRailSeeAllOf(title),
              excludeSemantics: true,
              child: Text(l10n.posterRailSeeAll),
            ),
          );
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final posterHeight =
        width * (widget.square ? PosterCard.squareAspect : PosterCard.aspect);
    final arrowTop = posterHeight / 2 - PosterRail.arrowSize / 2;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: l10n.posterRailLabel(
        widget.spokenTitle ?? title,
        widget.itemCount,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsetsDirectional.symmetric(horizontal: margin),
            child: stacked || button == null
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [heading, ?button],
                  )
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(child: heading),
                      button,
                    ],
                  ),
          ),
          const SizedBox(height: SectionSpacing.headingToContent),
          SizedBox(
            height: height + widget.extraHeight,
            child: MouseRegion(
              onEnter: (_) {
                _hovered = true;
                _arrows.value++;
              },
              onExit: (_) {
                _hovered = false;
                _arrows.value++;
              },
              child: Focus(
                canRequestFocus: false,
                skipTraversal: true,
                onFocusChange: (focused) {
                  _focused = focused;
                  _arrows.value++;
                },
                child: Stack(
                  children: [
                    FocusTraversalGroup(
                      policy: _policy,
                      child: ScrollConfiguration(
                        behavior: ScrollConfiguration.of(context)
                            .copyWith(dragDevices: PosterRail.dragDevices),
                        child: NotificationListener<ScrollMetricsNotification>(
                          onNotification: (note) => _read(note.metrics),
                          child: NotificationListener<ScrollNotification>(
                            onNotification: (note) => _read(note.metrics),
                            child: ListView.builder(
                              controller: _controller,
                              scrollDirection: Axis.horizontal,
                              itemExtent: width + PosterCard.gap,
                              padding: EdgeInsetsDirectional.only(
                                start: margin,
                              ),
                              itemCount: widget.itemCount,
                              itemBuilder: (context, index) => Padding(
                                padding: const EdgeInsetsDirectional.only(
                                  end: PosterCard.gap,
                                ),
                                child: widget.itemBuilder(
                                  context,
                                  index,
                                  width,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Positioned.fill(
                      child: ListenableBuilder(
                        listenable: _arrows,
                        builder: (context, _) {
                          final wanted =
                              _hovered ||
                              (_focused &&
                                  FocusManager.instance.highlightMode ==
                                      FocusHighlightMode.traditional);
                          final showLeft = wanted && (rtl ? _after : _before);
                          final showRight = wanted && (rtl ? _before : _after);
                          return Stack(
                            children: [
                              if (showLeft)
                                _arrow(
                                  context,
                                  left: true,
                                  top: arrowTop,
                                  rtl: rtl,
                                ),
                              if (showRight)
                                _arrow(
                                  context,
                                  left: false,
                                  top: arrowTop,
                                  rtl: rtl,
                                ),
                            ],
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
