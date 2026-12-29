import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../l10n/generated/ui_localizations.dart';
import '../theme/cinema_colors.dart';
import 'poster_card.dart';
import 'screen_margin.dart';
import 'section_heading.dart';
import 'title_header.dart';

class SkeletonPulse extends StatefulWidget {
  const SkeletonPulse({required this.child, super.key});

  final Widget child;

  static const period = Duration(milliseconds: 1400);

  @override
  State<SkeletonPulse> createState() => _SkeletonPulseState();
}

class _SkeletonPulseState extends State<SkeletonPulse>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: SkeletonPulse.period,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still =
        MediaQuery.disableAnimationsOf(context) ||
        MediaQuery.accessibleNavigationOf(context);
    if (still) {
      _controller
        ..stop()
        ..value = 0;
    } else if (!_controller.isAnimating) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _PulseScope(notifier: _controller, child: widget.child);
}

class _PulseScope extends InheritedNotifier<AnimationController> {
  const _PulseScope({
    required AnimationController super.notifier,
    required super.child,
  });
}

class LoadingSkeleton extends StatelessWidget {
  const LoadingSkeleton({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    liveRegion: true,
    label: UiLocalizations.of(context).loading,
    child: ExcludeSemantics(child: SkeletonPulse(child: child)),
  );
}

class SkeletonBlock extends StatelessWidget {
  const SkeletonBlock({this.width, this.height, this.radius = 8, super.key});

  final double? width;

  final double? height;

  final double radius;

  @override
  Widget build(BuildContext context) {
    final cinema = CinemaColors.of(context);
    final pulse = context
        .dependOnInheritedWidgetOfExactType<_PulseScope>()
        ?.notifier;
    final color =
        Color.lerp(cinema.raised, cinema.raisedHigh, pulse?.value ?? 0) ??
        cinema.raised;
    return SizedBox(
      width: width,
      height: height,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(radius),
        ),
      ),
    );
  }
}

class PosterGridSkeleton extends StatelessWidget {
  const PosterGridSkeleton({
    required this.columns,
    required this.posterWidth,
    required this.extent,
    required this.padding,
    this.crossSpacing = 8,
    this.mainSpacing = 8,
    super.key,
  });

  final int columns;

  final double posterWidth;

  final double extent;

  final EdgeInsets padding;

  final double crossSpacing;

  final double mainSpacing;

  static const defaultRows = 3;

  static const maxRows = 12;

  static const captionHeight = 12.0;

  static const captionGap = 6.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final room = extent - posterWidth * PosterCard.aspect - captionGap;
      final rows = constraints.hasBoundedHeight
          ? ((constraints.maxHeight - padding.vertical) /
                    (extent + mainSpacing))
                .ceil()
                .clamp(1, maxRows)
          : defaultRows;
      return GridView.builder(
        physics: const NeverScrollableScrollPhysics(),
        padding: padding,
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: columns,
          mainAxisSpacing: mainSpacing,
          crossAxisSpacing: crossSpacing,
          mainAxisExtent: extent,
        ),
        itemCount: columns * rows,
        itemBuilder: (context, index) => Align(
          alignment: AlignmentDirectional.topStart,
          child: SizedBox(
            width: posterWidth,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                SkeletonBlock(
                  key: ValueKey(('poster', index)),
                  width: posterWidth,
                  height: posterWidth * PosterCard.aspect,
                ),
                if (room >= captionHeight) ...[
                  const SizedBox(height: captionGap),
                  const SkeletonBlock(height: captionHeight, radius: 4),
                ],
                if (room >= 2 * captionHeight + captionGap) ...[
                  const SizedBox(height: captionGap),
                  SkeletonBlock(
                    width: posterWidth * 0.6,
                    height: captionHeight,
                    radius: 4,
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    },
  );
}

class PosterRailSkeleton extends StatelessWidget {
  const PosterRailSkeleton({super.key});

  static const count = 6;

  static const headingHeight = 20.0;

  @override
  Widget build(BuildContext context) {
    final width = PosterCard.widthFor(MediaQuery.sizeOf(context).width);
    final margin = pageMargin(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsetsDirectional.only(start: margin),
          child: const SkeletonBlock(
            width: 160,
            height: headingHeight,
            radius: 4,
          ),
        ),
        const SizedBox(height: SectionSpacing.headingToContent),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsetsDirectional.only(start: margin),
          child: Row(
            children: [
              for (var i = 0; i < count; i++)
                Padding(
                  padding: const EdgeInsetsDirectional.only(
                    end: PosterCard.gap,
                  ),
                  child: SkeletonBlock(
                    width: width,
                    height: width * PosterCard.aspect,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class PosterListSkeleton extends StatelessWidget {
  const PosterListSkeleton({
    required this.itemExtent,
    required this.posterWidth,
    super.key,
  });

  final double itemExtent;

  final double posterWidth;

  static const gap = 12.0;

  static const verticalPadding = 8.0;

  static const defaultRows = 6;

  static const maxRows = 20;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final rows = constraints.hasBoundedHeight
          ? (constraints.maxHeight / itemExtent).ceil().clamp(1, maxRows)
          : defaultRows;
      final margin = screenMargin(constraints.maxWidth);
      return ListView.builder(
        physics: const NeverScrollableScrollPhysics(),
        itemExtent: itemExtent,
        itemCount: rows,
        itemBuilder: (context, index) => Padding(
          padding: EdgeInsetsDirectional.fromSTEB(
            margin,
            verticalPadding,
            margin,
            verticalPadding,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SkeletonBlock(
                width: posterWidth,
                height: posterWidth * PosterCard.aspect,
                radius: 4,
              ),
              const SizedBox(width: gap),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SkeletonBlock(height: 16, radius: 4),
                    SizedBox(height: 8),
                    SkeletonBlock(width: 120, height: 12, radius: 4),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class TitleSkeleton extends StatelessWidget {
  const TitleSkeleton({super.key});

  static const posterKey = ValueKey('titleSkeletonPoster');

  static const backdropKey = ValueKey('titleSkeletonBackdrop');

  static const _gap = 16.0;

  static const _belowGap = 28.0;

  static const _besideFrom = 160.0;

  static const _lineHeight = 20.0;

  static double backdropHeight(double width) =>
      math.min(width * 9 / 16, TitleHeader.maxBackdropHeight);

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final margin = screenMargin(constraints.maxWidth);
      final width = constraints.maxWidth - 2 * margin;
      final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
      final beside =
          width - TitleHeader.posterWidth - _gap >= _besideFrom * scale;
      const poster = SkeletonBlock(
        key: posterKey,
        width: TitleHeader.posterWidth,
        height: TitleHeader.posterWidth * PosterCard.aspect,
      );
      final lines = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: const [
          SkeletonBlock(height: _lineHeight, radius: 4),
          SizedBox(height: 12),
          SkeletonBlock(width: 160, height: _lineHeight, radius: 4),
        ],
      );
      return SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(margin, 8, margin, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SkeletonBlock(
              key: backdropKey,
              height: backdropHeight(width),
              radius: 12,
            ),
            Padding(
              padding: const EdgeInsets.only(top: _belowGap, bottom: 24),
              child: beside
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        poster,
                        const SizedBox(width: _gap),
                        Expanded(child: lines),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: poster,
                        ),
                        const SizedBox(height: _gap),
                        lines,
                      ],
                    ),
            ),
          ],
        ),
      );
    },
  );
}
