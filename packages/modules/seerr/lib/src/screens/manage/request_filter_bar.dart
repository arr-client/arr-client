library;

import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../adapters/request_query.dart';
import '../../l10n/generated/seerr_localizations.dart';
import '../empty_state.dart';
import '../seerr_source.dart';
import 'list_controllers.dart';

String requestFilterLabel(SeerrLocalizations strings, RequestFilter filter) =>
    switch (filter) {
      RequestFilter.all => strings.filterAll,
      RequestFilter.pending => strings.filterPending,
      RequestFilter.processing => strings.filterProcessing,
      RequestFilter.available => strings.filterAvailable,
      RequestFilter.failed => strings.filterFailed,
    };

IconData requestFilterIcon(RequestFilter filter) => switch (filter) {
  RequestFilter.all => Icons.list_alt,
  RequestFilter.pending => Icons.schedule,
  RequestFilter.processing => Icons.thumb_up_outlined,
  RequestFilter.available => Icons.check_circle_outline,
  RequestFilter.failed => Icons.error_outline,
};

ItemState? requestFilterTone(RequestFilter filter) => switch (filter) {
  RequestFilter.all => null,
  RequestFilter.pending => ItemState.needsAttention,
  RequestFilter.processing => ItemState.downloading,
  RequestFilter.available => ItemState.downloaded,
  RequestFilter.failed => ItemState.missing,
};

String requestsEmptyMessage(
  SeerrLocalizations strings,
  RequestQuery query, {
  required bool ownOnlyChoice,
}) {
  final kind = switch (query.kind) {
    RequestKind.all => 'all',
    RequestKind.movie => 'movie',
    RequestKind.series => 'series',
  };
  switch (query.filter) {
    case RequestFilter.pending:
      return strings.requestsNonePending(kind);
    case RequestFilter.processing:
      return strings.requestsNoneProcessing(kind);
    case RequestFilter.available:
      return strings.requestsNoneAvailable(kind);
    case RequestFilter.failed:
      return strings.requestsNoneFailed(kind);
    case RequestFilter.all:
      break;
  }
  if (query.kind != RequestKind.all) return strings.requestsNoneKind(kind);
  return ownOnlyChoice ? strings.requestsNoneMine : strings.requestsNone;
}

Widget requestsEmpty(
  BuildContext context,
  RequestQuery query, {
  required bool ownOnlyChoice,
  required bool isStale,
  required bool focused,
  required VoidCallback onDiscover,
  required VoidCallback onShowAll,
}) {
  final strings = SeerrLocalizations.of(context);
  final plain = requestsEmptyMessage(
    strings,
    query,
    ownOnlyChoice: ownOnlyChoice,
  );
  final narrowed =
      query.filter != RequestFilter.all || query.kind != RequestKind.all;
  if (narrowed) {
    final good = query.filter == RequestFilter.failed && !isStale;
    return EmptyState(
      icon: good ? Icons.check_circle_outline : Icons.filter_alt_off_outlined,
      message: plain,
      note: good ? strings.emptyAllClear : null,
      actions: [
        EmptyAction(
          icon: Icons.list_alt,
          label: strings.requestsShowAll,
          onPressed: onShowAll,
        ),
      ],
    );
  }
  final warm = !isStale && !focused;
  return EmptyState(
    icon: Icons.inbox_outlined,
    message: warm
        ? (ownOnlyChoice
              ? strings.requestsNoneMineWarm
              : strings.requestsNoneWarm)
        : plain,
    actions: [
      if (warm)
        EmptyAction(
          icon: Icons.explore_outlined,
          label: strings.emptyOpenDiscover,
          onPressed: onDiscover,
        ),
    ],
  );
}

String requestSortLabel(
  SeerrLocalizations strings,
  RequestSort sort,
  RequestOrder order,
) => switch ((sort, order)) {
  (RequestSort.added, RequestOrder.newest) => strings.sortAddedNewest,
  (RequestSort.added, RequestOrder.oldest) => strings.sortAddedOldest,
  (RequestSort.modified, RequestOrder.newest) => strings.sortChangedNewest,
  (RequestSort.modified, RequestOrder.oldest) => strings.sortChangedOldest,
};

class RequestFilterBar extends ConsumerWidget {
  const RequestFilterBar({required this.source, super.key});

  final SeerrSource source;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = SeerrLocalizations.of(context);
    final view = ref.watch(requestViewProvider(source.instanceId));
    final user = view.user;
    if (user == null) return const SizedBox.shrink();
    final query = view.choices.resolve(user);
    final seesEveryone = user.permissions.contains(
      ServicePermission.viewRequests,
    );
    final controller = ref.read(
      requestViewProvider(source.instanceId).notifier,
    );
    final narrows = source.requests.narrowsByType;
    final ordersBothWays = source.requests.ordersBothWays;
    final orders = [
      for (final sort in RequestSort.values)
        for (final order in RequestOrder.values)
          if (ordersBothWays || order == RequestOrder.newest) (sort, order),
    ];
    final sortNow = requestSortLabel(strings, query.sort, query.order);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!seesEveryone)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Text(strings.requestsOwnOnly),
          ),
        FilterGroup(
          label: strings.filterStateGroup,
          children: [
            for (final filter in RequestFilter.values)
              FilterChoice(
                label: requestFilterLabel(strings, filter),
                icon: requestFilterIcon(filter),
                state: requestFilterTone(filter),
                selected: query.filter == filter,
                onSelected: () {
                  if (query.filter != filter) {
                    controller.choose(view.choices.copyWith(filter: filter));
                  }
                },
              ),
          ],
        ),
        FilterGroup(
          label: null,
          children: [
            if (narrows)
              _Named(
                label: strings.filterKindGroup,
                children: [
                  FilterChoice(
                    label: strings.filterMovies,
                    icon: Icons.movie_outlined,
                    selected: query.kind == RequestKind.movie,
                    onSelected: () => controller.choose(
                      view.choices.copyWith(
                        kind: query.kind == RequestKind.movie
                            ? RequestKind.all
                            : RequestKind.movie,
                      ),
                    ),
                  ),
                  FilterChoice(
                    label: strings.filterSeries,
                    icon: Icons.tv,
                    selected: query.kind == RequestKind.series,
                    onSelected: () => controller.choose(
                      view.choices.copyWith(
                        kind: query.kind == RequestKind.series
                            ? RequestKind.all
                            : RequestKind.series,
                      ),
                    ),
                  ),
                ],
              ),
            if (seesEveryone)
              _Named(
                label: strings.filterOwnerGroup,
                children: [
                  FilterChoice(
                    label: strings.filterEveryone,
                    icon: Icons.groups_outlined,
                    selected: query.owner == RequestOwner.everyone,
                    onSelected: () => controller.choose(
                      view.choices.copyWith(owner: RequestOwner.everyone),
                    ),
                  ),
                  FilterChoice(
                    label: strings.filterMine,
                    icon: Icons.person_outline,
                    selected: query.owner == RequestOwner.mine,
                    onSelected: () => controller.choose(
                      view.choices.copyWith(owner: RequestOwner.mine),
                    ),
                  ),
                ],
              ),
            PopupMenuButton<(RequestSort, RequestOrder)>(
              tooltip: strings.sortButton(sortNow),
              onSelected: (value) => controller.choose(
                view.choices.copyWith(sort: value.$1, order: value.$2),
              ),
              itemBuilder: (context) => [
                for (final (sort, order) in orders)
                  CheckedPopupMenuItem(
                    value: (sort, order),
                    checked: sort == query.sort && order == query.order,
                    child: Text(requestSortLabel(strings, sort, order)),
                  ),
              ],
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.sort),
                      const SizedBox(width: 8),
                      Flexible(
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: MediaQuery.sizeOf(context).width - 96,
                          ),
                          child: Text(strings.sortButton(sortNow)),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

const _margins = 32.0;

const _chipPadding = 8.0;

class _Named extends StatelessWidget {
  const _Named({required this.label, required this.children});

  final String label;

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: label,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final child in children)
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 8),
            child: child,
          ),
      ],
    ),
  );
}

class FilterGroup extends StatelessWidget {
  const FilterGroup({required this.label, required this.children, super.key});

  final String? label;

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Semantics(
    container: label != null,
    label: label,
    child: SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Row(
        children: [
          for (final child in children)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: child,
            ),
        ],
      ),
    ),
  );
}

class FilterChoice extends StatelessWidget {
  const FilterChoice({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onSelected,
    this.state,
    super.key,
  });

  final String label;

  final IconData icon;

  final bool selected;

  final VoidCallback onSelected;

  final ItemState? state;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tone = switch (state) {
      final ItemState state => ItemStateColors.ofContext(context).of(state),
      null => null,
    };
    final onSelectedColor = selected && tone != null ? tone.onContainer : null;
    final scaler = MediaQuery.textScalerOf(context);
    final labelSpace = lerpDouble(
      8,
      4,
      (scaler.scale(14) / 14 - 1).clamp(0, 1).toDouble(),
    )!;
    final painter = TextPainter(
      text: TextSpan(text: ' ', style: theme.textTheme.labelLarge),
      textDirection: Directionality.of(context),
      textScaler: scaler,
    )..layout();
    final line = painter.height;
    painter.dispose();
    final width = MediaQuery.sizeOf(context).width - _margins;
    final room = width - 2 * (_chipPadding + labelSpace) - line;
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: width),
      child: ChoiceChip(
        avatar: Icon(
          icon,
          color:
              onSelectedColor ??
              tone?.accent ??
              theme.colorScheme.onSurfaceVariant,
        ),
        avatarBoxConstraints: BoxConstraints.tightFor(
          width: line,
          height: line,
        ),
        padding: const EdgeInsets.all(_chipPadding),
        labelPadding: EdgeInsets.symmetric(horizontal: labelSpace),
        label: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: math.max(0, room)),
          child: Builder(
            builder: (context) => DefaultTextStyle(
              style: DefaultTextStyle.of(context).style,
              child: Text(label, style: TextStyle(color: onSelectedColor)),
            ),
          ),
        ),
        showCheckmark: false,
        selected: selected,
        selectedColor: tone?.container,
        side: BorderSide(
          color: tone?.accent ?? theme.colorScheme.outline,
          width: selected ? 3 : 1,
        ),
        onSelected: (_) => onSelected(),
      ),
    );
  }
}
