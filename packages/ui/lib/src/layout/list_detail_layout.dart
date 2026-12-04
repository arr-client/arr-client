/// A list with the detail of one of its items beside it, where there is room.
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../widgets/screen_messages.dart';
import 'shell_current.dart';

/// The least width, at the normal text size, at which list and detail are
/// side by side. It is what a window of 600 dp leaves beside the rail.
const listDetailMinWidth = 520.0;

const _minListWidth = 240.0;
const _maxListWidth = 480.0;
const _dividerWidth = 1.0;

/// What a detail pane shows.
class PaneItem {
  /// Creates a [PaneItem].
  const PaneItem({required this.id, required this.builder});

  /// Which item it is. Compared with `==`: another one starts the pane over.
  final Object id;

  /// Builds the screen of the item.
  final WidgetBuilder builder;
}

/// What the list of a [ListDetailLayout] can ask of it.
class ListDetail {
  const ListDetail._(this._state, this.shown, {required this.isSplit});

  final _ListDetailLayoutState _state;

  /// The id of the item whose detail is beside the list; null if none is.
  final Object? shown;

  /// Whether a detail is beside the list, which then has only part of the
  /// width.
  final bool isSplit;

  /// Shows [item] beside the list. False where there is no room for that, and
  /// the caller opens its screen instead.
  bool show(PaneItem item) => _state._show(item);

  /// The layout whose list [context] is in; null outside one.
  static ListDetail? of(BuildContext context) =>
      switch (context.dependOnInheritedWidgetOfExactType<_ListScope>()) {
        final scope? => ListDetail._(
          scope.state,
          scope.shown,
          isSplit: scope.isSplit,
        ),
        null => null,
      };
}

/// Keeps the system handing back to the app while a detail is open in front.
///
/// Whichever navigator changed last says whether the app handles the next back,
/// and none of the others knows of a detail inside a [ListDetailLayout]: a page
/// closing above one would leave the next back to leave the app. So this goes
/// above the app's navigator.
class ListDetailBackScope extends StatefulWidget {
  /// Creates a [ListDetailBackScope].
  const ListDetailBackScope({required this.child, super.key});

  /// The app's navigator.
  final Widget child;

  @override
  State<ListDetailBackScope> createState() => _ListDetailBackScopeState();
}

class _ListDetailBackScopeState extends State<ListDetailBackScope> {
  /// The layouts with a detail open in the destination shown.
  final _open = <Object>{};

  @override
  Widget build(BuildContext context) => _BackScope(
    open: _open,
    child: NotificationListener<NavigationNotification>(
      onNotification: (notification) {
        if (notification.canHandlePop || _open.isEmpty) return false;
        const NavigationNotification(canHandlePop: true).dispatch(context);
        return true;
      },
      child: widget.child,
    ),
  );
}

class _BackScope extends InheritedWidget {
  const _BackScope({required this.open, required super.child});

  final Set<Object> open;

  @override
  bool updateShouldNotify(_BackScope oldWidget) => false;
}

/// From [listDetailMinWidth] on, [list] and beside it the detail of the item
/// it has asked for with [ListDetail.show]; [placeholder] while it has asked
/// for none. Narrower there is only the list, or, for an item that was beside
/// it before the width changed, only the detail. Both keep their state when
/// the width changes.
///
/// The detail is on a navigator of its own: its app bar and the system's back
/// close it. Pages it opens are the app's, above everything.
class ListDetailLayout extends StatefulWidget {
  /// Creates a [ListDetailLayout].
  const ListDetailLayout({
    required this.list,
    required this.placeholder,
    this.keeps,
    this.resetOn,
    super.key,
  });

  /// The list. A back handler of its own is a [ListBack].
  final Widget list;

  /// What stands beside the list while nothing is chosen.
  final Widget placeholder;

  /// Whether the item with this id can still be shown; asked when the layout
  /// is rebuilt by what is above it.
  final bool Function(Object id)? keeps;

  /// A change closes the detail.
  final Object? resetOn;

  @override
  State<ListDetailLayout> createState() => _ListDetailLayoutState();
}

class _ListDetailLayoutState extends State<ListDetailLayout> {
  final _navigator = GlobalKey<NavigatorState>();

  PaneItem? _item;

  /// Whether list and detail are side by side, as last laid out.
  var _split = false;

  /// The parts of the list that take the next back themselves.
  final _holds = <Object>{};

  /// Whether this is in the destination shown, as last seen with nothing
  /// covering it: what covers it also stops its tickers.
  var _shownDestination = true;

  /// Whether a detail was open there when last built.
  var _handled = false;

  Set<Object>? _open;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _open = context.getInheritedWidgetOfExactType<_BackScope>()?.open;
  }

  @override
  void dispose() {
    _open?.remove(this);
    super.dispose();
  }

  @override
  void didUpdateWidget(ListDetailLayout oldWidget) {
    super.didUpdateWidget(oldWidget);
    final item = _item;
    if (item == null) return;
    if (widget.resetOn != oldWidget.resetOn ||
        !(widget.keeps?.call(item.id) ?? true)) {
      _item = null;
      _leftDetail(afterFrame: true);
    }
  }

  bool _show(PaneItem item) {
    if (!_split) return false;
    if (_item?.id != item.id) _leftDetail();
    setState(() => _item = item);
    return true;
  }

  void _removed(Page<Object?> page) {
    final item = _item;
    if (item != null && page.key == ValueKey(item.id)) {
      _leftDetail();
      setState(() => _item = null);
    }
  }

  /// What the detail said goes with it: a detail is not a route, so
  /// `ScreenMessages` is not told of it by the router.
  void _leftDetail({bool afterFrame = false}) {
    void clear() {
      if (!mounted) return;
      final messenger = ScaffoldMessenger.maybeOf(context);
      if (messenger != null) clearScreenMessages(messenger);
    }

    if (afterFrame) {
      // Changing the messenger is not allowed while building.
      WidgetsBinding.instance.addPostFrameCallback((_) => clear());
    } else {
      clear();
    }
  }

  /// Notes for [ListDetailBackScope] whether a back is to be handled here, and
  /// says so to the system when that starts: on opening, and on coming back to
  /// the destination.
  void _tellSystem(bool handles) {
    if (handles) {
      _open?.add(this);
    } else {
      _open?.remove(this);
    }
    if (handles && !_handled) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _handled) {
          const NavigationNotification(canHandlePop: true).dispatch(context);
        }
      });
    }
    _handled = handles;
  }

  @override
  Widget build(BuildContext context) {
    final item = _item;
    final uncovered =
        ShellCurrent.of(context) && (ModalRoute.isCurrentOf(context) ?? true);
    final ticking = TickerMode.valuesOf(context).enabled;
    if (uncovered) _shownDestination = ticking;
    _tellSystem(item != null && _shownDestination);
    // Whether the detail is seen: nothing covers it and it is on screen.
    final current = uncovered && ticking;
    return PopScope(
      canPop: item == null,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop || _item == null || _holds.isNotEmpty) return;
        unawaited(_navigator.currentState?.maybePop());
      },
      child: LayoutBuilder(
        builder: (context, constraints) =>
            _panes(context, constraints.maxWidth, current: current),
      ),
    );
  }

  Widget _panes(BuildContext context, double width, {required bool current}) {
    final item = _item;
    // Larger text needs more room before two panes can be read.
    final scale = (MediaQuery.textScalerOf(context).scale(14) / 14).clamp(
      1.0,
      1.5,
    );
    _split = width >= listDetailMinWidth * scale;
    final listWidth = _split
        ? (width * 0.4).clamp(_minListWidth, _maxListWidth)
        : width;
    final listHidden = !_split && item != null;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return Stack(
      children: [
        PositionedDirectional(
          key: const ValueKey('list'),
          top: 0,
          bottom: 0,
          start: 0,
          width: listWidth,
          child: _Pane(
            hidden: listHidden,
            removeLeft: _split && rtl,
            removeRight: _split && !rtl,
            child: _ListScope(
              state: this,
              isSplit: _split,
              shown: _split ? item?.id : null,
              hidden: listHidden,
              child: widget.list,
            ),
          ),
        ),
        if (_split)
          PositionedDirectional(
            key: const ValueKey('divider'),
            top: 0,
            bottom: 0,
            start: listWidth,
            width: _dividerWidth,
            child: const VerticalDivider(width: _dividerWidth),
          ),
        // Not built on a narrow screen that never had a detail.
        if (_split || item != null)
          PositionedDirectional(
            key: const ValueKey('detail'),
            top: 0,
            bottom: 0,
            start: _split ? listWidth + _dividerWidth : 0,
            end: 0,
            child: _Pane(
              hidden: false,
              removeLeft: _split && !rtl,
              removeRight: _split && rtl,
              child: ShellCurrent(isCurrent: current, child: _detail(item)),
            ),
          ),
      ],
    );
  }

  Widget _detail(PaneItem? item) =>
      // This navigator's own changes are not the app's: the PopScope above
      // speaks for it.
      NotificationListener<NavigationNotification>(
        onNotification: (_) => true,
        child: HeroControllerScope.none(
          // A navigator takes the focus when it is made, and the placeholder
          // has nothing for the focus to move on to.
          child: ExcludeFocus(
            excluding: item == null,
            child: Navigator(
              key: _navigator,
              onDidRemovePage: _removed,
              pages: [
                _PanePage(
                  key: const ValueKey('placeholder'),
                  child: Material(child: widget.placeholder),
                ),
                if (item != null)
                  _PanePage(
                    key: ValueKey(item.id),
                    child: Builder(builder: item.builder),
                  ),
              ],
            ),
          ),
        ),
      );
}

/// One side. Hidden, it keeps its state but is not painted, animated, focused
/// or read out.
class _Pane extends StatelessWidget {
  const _Pane({
    required this.hidden,
    required this.removeLeft,
    required this.removeRight,
    required this.child,
  });

  final bool hidden;
  final bool removeLeft;
  final bool removeRight;
  final Widget child;

  @override
  Widget build(BuildContext context) => Offstage(
    offstage: hidden,
    child: TickerMode(
      enabled: !hidden,
      child: ExcludeFocus(
        excluding: hidden,
        child: FocusTraversalGroup(
          // So that what a route in one pane keeps from a screen reader is
          // never the other pane.
          child: Semantics(
            container: true,
            explicitChildNodes: true,
            child: MediaQuery.removePadding(
              context: context,
              removeLeft: removeLeft,
              removeRight: removeRight,
              child: ClipRect(child: child),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Without a transition: nothing slides inside a pane, and so no route in it
/// follows the system's back gesture, which it would also do while covered.
class _PanePage extends Page<void> {
  const _PanePage({required this.child, required LocalKey super.key});

  final Widget child;

  @override
  Route<void> createRoute(BuildContext context) => PageRouteBuilder<void>(
    settings: this,
    // The focus stays where it is, in the list; Tab goes on into the page.
    // Menus and dialogs opened from the page still take it.
    requestFocus: false,
    transitionDuration: Duration.zero,
    reverseTransitionDuration: Duration.zero,
    // From the settings, so that a rebuilt page is shown.
    pageBuilder: (context, _, _) =>
        (ModalRoute.settingsOf(context)! as _PanePage).child,
  );
}

class _ListScope extends InheritedWidget {
  const _ListScope({
    required this.state,
    required this.isSplit,
    required this.shown,
    required this.hidden,
    required super.child,
  });

  final _ListDetailLayoutState state;
  final bool isSplit;
  final Object? shown;

  /// Whether the detail is in the list's place.
  final bool hidden;

  @override
  bool updateShouldNotify(_ListScope oldWidget) =>
      isSplit != oldWidget.isSplit ||
      shown != oldWidget.shown ||
      hidden != oldWidget.hidden;
}

/// Back in a list: while [active], it calls [onBack] instead of leaving, and
/// does so before a detail beside the list is closed. A list that a detail has
/// taken the place of leaves back to the detail.
class ListBack extends StatefulWidget {
  /// Creates a [ListBack].
  const ListBack({
    required this.active,
    required this.onBack,
    required this.child,
    super.key,
  });

  /// Whether there is something to go back from, such as a selection.
  final bool active;

  /// Goes back from it.
  final VoidCallback onBack;

  /// The list.
  final Widget child;

  @override
  State<ListBack> createState() => _ListBackState();
}

class _ListBackState extends State<ListBack> {
  _ListScope? _scope;

  bool get _takes => widget.active && !(_scope?.hidden ?? false);

  void _hold() {
    final holds = _scope?.state._holds;
    if (_takes) {
      holds?.add(this);
    } else {
      holds?.remove(this);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _scope = context.dependOnInheritedWidgetOfExactType<_ListScope>();
    _hold();
  }

  @override
  void didUpdateWidget(ListBack oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Only now, after a back that every handler has been told of.
    _hold();
  }

  @override
  void dispose() {
    _scope?.state._holds.remove(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_takes,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop && _takes) widget.onBack();
    },
    child: widget.child,
  );
}
