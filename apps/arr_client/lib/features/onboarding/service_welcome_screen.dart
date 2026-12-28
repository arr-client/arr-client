library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/navigation/destinations.dart';
import '../../app/navigation/locations.dart';
import '../../app/providers.dart';
import '../../src/l10n/generated/app_localizations.dart';
import '../calendar/calendar_tiles.dart';
import '../home/service_mark.dart';
import '../library/library_controller.dart';
import 'service_welcome_data.dart';

class ServiceWelcomeScreen extends ConsumerWidget {
  const ServiceWelcomeScreen({required this.instanceId, super.key});

  final String instanceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final scope = ref.watch(scopeProvider);
    final active = scope?.instance(instanceId);
    final kind = active?.capability(CapabilityKind.library)?.itemKind;
    final source = kind == null
        ? null
        : ref.watch(
            libraryProvider(kind).select((state) => state.source(instanceId)),
          );
    final entries = source?.entries;
    final read = welcomeRead(
      scoped: active != null,
      kind: kind,
      found: source != null,
      isLoading: source?.isLoading ?? false,
      failure: source?.failure,
      items: entries == null ? null : [for (final e in entries) e.item],
    );
    final discoverOffered = Navigation.of(scope).destinations
        .contains(AppDestination.discover);
    final mark = ServiceMark(descriptor: active?.module.descriptor);

    return Scaffold(
      appBar: AppBar(),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final margin = contentMargin(constraints.maxWidth);
          return SingleChildScrollView(
            padding: const EdgeInsets.only(bottom: 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(margin, 16, margin, 0),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      mark,
                      const SizedBox(width: 16),
                      Expanded(
                        child: Semantics(
                          header: true,
                          child: Text(
                            active?.instance.name ?? '',
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(margin, 16, margin, 0),
                  child: _Summary(
                    read: read,
                    onRetry: () {
                      if (kind == null) return;
                      unawaited(
                        ref
                            .read(libraryProvider(kind).notifier)
                            .retry(instanceId),
                      );
                    },
                  ),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(margin, 16, margin, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      FilledButton(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(48, 48),
                        ),
                        onPressed: () => context.go(
                          destinationLocation(AppDestination.home),
                        ),
                        child: Text(strings.serviceWelcomeOpenHome),
                      ),
                      if (discoverOffered) ...[
                        const SizedBox(height: 8),
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(48, 48),
                          ),
                          onPressed: () => context.go(
                            destinationLocation(AppDestination.discover),
                          ),
                          child: Text(strings.serviceWelcomeDiscover),
                        ),
                      ],
                    ],
                  ),
                ),
                switch (read) {
                  WelcomeReading() => const _SkeletonRail(),
                  WelcomeLibrary(:final posters) when posters.isNotEmpty =>
                    Padding(
                      padding: const EdgeInsets.only(top: 24),
                      child: PosterRail(
                        title: strings.serviceWelcomeRail,
                        itemCount: posters.length,
                        square: welcomeSquare(posters.first.ref.kind),
                        itemBuilder: (context, index, width) {
                          final item = posters[index];
                          return PosterCard(
                            key: ValueKey(('welcome', item.ref)),
                            kind: item.ref.kind,
                            images: item.images,
                            artwork: active?.context.artwork,
                            title: item.title,
                            width: width,
                            square: welcomeSquare(item.ref.kind),
                            index: index,
                            count: posters.length,
                            onTap: () =>
                                openItem(context, ref, item.ref, item.title),
                          );
                        },
                      ),
                    ),
                  _ => const SizedBox.shrink(),
                },
              ],
            ),
          );
        },
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.read, required this.onRetry});

  final WelcomeRead read;

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final style = Theme.of(context).textTheme.titleMedium;
    Widget line(String shown, String spoken) => Semantics(
      liveRegion: true,
      container: true,
      label: spoken,
      child: ExcludeSemantics(child: Text(shown, style: style)),
    );
    return switch (read) {
      WelcomeReading() => Semantics(
        container: true,
        liveRegion: true,
        label: strings.serviceWelcomeReading,
        child: const ExcludeSemantics(child: _SkeletonCounts()),
      ),
      WelcomeFailed(:final failure) => QuietReadFailure(
        failure: failure,
        heading: strings.serviceWelcomeReadFailed,
        onRetry: onRetry,
      ),
      WelcomeNoLibrary() => line(
        strings.serviceWelcomeNoLibrary,
        strings.serviceWelcomeSpokenNoLibrary,
      ),
      WelcomeLibrary(:final count) when count == 0 => line(
        strings.serviceWelcomeEmpty,
        strings.serviceWelcomeSpokenEmpty,
      ),
      final WelcomeLibrary library => line(
        welcomeCounts(strings, library),
        strings.serviceWelcomeSpoken(welcomeCounts(strings, library)),
      ),
    };
  }
}

class _SkeletonCounts extends StatelessWidget {
  const _SkeletonCounts();

  @override
  Widget build(BuildContext context) {
    final raised = CinemaColors.of(context).raised;
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: SizedBox(
        width: 180,
        height: 24,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: raised,
            borderRadius: BorderRadius.circular(8),
          ),
        ),
      ),
    );
  }
}

class _SkeletonRail extends StatelessWidget {
  const _SkeletonRail();

  @override
  Widget build(BuildContext context) {
    final width = PosterCard.widthFor(MediaQuery.sizeOf(context).width);
    final raised = CinemaColors.of(context).raised;
    return ExcludeSemantics(
      child: Padding(
        padding: EdgeInsetsDirectional.only(
          start: pageMargin(context),
          top: SectionSpacing.betweenSections,
        ),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const NeverScrollableScrollPhysics(),
          child: Row(
            children: [
              for (var i = 0; i < 6; i++)
                Padding(
                  padding: const EdgeInsetsDirectional.only(
                    end: PosterCard.gap,
                  ),
                  child: SizedBox(
                    width: width,
                    height: width * 1.5,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: raised,
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
