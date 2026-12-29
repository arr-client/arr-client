library;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import 'wanted_tile.dart';

enum WantedQuickChoice { search, monitor, select }

Future<WantedQuickChoice?> showWantedQuick(
  BuildContext context, {
  required LibraryItem item,
  required bool canSearch,
  required bool canMonitor,
}) => showModalBottomSheet<WantedQuickChoice>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  builder: (context) =>
      _WantedQuick(item: item, canSearch: canSearch, canMonitor: canMonitor),
);

class _WantedQuick extends StatelessWidget {
  const _WantedQuick({
    required this.item,
    required this.canSearch,
    required this.canMonitor,
  });

  final LibraryItem item;
  final bool canSearch;
  final bool canMonitor;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final name = wantedItemName(context, strings, item);
    final margin = pageMargin(context);
    final monitored = item.monitored;
    return SafeArea(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: EdgeInsetsDirectional.fromSTEB(margin, 0, margin, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 4,
                children: [SectionHeading(name), ItemStateLine(item.state)],
              ),
            ),
            if (canSearch)
              ListTile(
                minTileHeight: 48,
                leading: const Icon(Icons.search),
                title: Text(strings.wantedLookForItem(name)),
                onTap: () => Navigator.pop(context, WantedQuickChoice.search),
              ),
            if (canMonitor)
              ListTile(
                minTileHeight: 48,
                leading: Icon(
                  monitored ? Icons.bookmark_border : Icons.bookmark,
                ),
                title: Text(
                  monitored
                      ? strings.wantedUnmonitorItem(name)
                      : strings.wantedMonitorItem(name),
                ),
                onTap: () => Navigator.pop(context, WantedQuickChoice.monitor),
              ),
            if (canSearch)
              ListTile(
                minTileHeight: 48,
                leading: const Icon(Icons.check_circle_outline),
                title: Text(strings.wantedSelect),
                onTap: () => Navigator.pop(context, WantedQuickChoice.select),
              ),
          ],
        ),
      ),
    );
  }
}
