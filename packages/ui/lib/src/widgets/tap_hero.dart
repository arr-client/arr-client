import 'package:material_ui/material_ui.dart';

State<StatefulWidget>? _flying;

mixin TapHeroState<T extends StatefulWidget> on State<T> {
  Object? get heroTag;

  bool get heroHasPicture;

  bool _armed = false;

  Animation<double>? _covered;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final next = ModalRoute.of(context)?.secondaryAnimation;
    if (next == _covered) return;
    _covered?.removeStatusListener(_onCovered);
    _covered = next?..addStatusListener(_onCovered);
  }

  @override
  void dispose() {
    _covered?.removeStatusListener(_onCovered);
    if (_flying == this) _flying = null;
    super.dispose();
  }

  void _onCovered(AnimationStatus status) {
    if (status == AnimationStatus.dismissed) _release();
  }

  void _release() {
    if (_armed && mounted) setState(() => _armed = false);
  }

  void armHero() {
    if (heroTag == null ||
        !heroHasPicture ||
        MediaQuery.disableAnimationsOf(context)) {
      return;
    }
    final other = _flying;
    if (other is TapHeroState && other != this) other._release();
    _flying = this;
    setState(() => _armed = true);
  }

  VoidCallback? armedOn(VoidCallback? onTap) {
    if (onTap == null) return null;
    return () {
      armHero();
      onTap();
    };
  }

  Widget heroOf(Widget poster) {
    final tag = heroTag;
    if (!_armed || tag == null) return poster;
    return Hero(tag: tag, child: poster);
  }
}

typedef TapHeroBuilder = Widget Function(
  BuildContext context,
  VoidCallback? Function(VoidCallback? onTap) armedOn,
  Widget Function(Widget poster) heroOf,
);

class TapHero extends StatefulWidget {
  const TapHero({
    required this.tag,
    required this.hasPicture,
    required this.builder,
    super.key,
  });

  final Object? tag;

  final bool hasPicture;

  final TapHeroBuilder builder;

  @override
  State<TapHero> createState() => _TapHeroState();
}

class _TapHeroState extends State<TapHero> with TapHeroState {
  @override
  Object? get heroTag => widget.tag;

  @override
  bool get heroHasPicture => widget.hasPicture;

  @override
  Widget build(BuildContext context) =>
      widget.builder(context, armedOn, heroOf);
}
