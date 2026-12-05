import 'package:flutter/widgets.dart';

import '../models/item_ref.dart';
import 'detail_slot.dart';

class DetailSlotScope extends InheritedWidget {
  const DetailSlotScope({
    required this.builder,
    required super.child,
    this.onRefresh,
    super.key,
  });

  final Widget Function(BuildContext context, DetailSlot slot) builder;

  final void Function(ItemRef item)? onRefresh;

  static void refresh(BuildContext context, ItemRef item) => context
      .getInheritedWidgetOfExactType<DetailSlotScope>()
      ?.onRefresh
      ?.call(item);

  static DetailSlotScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<DetailSlotScope>();

  @override
  bool updateShouldNotify(DetailSlotScope oldWidget) =>
      builder != oldWidget.builder;
}
