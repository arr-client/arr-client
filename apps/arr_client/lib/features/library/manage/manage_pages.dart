library;

import 'package:core/core.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/navigation/instance_route.dart';
import '../../../app/navigation/locations.dart';
import '../../../src/l10n/generated/app_localizations.dart';
import 'delete_dialog.dart';
import 'edit_sheet.dart';

GoRoute editItemRoute() => GoRoute(
  path: '/instances/:instanceId/${InstanceFlow.edit.name}',
  pageBuilder: (context, state) => _SheetPage(
    key: state.pageKey,
    child: _item(
      state,
      (instance, library, item) =>
          EditSheet(instance: instance, library: library, item: item),
    ),
  ),
);

GoRoute deleteItemRoute() => GoRoute(
  path: '/instances/:instanceId/${InstanceFlow.delete.name}',
  pageBuilder: (context, state) => _DialogPage(
    key: state.pageKey,
    child: _item(
      state,
      (instance, library, item) =>
          DeleteDialog(instance: instance, library: library, item: item),
      also: (library, kind) => switch (library.itemKind) {
        MediaKind.artist => kind == MediaKind.album,
        MediaKind.author => kind == MediaKind.book,
        _ => false,
      },
    ),
  ),
);

Widget _item(
  GoRouterState state,
  Widget Function(ActiveInstance, LibraryProvider, ItemRef) builder, {
  bool Function(LibraryProvider library, MediaKind kind)? also,
}) {
  final instanceId = state.pathParameters['instanceId'] ?? '';
  return InstanceRoute(
    instanceId: instanceId,
    builder: (context, active) {
      final item = itemQueryRef(instanceId, state.uri.queryParameters);
      final library = active.capability(CapabilityKind.library);
      if (item != null &&
          library != null &&
          (library.itemKind == item.kind ||
              (also?.call(library, item.kind) ?? false))) {
        return KeyedSubtree(
          key: ValueKey(item),
          child: builder(active, library, item),
        );
      }
      final strings = AppLocalizations.of(context);
      return AlertDialog(
        scrollable: true,
        content: Text(item == null ? strings.pageUnknown : strings.notOffered),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(MaterialLocalizations.of(context).closeButtonLabel),
          ),
        ],
      );
    },
  );
}

Color _dimming(BuildContext context) =>
    Theme.of(context).colorScheme.scrim.withAlpha(82);

class _SheetPage extends Page<void> {
  const _SheetPage({required this.child, super.key});

  final Widget child;

  @override
  Route<void> createRoute(BuildContext context) => ModalBottomSheetRoute<void>(
    settings: this,
    isScrollControlled: true,
    useSafeArea: true,
    enableDrag: false,
    barrierLabel: MaterialLocalizations.of(context).scrimLabel,
    modalBarrierColor: _dimming(context),
    builder: (context) => child,
  );
}

class _DialogPage extends Page<bool> {
  const _DialogPage({required this.child, super.key});

  final Widget child;

  @override
  Route<bool> createRoute(BuildContext context) => DialogRoute<bool>(
    context: context,
    settings: this,
    barrierColor: _dimming(context),
    builder: (context) => child,
  );
}
