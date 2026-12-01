/// The lists of the destinations beside what they open, on a wide screen.
library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import '../providers.dart';
import 'destinations.dart';
import 'shell.dart';

/// Which item of which instance a detail pane shows.
typedef PaneId = ({String instanceId, Object item});

/// The list of [destination] with the detail of what it opens beside it.
///
/// The detail closes when its instance leaves the active profile, when the
/// destination is chosen again and when [visit] changes, as the app was then
/// asked to show the list.
class DestinationPanes extends ConsumerWidget {
  const DestinationPanes({
    required this.destination,
    required this.list,
    this.visit,
    super.key,
  });

  final AppDestination destination;
  final Widget list;
  final String? visit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scope = ref.watch(scopeProvider);
    return ListDetailLayout(
      // While switching profile it is not yet known what stays.
      keeps: (id) =>
          scope == null || scope.instance((id as PaneId).instanceId) != null,
      resetOn: (ref.watch(reselectedProvider(destination)), visit),
      placeholder: StateMessage(
        icon: Icons.info_outline,
        message: AppLocalizations.of(context).paneEmpty,
      ),
      list: list,
    );
  }
}

/// Opens the screen at [location], of [id]: beside the list where [panes] has
/// room for it, and otherwise as a page.
void openFromList(
  BuildContext context,
  ListDetail? panes, {
  required PaneId id,
  required String location,
}) {
  final shown =
      panes?.show(
        PaneItem(id: id, builder: (context) => _screenAt(context, location)),
      ) ??
      false;
  if (!shown) unawaited(context.push<void>(location));
}

/// What the app's route for [location] builds, so that a pane shows exactly
/// what the page would.
Widget _screenAt(BuildContext context, String location) {
  final configuration = GoRouter.of(context).configuration;
  final matches = configuration.findMatch(Uri.parse(location));
  final match = matches.last;
  return match.route.builder!(
    context,
    // No route of the app carries metadata.
    match.buildState(configuration, matches, metadata: const {}),
  );
}
