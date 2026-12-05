library;

import 'package:material_ui/material_ui.dart';

import '../calendar/service_answer.dart';
import '../home/home_section.dart';

class StatusSection<T> extends StatelessWidget {
  const StatusSection({
    required this.title,
    required this.answers,
    required this.onRetry,
    required this.body,
    super.key,
  });

  final String title;
  final ServiceAnswers<T>? answers;
  final void Function() onRetry;
  final Widget Function(BuildContext context, List<T> value) body;

  @override
  Widget build(BuildContext context) {
    final all = answers;
    if (all == null || all.isEmpty) return const SizedBox.shrink();
    final margin =
        ListTileTheme.of(context).contentPadding ??
        const EdgeInsets.symmetric(horizontal: 16);
    final value = all.first.value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: margin.add(const EdgeInsets.only(top: 16, bottom: 8)),
          child: Semantics(
            header: true,
            child: Text(title, style: Theme.of(context).textTheme.titleLarge),
          ),
        ),
        ...homeServiceStates(context, all, onRetry: (_) => onRetry()),
        if (value != null)
          Padding(padding: margin, child: body(context, value)),
      ],
    );
  }
}
