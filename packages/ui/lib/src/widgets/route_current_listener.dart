import 'package:material_ui/material_ui.dart';

import '../layout/shell_current.dart';

class RouteCurrentListener extends StatefulWidget {
  const RouteCurrentListener({
    required this.onChanged,
    required this.child,
    super.key,
  });

  final ValueChanged<bool> onChanged;

  final Widget child;

  @override
  State<RouteCurrentListener> createState() => _RouteCurrentListenerState();
}

class _RouteCurrentListenerState extends State<RouteCurrentListener> {
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.isCurrentOf(context) ?? true;
    final frame = ShellCurrent.of(context);
    widget.onChanged(route && frame);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
