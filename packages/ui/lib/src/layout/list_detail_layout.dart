library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../widgets/screen_messages.dart';
import 'shell_current.dart';

const listDetailMinWidth = 520.0;

const _minListWidth = 240.0;
const _maxListWidth = 480.0;
const _dividerWidth = 1.0;

class PaneItem {
  const PaneItem({required this.id, required this.builder});

  final Object id;

  final WidgetBuilder builder;
}

class ListDetail {
  const ListDetail._(this._state, this.shown, {required this.isSplit});

  final _ListDetailLayoutState _state;

  final Object? shown;

  final bool isSplit;

  bool show(PaneItem item) => _state._show(item);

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

class ListDetailBackScope extends StatefulWidget {
  const ListDetailBackScope({required this.child, super.key});

  final Widget child;

  @override
  State<ListDetailBackScope> createState() => _ListDetailBackScopeState();
}

class _ListDetailBackScopeState extends State<ListDetailBackScope> {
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

class ListDetailLayout extends StatefulWidget {
  const ListDetailLayout({
    required this.list,
    required this.placeholder,
    this.keeps,
    this.resetOn,
    super.key,
  });

  final Widget list;

  final Widget placeholder;

  final bool Function(Object id)? keeps;

  final Object? resetOn;

  @override
  State<ListDetailLayout> createState() => _ListDetailLayoutState();
}

class _ListDetailLayoutState extends State<ListDetailLayout> {
  final _navigator = GlobalKey<NavigatorState>();

  PaneItem? _item;

  var _split = false;

  final _holds = <Object>{};

  var _shownDestination = true;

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

  void _leftDetail({bool afterFrame = false}) {
    void clear() {
      if (!mounted) return;
      final messenger = ScaffoldMessenger.maybeOf(context);
      if (messenger != null) clearScreenMessages(messenger);
    }

    if (afterFrame) {
      WidgetsBinding.instance.addPostFrameCallback((_) => clear());
    } else {
      clear();
    }
  }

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
      NotificationListener<NavigationNotification>(
        onNotification: (_) => true,
        child: HeroControllerScope.none(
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

class _PanePage extends Page<void> {
  const _PanePage({required this.child, required LocalKey super.key});

  final Widget child;

  @override
  Route<void> createRoute(BuildContext context) => PageRouteBuilder<void>(
    settings: this,
    requestFocus: false,
    transitionDuration: Duration.zero,
    reverseTransitionDuration: Duration.zero,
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

  final bool hidden;

  @override
  bool updateShouldNotify(_ListScope oldWidget) =>
      isSplit != oldWidget.isSplit ||
      shown != oldWidget.shown ||
      hidden != oldWidget.hidden;
}

class ListBack extends StatefulWidget {
  const ListBack({
    required this.active,
    required this.onBack,
    required this.child,
    super.key,
  });

  final bool active;

  final VoidCallback onBack;

  final Widget child;

  @override
  State<ListBack> createState() => _ListBackState();
}

class _ListBackState extends State<ListBack> {
  _ListScope? _scope;

  Set<Object>? _open;

  bool get _takes => widget.active && !(_scope?.hidden ?? false);

  void _hold() {
    final holds = _scope?.state._holds;
    if (_takes) {
      holds?.add(this);
    } else {
      holds?.remove(this);
    }
    if (_takes) {
      _open?.add(this);
    } else {
      _open?.remove(this);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _scope = context.dependOnInheritedWidgetOfExactType<_ListScope>();
    _open = context.getInheritedWidgetOfExactType<_BackScope>()?.open;
    _hold();
  }

  @override
  void didUpdateWidget(ListBack oldWidget) {
    super.didUpdateWidget(oldWidget);
    _hold();
  }

  @override
  void dispose() {
    _scope?.state._holds.remove(this);
    _open?.remove(this);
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
