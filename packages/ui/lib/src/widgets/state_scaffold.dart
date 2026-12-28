import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/generated/ui_localizations.dart';
import 'auto_retry.dart';
import 'failure_message.dart';
import 'item_gone_view.dart';
import 'quiet_stale_notice.dart';
import 'skeleton.dart';
import 'stale_notice.dart';
import 'state_message.dart';
import 'view_state.dart';

class StateScaffold<T> extends StatelessWidget {
  const StateScaffold({
    required this.state,
    required this.builder,
    required this.onRetry,
    this.isEmpty,
    this.emptyMessage,
    this.emptyBuilder,
    this.itemId,
    this.onGone,
    this.quietStale = false,
    this.quietHeadingOf,
    this.quietRereadBar = true,
    this.skeleton,
    super.key,
  }) : assert(onGone == null || itemId != null);

  final WidgetBuilder? skeleton;

  final bool quietStale;

  final bool quietRereadBar;

  final String Function(BuildContext context, ServiceFailure failure)?
  quietHeadingOf;

  final ViewState<T> state;

  final Widget Function(BuildContext context, T value, {required bool isStale})
  builder;

  final VoidCallback onRetry;

  final bool Function(T value)? isEmpty;

  final String? emptyMessage;

  final Widget Function(BuildContext context, T value, {required bool isStale})?
  emptyBuilder;

  final Object? itemId;

  final VoidCallback? onGone;

  @override
  Widget build(BuildContext context) {
    return switch (state) {
      ViewLoading() =>
        skeleton != null
            ? LoadingSkeleton(child: skeleton!(context))
            : Center(
                child: CircularProgressIndicator(
                  semanticsLabel: UiLocalizations.of(context).loading,
                ),
              ),
      ViewError(failure: NotFound()) ||
      ViewData(
        staleness: Staleness(failure: NotFound()),
      ) when itemId != null => ItemGoneView(itemId: itemId, onGone: onGone),
      ViewError(:final failure) => AutoRetry(
        failure: failure,
        onRetry: onRetry,
        child: StateMessage(
          icon: Icons.error_outline,
          message: failureMessage(context, failure),
          announce: true,
          action: FilledButton(
            onPressed: onRetry,
            child: Text(UiLocalizations.of(context).retry),
          ),
        ),
      ),
      ViewData(:final value, :final staleness) => _data(
        context,
        value,
        staleness,
      ),
    };
  }

  Widget _data(BuildContext context, T value, Staleness? staleness) {
    final content = (isEmpty?.call(value) ?? false)
        ? (emptyBuilder?.call(context, value, isStale: staleness != null) ??
              StateMessage(
                icon: Icons.inbox_outlined,
                message:
                    emptyMessage ?? UiLocalizations.of(context).nothingToShow,
              ))
        : builder(context, value, isStale: staleness != null);
    return LayoutBuilder(
      builder: (context, constraints) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: constraints.maxHeight / 2),
            child: staleness == null
                ? const SizedBox.shrink()
                : SingleChildScrollView(
                    primary: false,
                    child: quietStale
                        ? QuietStaleNotice(
                            staleness: staleness,
                            onRetry: onRetry,
                            actionsOff: true,
                            padded: true,
                            headingOf: quietHeadingOf,
                            rereadBar: quietRereadBar,
                          )
                        : StaleNotice(staleness: staleness, onRetry: onRetry),
                  ),
          ),
          Expanded(child: content),
        ],
      ),
    );
  }
}
