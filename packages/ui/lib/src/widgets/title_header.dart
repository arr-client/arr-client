import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../theme/cinema_colors.dart';
import '../theme/cinema_text.dart';
import '../theme/item_state_colors.dart';
import 'item_state_lines.dart';

class TitleAction {
  const TitleAction.button({
    required this.label,
    required this.icon,
    required this.onPressed,
  }) : tone = null,
       isButton = true;

  const TitleAction.status({required this.label, required this.icon, this.tone})
    : onPressed = null,
      isButton = false;

  final String label;

  final IconData icon;

  final VoidCallback? onPressed;

  final StateTone? tone;

  final bool isButton;
}

class TitleHeader extends StatelessWidget {
  const TitleHeader({
    required this.title,
    this.backdrop,
    this.logo,
    this.poster,
    this.factLine,
    this.rating,
    this.chips = const [],
    this.action,
    this.heroTag,
    this.bleed = false,
    this.inset = 0,
    this.titleInset = 0,
    this.compact = false,
    this.blurBackdrop = false,
    super.key,
  });

  final String title;

  final ImageProvider<Object>? backdrop;

  final ImageProvider<Object>? logo;

  final Widget? poster;

  final String? factLine;

  final String? rating;

  final List<Widget> chips;

  final TitleAction? action;

  final Object? heroTag;

  final bool bleed;

  final double inset;

  final double titleInset;

  final bool compact;

  final bool blurBackdrop;

  static const blurSigma = 24.0;

  static const maxBackdropHeight = 420.0;

  static const posterWidth = 112.0;

  static const fadeHeight = 56.0;

  static const logoMaxHeight = 72.0;

  static const logoMaxShare = 0.6;

  static const fadeDuration = Duration(milliseconds: 150);

  static const largeTextScale = 2.0;

  static const _gap = 16.0;

  static const _belowGap = 28.0;

  static const _bottomGap = 24.0;

  static const _compactBelowGap = 16.0;

  static const _compactBottomGap = 8.0;

  static const _compactActionGap = 8.0;

  static const _target = 48.0;

  static const _actionMaxWidth = 480.0;

  static const _besideFrom = 160.0;

  @override
  Widget build(BuildContext context) {
    final cinema = CinemaColors.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
        final canPose =
            poster != null &&
            width - 2 * inset - posterWidth - _gap >= _besideFrom * scale;
        final stacked = backdrop != null && scale >= largeTextScale;
        final art = backdrop == null
            ? _typographic(context, cinema)
            : _pictured(context, cinema, width, stacked);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            bleed
                ? art
                : ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: art,
                  ),
            Padding(
              padding: EdgeInsets.fromLTRB(
                inset,
                compact ? _compactBelowGap : _belowGap,
                inset,
                compact ? _compactBottomGap : _bottomGap,
              ),
              child: _below(context, cinema, canPose, stacked),
            ),
          ],
        );
      },
    );
  }

  Widget _typographic(BuildContext context, CinemaColors cinema) {
    final style = CinemaText.heroTitle(context);
    return ColoredBox(
      color: cinema.raised,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ColoredBox(color: cinema.accent, child: const SizedBox(height: 2)),
          Padding(
            padding: const EdgeInsets.all(_gap),
            child: Semantics(
              header: true,
              container: true,
              child: Text(title, style: style),
            ),
          ),
        ],
      ),
    );
  }

  Widget _pictured(
    BuildContext context,
    CinemaColors cinema,
    double width,
    bool stacked,
  ) {
    final animate = !MediaQuery.disableAnimationsOf(context);
    final dark = CinemaColors.dark;
    final height = min(width * 9 / 16, maxBackdropHeight);
    final image = ResizeImage(
      backdrop!,
      width: (width * MediaQuery.devicePixelRatioOf(context)).ceil(),
      policy: ResizeImagePolicy.fit,
    );
    final base = ColoredBox(color: dark.raised);
    final picture = Image(
      image: image,
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
      excludeFromSemantics: true,
      gaplessPlayback: true,
      frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
        if (wasSynchronouslyLoaded) return child;
        if (!animate) return frame == null ? base : child;
        return AnimatedOpacity(
          opacity: frame == null ? 0 : 1,
          duration: fadeDuration,
          child: child,
        );
      },
      errorBuilder: (context, error, stackTrace) {
        unawaited(image.evict());
        return base;
      },
    );
    final layer = ExcludeSemantics(
      child: ColoredBox(
        color: dark.raised,
        child: blurBackdrop
            ? ClipRect(
                child: ImageFiltered(
                  imageFilter: ui.ImageFilter.blur(
                    sigmaX: blurSigma,
                    sigmaY: blurSigma,
                    tileMode: ui.TileMode.mirror,
                  ),
                  child: picture,
                ),
              )
            : picture,
      ),
    );
    if (stacked) return SizedBox(height: height, child: layer);
    final heading = _heading(context, dark, width);
    return Stack(
      children: [
        Positioned.fill(child: layer),
        ConstrainedBox(
          constraints: BoxConstraints(minHeight: height),
          child: Align(
            alignment: AlignmentDirectional.bottomStart,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: fadeHeight,
                  child: DecoratedBox(
                    decoration: BoxDecoration(gradient: dark.scrimGradient),
                  ),
                ),
                ColoredBox(
                  color: dark.scrim,
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      max(_gap, titleInset),
                      0,
                      max(_gap, titleInset),
                      _gap,
                    ),
                    child: heading,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _heading(BuildContext context, CinemaColors dark, double width) {
    final style = CinemaText.heroTitle(context).copyWith(color: dark.text);
    final text = Text(title, style: style);
    final source = logo;
    final Widget content;
    if (source == null) {
      content = text;
    } else {
      final logoWidth = (width - 2 * max(_gap, titleInset)) * logoMaxShare;
      final image = ResizeImage(
        source,
        width: (logoWidth * MediaQuery.devicePixelRatioOf(context)).ceil(),
        policy: ResizeImagePolicy.fit,
      );
      content = Align(
        alignment: AlignmentDirectional.centerStart,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: logoWidth,
            maxHeight: logoMaxHeight,
          ),
          child: Image(
            image: image,
            fit: BoxFit.contain,
            alignment: AlignmentDirectional.centerStart,
            gaplessPlayback: true,
            errorBuilder: (context, error, stackTrace) {
              unawaited(image.evict());
              return text;
            },
          ),
        ),
      );
    }
    if (source == null) {
      return Semantics(header: true, container: true, child: content);
    }
    return Semantics(
      header: true,
      container: true,
      label: title,
      child: ExcludeSemantics(child: content),
    );
  }

  Widget _below(
    BuildContext context,
    CinemaColors cinema,
    bool withPoster,
    bool stacked,
  ) {
    final theme = Theme.of(context);
    final line = factLine;
    final stars = rating;
    final facts = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (line != null && line.isNotEmpty)
          Text(line, style: CinemaText.reason(context)),
        if (stars != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: MergeSemantics(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ExcludeSemantics(
                    child: Icon(
                      Icons.star,
                      size: 18,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(stars, style: CinemaText.reason(context)),
                  ),
                ],
              ),
            ),
          ),
        if (chips.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: chips,
            ),
          ),
      ],
    );
    final top = poster == null || !withPoster
        ? facts
        : Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: posterWidth,
                height: posterWidth * 3 / 2,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: _posterOf(context),
                ),
              ),
              const SizedBox(width: _gap),
              Expanded(child: facts),
            ],
          );
    final act = action;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (stacked) ...[
          Semantics(
            header: true,
            container: true,
            child: Text(title, style: CinemaText.heroTitle(context)),
          ),
          const SizedBox(height: _gap),
        ],
        if (act != null) ...[
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: _actionMaxWidth),
              child: _actionOf(context, cinema, act),
            ),
          ),
          SizedBox(height: compact ? _compactActionGap : _gap + 8),
        ],
        top,
      ],
    );
  }

  Widget _posterOf(BuildContext context) {
    final tag = heroTag;
    final child = poster!;
    if (tag == null || MediaQuery.disableAnimationsOf(context)) return child;
    return Hero(tag: tag, child: child);
  }

  Widget _actionOf(BuildContext context, CinemaColors cinema, TitleAction act) {
    if (act.isButton) {
      return SizedBox(
        width: double.infinity,
        child: FilledButton(
          style: FilledButton.styleFrom(
            minimumSize: const Size(_target, _target),
            backgroundColor: cinema.accent,
            foregroundColor: cinema.canvas,
          ),
          onPressed: act.onPressed,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ExcludeSemantics(child: Icon(act.icon)),
              const SizedBox(width: 8),
              Flexible(child: Text(act.label, textAlign: TextAlign.center)),
            ],
          ),
        ),
      );
    }
    final tone = act.tone;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: _target),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: tone == null
            ? Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ExcludeSemantics(child: Icon(act.icon)),
                  const SizedBox(width: 8),
                  Flexible(child: Text(act.label)),
                ],
              )
            : StateChip(tone: tone, icon: act.icon, text: act.label),
      ),
    );
  }
}
