library;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/navigation/destinations.dart';
import '../../app/navigation/locations.dart';
import '../../src/l10n/generated/app_localizations.dart';
import '../discover/discover_rail_view.dart';
import 'recent_searches.dart';

(ActiveInstance, DiscoveryProvider)? trendingSource(ProfileScope scope) =>
    scope.providers(CapabilityKind.discovery).firstOrNull;

class SearchTrending extends StatelessWidget {
  const SearchTrending({required this.scope, super.key});

  final ProfileScope scope;

  @override
  Widget build(BuildContext context) {
    final source = trendingSource(scope);
    if (source == null) return const SizedBox.shrink();
    final (active, provider) = source;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: DiscoverCategoryRail(
        key: ValueKey((active.instance.id, DiscoveryCategory.trending)),
        instanceId: active.instance.id,
        provider: provider,
        category: DiscoveryCategory.trending,
        note: AppLocalizations.of(context)
            .searchTrendingNote(active.instance.name),
      ),
    );
  }
}

class SearchStart extends ConsumerWidget {
  const SearchStart({
    required this.scope,
    required this.hint,
    required this.onPick,
    required this.onClear,
    this.cleared = false,
    super.key,
  });

  final ProfileScope scope;
  final String hint;
  final ValueChanged<String> onPick;
  final VoidCallback onClear;
  final bool cleared;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final recents = ref.watch(recentSearchesProvider);
    final trending = trendingSource(scope) != null;
    final told = cleared && recents.isEmpty;
    if (recents.isEmpty && !trending && !told) {
      return StateMessage(icon: Icons.search, message: hint);
    }
    final strings = AppLocalizations.of(context);
    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: EdgeInsets.only(
        top: 8,
        bottom: 24 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        if (recents.isNotEmpty)
          Padding(
            padding: EdgeInsets.symmetric(horizontal: pageMargin(context)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    strings.searchRecentHeading,
                    style: CinemaText.railHeading(context),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    for (final term in recents)
                      ActionChip(
                        key: ValueKey(('recent', term)),
                        materialTapTargetSize: MaterialTapTargetSize.padded,
                        avatar: const Icon(Icons.history),
                        label: Text(
                          term,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        onPressed: () => onPick(term),
                      ),
                  ],
                ),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    icon: const Icon(Icons.delete_outline),
                    label: Text(strings.searchRecentClear),
                    onPressed: onClear,
                  ),
                ),
                Text(
                  strings.searchRecentNote,
                  style: CinemaText.reason(context),
                ),
              ],
            ),
          ),
        if (told)
          Padding(
            padding: EdgeInsets.symmetric(horizontal: pageMargin(context)),
            child: Row(
              children: [
                const ExcludeSemantics(child: Icon(Icons.check_circle_outline)),
                const SizedBox(width: 8),
                Expanded(
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      strings.searchRecentCleared,
                      style: CinemaText.reason(context),
                    ),
                  ),
                ),
              ],
            ),
          ),
        SearchTrending(scope: scope),
        Padding(
          padding: EdgeInsets.fromLTRB(
            pageMargin(context),
            16,
            pageMargin(context),
            0,
          ),
          child: Text(hint, style: CinemaText.reason(context)),
        ),
      ],
    );
  }
}

class SearchNoResult extends StatelessWidget {
  const SearchNoResult({
    required this.scope,
    required this.message,
    required this.action,
    super.key,
  });

  final ProfileScope scope;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final browse = Navigation.of(scope).discoverTabs.isNotEmpty;
    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: EdgeInsets.only(
        top: 24,
        bottom: 24 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        Padding(
          padding: EdgeInsets.symmetric(horizontal: pageMargin(context)),
          child: Column(
            children: [
              ExcludeSemantics(
                child: Icon(
                  Icons.search_off,
                  size: 48,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 16),
              Semantics(
                liveRegion: true,
                child: Text(
                  message,
                  style: theme.textTheme.bodyLarge,
                  textAlign: TextAlign.center,
                ),
              ),
              if (action case final action?) ...[
                const SizedBox(height: 16),
                action,
              ],
            ],
          ),
        ),
        if (browse) ...[
          Padding(
            padding: EdgeInsets.fromLTRB(
              pageMargin(context),
              SectionSpacing.betweenSections,
              pageMargin(context),
              0,
            ),
            child: Semantics(
              header: true,
              child: Text(
                strings.searchTryHeading,
                style: CinemaText.railHeading(context),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(
              pageMargin(context),
              8,
              pageMargin(context),
              0,
            ),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: FilledButton.tonalIcon(
                icon: const Icon(Icons.explore_outlined),
                label: Text(strings.searchBrowseDiscover),
                onPressed: () =>
                    context.go(destinationLocation(AppDestination.discover)),
              ),
            ),
          ),
          SearchTrending(scope: scope),
        ],
      ],
    );
  }
}
