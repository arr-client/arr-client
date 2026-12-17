import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import 'active_downloads_section.dart';
import 'areas_section.dart';
import 'attention_band.dart';
import 'dashboard/client_board_poll.dart';
import 'disk_space_section.dart';
import 'downloaded_today_section.dart';
import 'health_section.dart';
import 'home_freshness.dart';
import 'recently_added_section.dart';
import 'refresh_home.dart';
import 'requests_data.dart';
import 'requests_section.dart';
import 'services_section.dart';
import 'upcoming_section.dart';

class HomeOverview extends ConsumerWidget {
  const HomeOverview({required this.instances, super.key});

  final List<Instance> instances;

  @override
  Widget build(BuildContext context, WidgetRef ref) => LayoutBuilder(
    builder: (context, constraints) => ListTileTheme.merge(
      contentPadding: EdgeInsets.symmetric(
        horizontal: screenMargin(constraints.maxWidth),
      ),
      child: HomeFreshness(
        child: ClientBoardsPoll(
          child: Builder(
            builder: (pollContext) => RefreshIndicator(
              onRefresh: () async {
                await refreshHome(ref);
                if (pollContext.mounted) VisiblePoller.restart(pollContext);
              },
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverSafeArea(
                    top: false,
                    sliver: SliverMainAxisGroup(
                      slivers: [
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: EdgeInsets.fromLTRB(
                              screenMargin(constraints.maxWidth),
                              8,
                              screenMargin(constraints.maxWidth),
                              0,
                            ),
                            child: AttentionBand(instances: instances),
                          ),
                        ),
                        const UpcomingSection(),
                        const DownloadedTodaySection(),
                        const RecentlyAddedSection(),
                        const ActiveDownloadsSection(),
                        const HealthSection(),
                        const DiskSpaceSection(),
                        const RequestsSection(which: HomeRequests.pending),
                        const RequestsSection(which: HomeRequests.own),
                        ServicesSection(instances: instances),
                        const AreasSection(),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
