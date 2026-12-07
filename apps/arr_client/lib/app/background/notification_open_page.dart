import 'package:core/core.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/search/add/open_item.dart';
import '../navigation/destinations.dart';
import '../navigation/locations.dart';
import '../screens/message_page.dart';
import 'notification_target.dart';

class NotificationOpenPage extends StatefulWidget {
  const NotificationOpenPage({
    required this.instance,
    required this.place,
    required this.scope,
    this.item,
    this.queueId,
    super.key,
  });

  final ActiveInstance instance;
  final NotificationPlace place;

  final ProfileScope? scope;

  final ItemRef? item;

  final int? queueId;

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
    final screen = switch (place) {
      NotificationPlace.item => switch (widget.item) {
        final item? => itemLocation(instance, item, ''),
        null => null,
      },
      NotificationPlace.queue => switch (widget.queueId) {
        final queueId? => queueEntryLocation(instance.instance.id, queueId),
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
          : serviceLocation(instance.instance.id),
    );
  }

  @override
  Widget build(BuildContext context) => const LoadingPage();
}
