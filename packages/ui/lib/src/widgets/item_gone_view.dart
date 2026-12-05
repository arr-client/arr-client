import 'package:material_ui/material_ui.dart';

import '../l10n/generated/ui_localizations.dart';
import 'state_message.dart';

class ItemGoneView extends StatefulWidget {
  ItemGoneView({this.itemId, this.onGone})
    : assert(onGone == null || itemId != null),
      super(key: ValueKey<Object?>(itemId));

  final Object? itemId;

  final VoidCallback? onGone;

  @override
  State<ItemGoneView> createState() => _ItemGoneViewState();
}

class _ItemGoneViewState extends State<ItemGoneView> {
  @override
  void initState() {
    super.initState();
    final onGone = widget.onGone;
    if (onGone != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => onGone());
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = UiLocalizations.of(context);
    final canPop = ModalRoute.of(context)?.canPop ?? false;
    return StateMessage(
      icon: Icons.delete_outline,
      message: l10n.itemGone,
      announce: true,
      action: canPop
          ? FilledButton(
              onPressed: () => Navigator.maybePop(context),
              child: Text(l10n.goBack),
            )
          : null,
    );
  }
}
