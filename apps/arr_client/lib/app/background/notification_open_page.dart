import 'package:core/core.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/search/add/open_item.dart';
import '../navigation/destinations.dart';
import '../navigation/locations.dart';
import '../screens/message_page.dart';
import 'notification_target.dart';

/// Goes on to the screen a tapped notification is about. It is shown only for
/// an instance in use, so that one removed, disabled or of another profile is
/// explained first.
class NotificationOpenPage extends StatefulWidget {
  const NotificationOpenPage({
    required this.instance,
    required this.place,
    required this.scope,
    this.item,
    super.key,
  });

  final ActiveInstance instance;
  final NotificationPlace place;

  /// The active profile's instances.
  final ProfileScope? scope;

  /// Which item [NotificationPlace.item] means.
  final ItemRef? item;

  @override
  State<NotificationOpenPage> createState() => _NotificationOpenPageState();
}

class _NotificationOpenPageState extends State<NotificationOpenPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _goOn());
  }

  void _goOn() {
    if (!mounted) return;
    final instance = widget.instance;
    var place = widget.place;
    if (place == NotificationPlace.overview) {
      place = instance.capability(CapabilityKind.request) != null
          ? NotificationPlace.requests
          : NotificationPlace.history;
    }
    // The item's screen and the requests are the module's, and take the place
    // of this page, so that back returns to what was open.
    final screen = switch (place) {
      NotificationPlace.item => switch (widget.item) {
        final item? => itemLocation(instance, item, ''),
        null => null,
      },
      NotificationPlace.requests =>
        instance.capability(CapabilityKind.request)?.requestsRoute().location,
      _ => null,
    };
    if (screen != null) {
      context.pushReplacement(screen);
      return;
    }
    // The others are destinations of the app, over all instances.
    final tabs = Navigation.of(widget.scope).activityTabs;
    final tab = switch (place) {
      NotificationPlace.queue => ActivityTab.queue,
      NotificationPlace.history ||
      NotificationPlace.item => ActivityTab.history,
      _ => null,
    };
    context.go(
      tab != null && tabs.contains(tab)
          ? activityLocation(tab.name)
          : destinationLocation(AppDestination.home),
    );
  }

  @override
  Widget build(BuildContext context) => const LoadingPage();
}
