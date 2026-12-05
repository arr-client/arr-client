import 'package:material_ui/material_ui.dart';

import '../l10n/generated/ui_localizations.dart';

class NewMarker extends StatelessWidget {
  const NewMarker({this.count, super.key});

  final int? count;

  static String spoken(UiLocalizations strings, int? count) =>
      count == null ? strings.newEpisode : strings.newEpisodes(count);

  @override
  Widget build(BuildContext context) {
    final strings = UiLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final count = this.count;
    final scaler = MediaQuery.textScalerOf(context);
    return Semantics(
      container: true,
      label: spoken(strings, count),
      child: ExcludeSemantics(
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: colors.tertiaryContainer,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            child: DefaultTextStyle.merge(
              style: TextStyle(color: colors.onTertiaryContainer),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.fiber_new,
                    size: scaler.scale(16),
                    color: colors.onTertiaryContainer,
                  ),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      count == null
                          ? strings.newBadge
                          : strings.newBadgeCount(count),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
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
