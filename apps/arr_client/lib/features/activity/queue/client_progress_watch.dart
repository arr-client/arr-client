import 'package:material_ui/material_ui.dart';

import 'client_progress_controller.dart';
import 'visible_watch.dart';

class ClientProgressWatch extends StatelessWidget {
  const ClientProgressWatch({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) => VisibleWatch(
    watch: (ref) => ref.read(clientProgressProvider.notifier).watch(),
    child: child,
  );
}
