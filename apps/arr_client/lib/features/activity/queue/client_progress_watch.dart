import 'package:material_ui/material_ui.dart';

import 'client_progress_controller.dart';
import 'visible_watch.dart';

class ClientProgressWatch extends StatelessWidget {
  const ClientProgressWatch({
    required this.child,
    this.enabled = true,
    super.key,
  });

  final Widget child;

  final bool enabled;

  @override
  Widget build(BuildContext context) => VisibleWatch(
    enabled: enabled,
    watch: (ref) => ref.read(clientProgressProvider.notifier).watch(),
    child: child,
  );
}
