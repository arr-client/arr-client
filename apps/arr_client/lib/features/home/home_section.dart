import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import '../calendar/calendar_tiles.dart';
import '../calendar/service_answer.dart';

const homeRowLimit = 5;

(ServiceAnswers<T>, int) capEachService<T>(
  ServiceAnswers<T> answers,
  List<T> Function(ServiceAnswer<T> answer) order,
) {
  var left = 0;
  final capped = <ServiceAnswer<T>>[];
  for (final answer in answers) {
    final all = answer.value == null ? <T>[] : order(answer);
    final shown = all.take(homeRowLimit).toList();
    left += all.length - shown.length;
    capped.add(
      ServiceAnswer(
        instanceId: answer.instanceId,
        name: answer.name,
        loading: answer.loading,
        value: answer.value == null ? null : shown,
        fetchedAt: answer.fetchedAt,
        failure: answer.failure,
      ),
    );
  }
  return (capped, left);
}

EdgeInsetsGeometry _margin(BuildContext context) =>
    ListTileTheme.of(context).contentPadding ?? EdgeInsets.zero;

class HomeSection extends StatelessWidget {
  const HomeSection({required this.title, required this.children, super.key});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SliverToBoxAdapter(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: _margin(context)
              .add(const EdgeInsets.only(top: 16, bottom: 8)),
          child: Semantics(
            header: true,
            child: Text(title, style: Theme.of(context).textTheme.titleMedium),
          ),
        ),
        ...children,
      ],
    ),
  );
}

class HomeSubheading extends StatelessWidget {
  const HomeSubheading(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: _margin(context).add(const EdgeInsets.only(top: 8, bottom: 4)),
    child: Semantics(
      header: true,
      child: Text(text, style: Theme.of(context).textTheme.titleSmall),
    ),
  );
}

class HomeNote extends StatelessWidget {
  const HomeNote(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: _margin(context).add(const EdgeInsets.symmetric(vertical: 8)),
      child: Text(
        text,
        style: theme.textTheme.bodyMedium?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

class HomeSectionLink extends StatelessWidget {
  const HomeSectionLink({
    required this.label,
    required this.onPressed,
    super.key,
  });

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Align(
    alignment: AlignmentDirectional.centerStart,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: TextButton(onPressed: onPressed, child: Text(label)),
    ),
  );
}

List<Widget> homeServiceStates<T>(
  BuildContext context,
  ServiceAnswers<T> answers, {
  required void Function(String instanceId) onRetry,
}) => [
  for (final answer in answers)
    if (answer.failure != null)
      ServiceNotice<T>(
        key: ValueKey(answer.instanceId),
        answer: answer,
        onRetry: () => onRetry(answer.instanceId),
      )
    else if (answer.loading && answer.value == null)
      Padding(
        key: ValueKey(answer.instanceId),
        padding: _margin(context).add(const EdgeInsets.symmetric(vertical: 8)),
        child: LinearProgressIndicator(
          semanticsLabel: AppLocalizations.of(context)
              .homeLoadingService(answer.name),
        ),
      ),
  if (answers.any((answer) => answer.loading && answer.value != null))
    LinearProgressIndicator(
      semanticsLabel: UiLocalizations.of(context).loading,
    ),
];

ServiceAnswers<ImportedItem> withInterruptions(
  ServiceAnswers<ImportedItem> answers,
) => [
  for (final answer in answers)
    switch (answer.value) {
      RecentImports(coverage: ImportCoverage.interrupted, :final interruption?)
          when answer.failure == null =>
        answer.failed(interruption),
      _ => answer,
    },
];

List<Widget> partialImportNotes(
  BuildContext context,
  ServiceAnswers<ImportedItem> read,
  ServiceAnswers<ImportedItem> shown,
) {
  final strings = AppLocalizations.of(context);
  return [
    for (final (index, answer) in read.indexed)
      if (answer.value case final RecentImports imports
          when imports.partial && !answer.loading)
        if (shown[index].value?.length case final count? when count > 0)
          HomeNote(
            read.length > 1
                ? strings.homeLatestAlbumsOf(count, answer.name)
                : strings.homeLatestAlbums(count),
            key: ValueKey(('latest', answer.instanceId)),
          ),
  ];
}

extension HomeAnswers<T> on ServiceAnswers<T> {
  ServiceAnswers<T> forInstance(String? instanceId) => instanceId == null
      ? this
      : [
          for (final answer in this)
            if (answer.instanceId == instanceId) answer,
        ];

  bool get anyRead => any((answer) => answer.value != null);

  bool get allRead =>
      every((answer) => answer.value != null && answer.failure == null);
}
