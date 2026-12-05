import 'package:material_ui/material_ui.dart';

class OnShown extends StatefulWidget {
  const OnShown({
    required this.onShown,
    required this.child,
    this.subject,
    super.key,
  });

  final void Function({required bool first}) onShown;

  final Object? subject;
  final Widget child;

  @override
  State<OnShown> createState() => _OnShownState();
}

class _OnShownState extends State<OnShown> {
  bool? _visible;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final visible = TickerMode.valuesOf(context).enabled;
    final first = _visible == null;
    final shown = visible && _visible != true;
    _visible = visible;
    if (shown) widget.onShown(first: first);
  }

  @override
  void didUpdateWidget(OnShown oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.subject != oldWidget.subject && (_visible ?? false)) {
      widget.onShown(first: false);
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
