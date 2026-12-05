import 'package:material_ui/material_ui.dart';

import 'queue_controller.dart';
import 'visible_watch.dart';

class QueueWatch extends StatelessWidget {
  const QueueWatch({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) => VisibleWatch(
    watch: (ref) => ref.read(queueProvider.notifier).watch(),
    child: child,
  );
}
