library;

import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/navigation/locations.dart';
import '../../src/l10n/generated/app_localizations.dart';

class DiscoverSearchRow extends StatelessWidget {
  const DiscoverSearchRow({super.key});

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final cinema = CinemaColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        PosterRail.margin,
        8,
        PosterRail.margin,
        0,
      ),
      child: Semantics(
        container: true,
        button: true,
        label: strings.discoverSearchLabel,
        excludeSemantics: true,
        onTap: () => unawaited(context.push<void>(searchLocation)),
        child: Material(
          color: cinema.raised,
          borderRadius: BorderRadius.circular(12),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => unawaited(context.push<void>(searchLocation)),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    Icon(Icons.search, color: cinema.textMuted),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        strings.discoverSearchLabel,
                        style: CinemaText.reason(context),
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
}
