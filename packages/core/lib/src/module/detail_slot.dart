import 'package:flutter/widgets.dart';

import '../models/item_ref.dart';
import 'detail_slot_name.dart';
import 'detail_slot_scope.dart';

class DetailSlot extends StatelessWidget {
  const DetailSlot(
    this.name, {
    required this.item,
    this.parent,
    this.tmdbId,
    this.title,
    super.key,
  });

  final DetailSlotName name;

  final ItemRef item;

  final ItemRef? parent;

  final int? tmdbId;

  final String? title;

  @override
  Widget build(BuildContext context) =>
      DetailSlotScope.maybeOf(context)?.builder(context, this) ??
      const SizedBox.shrink();
}
