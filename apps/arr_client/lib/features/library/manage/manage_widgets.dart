import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

String itemName(LibraryItem item) => switch (item.year) {
  final year? => '${item.title} ($year)',
  null => item.title,
};

class Problem extends StatelessWidget {
  const Problem(this.message, {super.key});

  final String message;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(Icons.error_outline, color: Theme.of(context).colorScheme.error),
      const SizedBox(width: 8),
      Expanded(child: Semantics(liveRegion: true, child: Text(message))),
    ],
  );
}

class Waiting extends StatelessWidget {
  const Waiting({super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(16),
    child: Center(
      heightFactor: 1,
      child: CircularProgressIndicator(
        semanticsLabel: UiLocalizations.of(context).loading,
      ),
    ),
  );
}

String itemFailure(BuildContext context, ServiceFailure failure) =>
    failure is NotFound
    ? UiLocalizations.of(context).itemGone
    : failureMessage(context, failure);
