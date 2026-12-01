import 'package:flutter/widgets.dart';

import '../models/item_ref.dart';
import 'detail_slot.dart';

/// Placed by the app above module screens to fill their [DetailSlot]s.
class DetailSlotScope extends InheritedWidget {
  /// Creates a [DetailSlotScope].
  const DetailSlotScope({
    required this.builder,
    required super.child,
    this.onRefresh,
    super.key,
  });

  /// Builds the content of a slot; an empty box when there is nothing to show.
  final Widget Function(BuildContext context, DetailSlot slot) builder;

  /// Told when the user asks the screen of an item to read again.
  final void Function(ItemRef item)? onRefresh;

  /// Has the slots of [item] read again. A detail screen calls this from its
  /// own refresh, with the item it gives its slots; [context] is the screen's.
  static void refresh(BuildContext context, ItemRef item) => context
      .getInheritedWidgetOfExactType<DetailSlotScope>()
      ?.onRefresh
      ?.call(item);

  /// The nearest scope, if any.
  static DetailSlotScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<DetailSlotScope>();

  @override
  bool updateShouldNotify(DetailSlotScope oldWidget) =>
      builder != oldWidget.builder;
}
