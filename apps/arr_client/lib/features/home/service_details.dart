library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import '../calendar/calendar_data.dart';
import '../calendar/today.dart';
import 'home_data.dart';
import 'service_browse_logic.dart';
import 'service_library_shelf.dart';

class ServiceDetails extends ConsumerStatefulWidget {
  const ServiceDetails({
    required this.instanceId,
    required this.slivers,
    super.key,
  });

  final String instanceId;

  final List<Widget> slivers;

  @override
  ConsumerState<ServiceDetails> createState() => _ServiceDetailsState();
}

class _ServiceDetailsState extends ConsumerState<ServiceDetails> {
  var _open = false;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final cinema = CinemaColors.of(context);
    final today = ref.watch(todayProvider);
    final id = widget.instanceId;
    final failed =
        anyFailed(
          ref
              .watch(calendarEventsProvider(upcomingRange(today)))
              ?.where((answer) => answer.instanceId == id)
              .toList(),
        ) ||
        anyFailed(
          ref
              .watch(recentlyAddedProvider)
              ?.where((answer) => answer.instanceId == id)
              .toList(),
        ) ||
        anyFailed(ref.watch(libraryShelfProvider(id)));
    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: SectionSpacing.betweenSections),
            child: Semantics(
              container: true,
              expanded: _open,
              child: ListTile(
                key: const ValueKey('service-details'),
                contentPadding: EdgeInsetsDirectional.symmetric(
                  horizontal: pageMargin(context),
                ),
                minTileHeight: 48,
                title: Semantics(
                  header: true,
                  child: Text(
                    strings.serviceDetailsTitle,
                    style: CinemaText.railHeading(context),
                  ),
                ),
                subtitle: failed
                    ? Semantics(
                        liveRegion: true,
                        child: Text(
                          strings.serviceDetailsFailed,
                          style: CinemaText.reason(context),
                        ),
                      )
                    : null,
                trailing: ExcludeSemantics(
                  child: Icon(
                    _open ? Icons.expand_less : Icons.expand_more,
                    color: cinema.textDim,
                  ),
                ),
                onTap: () => setState(() => _open = !_open),
              ),
            ),
          ),
        ),
        if (_open) ...widget.slivers,
      ],
    );
  }
}
