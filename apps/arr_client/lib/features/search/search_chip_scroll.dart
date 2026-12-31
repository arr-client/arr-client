library;

import 'package:material_ui/material_ui.dart';

class SearchChipScroll extends StatefulWidget {
  const SearchChipScroll({
    required this.margin,
    required this.children,
    super.key,
  });

  final double margin;

  final List<Widget> children;

  @override
  State<SearchChipScroll> createState() => _SearchChipScrollState();
}

class _SearchChipScrollState extends State<SearchChipScroll> {
  final _controller = ScrollController(keepScrollOffset: false);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    controller: _controller,
    scrollDirection: Axis.horizontal,
    padding: EdgeInsetsDirectional.symmetric(horizontal: widget.margin),
    child: Row(spacing: 8, children: widget.children),
  );
}
