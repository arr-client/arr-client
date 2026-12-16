import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/prowlarr_localizations.dart';
import '../models/history_records.dart';
import 'grab_many.dart';
import 'grab_result.dart';
import 'history_tab.dart';
import 'indexers_tab.dart';
import 'prowlarr_source.dart';
import 'result_tools.dart';
import 'search_controller.dart';
import 'search_tab.dart';
import 'setup_tab.dart';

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

class _IndexerScreenState extends ConsumerState<IndexerScreen>
    with SingleTickerProviderStateMixin {
  late final _tabs = TabController(
    length: 4,
    vsync: this,
    initialIndex: widget.onlyIndexer == null ? 0 : 1,
  );
  final _history = ValueNotifier(const IndexerHistoryFilter());
  final _term = TextEditingController();
  final _filters = ValueNotifier(const SearchFilters());
  final _tools = ResultTools();
  final ValueNotifier<ResultOrder> _order = ValueNotifier((
    sort: ReleaseSort.server,
    ascending: true,
  ));

  @override
  void didUpdateWidget(IndexerScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.onlyIndexer != null &&
        widget.onlyIndexer != oldWidget.onlyIndexer) {
      _tabs.animateTo(1);
    }
  }

  @override
  void dispose() {
    _tabs.dispose();
    _history.dispose();
    _term.dispose();
    _filters.dispose();
    _tools.dispose();
    _order.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = ProwlarrLocalizations.of(context);
    ref.listen(searchProvider(widget.source), (_, _) {});
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.name),
        bottom: TabBar(
          controller: _tabs,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          tabs: [
            Tab(text: strings.searchTab),
            Tab(text: strings.indexersTab),
            Tab(text: strings.historyTab),
            Tab(text: strings.setupTab),
          ],
        ),
      ),
      body: SafeArea(
        top: false,
        child: TabBarView(
          controller: _tabs,
          children: [
            SearchTab(
              source: widget.source,
              term: _term,
              filters: _filters,
              order: _order,
              tools: _tools,
              onGrabMany: (releases) => unawaited(
                grabSelected(
                  context,
                  ref,
                  widget.source,
                  widget.name,
                  releases,
                ).then((sent) {
                  if (sent) _tools.selection.value = null;
                }),
              ),
              onGrab: (release) => unawaited(
                grabResult(context, ref, widget.source, widget.name, release),
              ),
            ),
            IndexersTab(
              source: widget.source,
              only: widget.onlyIndexer,
              onSearch: (indexer) {
                _filters.value = SearchFilters(indexerIds: {indexer.id});
                _tabs.animateTo(0);
              },
              onHistory: (indexer) {
                _history.value = IndexerHistoryFilter(indexerIds: {indexer.id});
                _tabs.animateTo(2);
              },
            ),
            HistoryTab(source: widget.source, filter: _history),
            SetupTab(source: widget.source),
          ],
        ),
      ),
    );
  }
}
