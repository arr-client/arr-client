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
    return VisiblePoller(
      poll: controller.poll,
      interval: providersPollInterval,
      maxInterval: providersPollMaxInterval,
      child: Scaffold(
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
            emptyBuilder: (context, providers, {required isStale}) =>
                EmptyState(
                  icon: Icons.dns_outlined,
                  message: isStale
                      ? strings.providersNoneStale
                      : strings.providersNone,
                ),
            builder: (_, providers, {required isStale}) => _Providers(
              providers: providers,
              fetchedAt: controller.fetchedAt,
            ),
          ),
        ),
      ),
    );
  }
}

const providersPollInterval = Duration(seconds: 60);

const providersPollMaxInterval = Duration(minutes: 5);

const _ageRefresh = Duration(seconds: 15);

class _Providers extends ConsumerStatefulWidget {
  const _Providers({required this.providers, required this.fetchedAt});

  final List<ProviderStatus> providers;

  final DateTime fetchedAt;

  @override
  ConsumerState<_Providers> createState() => _ProvidersState();
}

class _ProvidersState extends ConsumerState<_Providers> {
  late final Timer _ageTimer;

  @override
  void initState() {
    super.initState();
    _ageTimer = Timer.periodic(_ageRefresh, (_) => setState(() {}));
  }

  @override
  void dispose() {
    _ageTimer.cancel();
    super.dispose();
  }

  String _age(BazarrLocalizations strings, Duration age) {
    if (age.inDays > 0) return strings.providersAgeDays(age.inDays);
    if (age.inHours > 0) return strings.providersAgeHours(age.inHours);
    if (age.inMinutes > 0) return strings.providersAgeMinutes(age.inMinutes);
    return strings.providersAgeNow;
  }

  @override
  Widget build(BuildContext context) {
    final strings = BazarrLocalizations.of(context);
    final theme = Theme.of(context);
    final age = ref.read(readClockProvider)().difference(widget.fetchedAt);
    final ageText = _age(strings, age);
    final readLine = strings.providersRead(ageText);
    final providers = widget.providers;
    return LayoutBuilder(
      builder: (context, constraints) => ListView.separated(
        padding: EdgeInsets.symmetric(
          horizontal: screenMargin(constraints.maxWidth),
          vertical: 12,
        ),
        itemCount: providers.length + 1,
        separatorBuilder: (context, index) => const SizedBox(height: 8),
        itemBuilder: (context, index) => index == 0
            ? Semantics(
                container: true,
                label: '$readLine. ${strings.providersNote}',
                child: ExcludeSemantics(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(strings.providersNote),
                      const SizedBox(height: 4),
                      Text(
                        readLine,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              )
            : _ProviderCard(
                status: providers[index - 1],
                readAge: age < const Duration(minutes: 1) ? null : ageText,
              ),
      ),
    );
  }
}

class _ProviderCard extends StatelessWidget {
  const _ProviderCard({required this.status, required this.readAge});

  final ProviderStatus status;

  final String? readAge;

  @override
  Widget build(BuildContext context) {
    final strings = BazarrLocalizations.of(context);
    final theme = Theme.of(context);
    final look = _look(context, strings, status.health);
    final tone = look.tone;
    final name = serverText(status.name) ?? strings.untitled;
    final details = [
      if (status.reason case final reason?) strings.providerReason(reason),
      if (status.retry case final retry?)
        if (readAge case final age?)
          strings.providerRetryAsRead(retry, age)
        else
          strings.providerRetry(retry),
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
