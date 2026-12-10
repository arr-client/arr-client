import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/bazarr_localizations.dart';
import '../models/provider_status.dart';
import 'bazarr_source.dart';
import 'read_controllers.dart';

typedef _Look = ({IconData icon, StateTone tone, String word});

_Look _look(
  BuildContext context,
  BazarrLocalizations strings,
  ProviderHealth health,
) {
  final colors = ItemStateColors.ofContext(context);
  return switch (health) {
    ProviderHealth.good => (
      icon: Icons.check_circle_outline,
      tone: colors.downloaded,
      word: strings.providerGood,
    ),
    ProviderHealth.throttled => (
      icon: Icons.timer_outlined,
      tone: colors.needsAttention,
      word: strings.providerThrottled,
    ),
    ProviderHealth.failing => (
      icon: Icons.error_outline,
      tone: colors.missing,
      word: strings.providerFailing,
    ),
    ProviderHealth.unknown => (
      icon: Icons.help_outline,
      tone: colors.unmonitored,
      word: strings.providerUnknown,
    ),
  };
}

class ProvidersScreen extends ConsumerWidget {
  const ProvidersScreen({required this.source, super.key});

  final BazarrSource source;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = BazarrLocalizations.of(context);
    final state = ref.watch(providerStatusesProvider(source));
    final controller = ref.read(providerStatusesProvider(source).notifier);
    return Scaffold(
      appBar: AppBar(
        title: Text(strings.providersTitle),
        actions: [
          IconButton(
            tooltip: strings.refresh,
            icon: const Icon(Icons.refresh),
            onPressed: state is ViewLoading
                ? null
                : () => unawaited(controller.reload()),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: StateScaffold<List<ProviderStatus>>(
          state: state,
          onRetry: () => unawaited(controller.reload()),
          isEmpty: (providers) => providers.isEmpty,
          emptyMessage: strings.providersNone,
          builder: (_, providers, {required isStale}) =>
              _Providers(providers: providers),
        ),
      ),
    );
  }
}

class _Providers extends StatelessWidget {
  const _Providers({required this.providers});

  final List<ProviderStatus> providers;

  @override
  Widget build(BuildContext context) {
    final strings = BazarrLocalizations.of(context);
    return LayoutBuilder(
      builder: (context, constraints) => ListView.separated(
        padding: EdgeInsets.symmetric(
          horizontal: screenMargin(constraints.maxWidth),
          vertical: 12,
        ),
        itemCount: providers.length + 1,
        separatorBuilder: (context, index) => const SizedBox(height: 8),
        itemBuilder: (context, index) => index == 0
            ? Text(strings.providersNote)
            : _ProviderCard(status: providers[index - 1]),
      ),
    );
  }
}

class _ProviderCard extends StatelessWidget {
  const _ProviderCard({required this.status});

  final ProviderStatus status;

  @override
  Widget build(BuildContext context) {
    final strings = BazarrLocalizations.of(context);
    final theme = Theme.of(context);
    final look = _look(context, strings, status.health);
    final tone = look.tone;
    final name = serverText(status.name) ?? strings.untitled;
    final details = [
      if (status.reason case final reason?) strings.providerReason(reason),
      if (status.retry case final retry?) strings.providerRetry(retry),
    ];
    return Material(
      color: tone.container,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      clipBehavior: Clip.antiAlias,
      child: StateAccent.toned(
        tone: tone,
        child: Semantics(
          container: true,
          label: [look.word, name, ...details].join('. '),
          child: ExcludeSemantics(
            child: Padding(
              padding: const EdgeInsetsDirectional.only(
                start: StateAccent.barWidth + 12,
                end: 12,
                top: 12,
                bottom: 12,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  StateBadge(
                    tone: tone,
                    icon: look.icon,
                    word: look.word,
                    announce: false,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: tone.onContainer,
                          ),
                        ),
                        Text(
                          look.word,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: tone.onContainer,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        for (final line in details)
                          Text(
                            line,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: tone.onContainer,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
