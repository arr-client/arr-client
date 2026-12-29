library;

import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';

const calendarNavStackedFrom = 1.3;

class CalendarNav extends StatelessWidget {
  const CalendarNav({
    required this.heading,
    required this.previousTooltip,
    required this.nextTooltip,
    required this.onPrevious,
    required this.onToday,
    required this.onNext,
    super.key,
  });

  final String heading;
  final String previousTooltip;
  final String nextTooltip;
  final VoidCallback onPrevious;
  final VoidCallback onToday;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final stacked = scale > calendarNavStackedFrom;
    final title = Semantics(liveRegion: true, child: SectionHeading(heading));
    final buttons = [
      IconButton(
        icon: const Icon(Icons.chevron_left),
        tooltip: previousTooltip,
        onPressed: onPrevious,
      ),
      if (stacked) const Spacer(),
      IconButton(
        icon: const Icon(Icons.today_outlined),
        tooltip: strings.calendarGoToToday,
        onPressed: onToday,
      ),
      IconButton(
        icon: const Icon(Icons.chevron_right),
        tooltip: nextTooltip,
        onPressed: onNext,
      ),
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: stacked
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: pageMargin(context) - 4,
                    vertical: 4,
                  ),
                  child: title,
                ),
                Row(children: buttons),
              ],
            )
          : Row(
              children: [
                buttons[0],
                Expanded(child: Center(child: title)),
                buttons[1],
                buttons[2],
              ],
            ),
    );
  }
}
