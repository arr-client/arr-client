import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/prowlarr_localizations.dart';
import 'grab_result.dart';
import 'indexers_tab.dart';
import 'prowlarr_source.dart';
import 'search_controller.dart';
import 'search_tab.dart';

class IndexerScreen extends ConsumerStatefulWidget {
  const IndexerScreen({
    required this.source,
    required this.name,
    this.onlyIndexer,
    super.key,
  });

  final ProwlarrSource source;

  final String name;

  final int? onlyIndexer;

  @override
  ConsumerState<IndexerScreen> createState() => _IndexerScreenState();
}

class _IndexerScreenState extends ConsumerState<IndexerScreen> {
  final _term = TextEditingController();
  final _filters = ValueNotifier(const SearchFilters());
  final ValueNotifier<ResultOrder> _order = ValueNotifier((
    sort: ReleaseSort.server,
    ascending: true,
  ));

  @override
  void dispose() {
    _term.dispose();
    _filters.dispose();
    _order.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = ProwlarrLocalizations.of(context);
    ref.listen(searchProvider(widget.source), (_, _) {});
    return DefaultTabController(
      length: 2,
      initialIndex: widget.onlyIndexer == null ? 0 : 1,
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.name),
          bottom: TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              Tab(text: strings.searchTab),
              Tab(text: strings.indexersTab),
            ],
          ),
        ),
        body: SafeArea(
          top: false,
          child: TabBarView(
            children: [
              SearchTab(
                source: widget.source,
                term: _term,
                filters: _filters,
                order: _order,
                onGrab: (release) => unawaited(
                  grabResult(context, ref, widget.source, widget.name, release),
                ),
              ),
              IndexersTab(source: widget.source, only: widget.onlyIndexer),
            ],
          ),
        ),
      ),
    );
  }
}
