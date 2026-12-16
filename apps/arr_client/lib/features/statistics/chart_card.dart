library;

import 'package:material_ui/material_ui.dart';

import '../../src/l10n/generated/app_localizations.dart';

class ChartCard extends StatefulWidget {
  const ChartCard({
    required this.title,
    required this.chart,
    required this.columns,
    required this.rows,
    this.note,
    this.summary,
    this.footer,
    super.key,
  });

  final String title;
  final String? note;
  final String? summary;
  final String? footer;
  final Widget chart;
  final List<String> columns;
  final List<List<String>> rows;

  @override
  State<ChartCard> createState() => _ChartCardState();
}

class _ChartCardState extends State<ChartCard> {
  var _table = false;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(widget.title, style: theme.textTheme.titleMedium),
          ),
          if (widget.note case final note?)
            Text(
              note,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          if (widget.summary case final summary?) ...[
            const SizedBox(height: 4),
            Text(summary, style: theme.textTheme.bodyMedium),
          ],
          const SizedBox(height: 8),
          if (_table)
            _Table(columns: widget.columns, rows: widget.rows)
          else if (widget.summary != null)
            ExcludeSemantics(child: widget.chart)
          else
            widget.chart,
          if (widget.footer case final footer?)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Semantics(
                container: true,
                child: Text(
                  footer,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
              icon: Icon(_table ? Icons.bar_chart : Icons.table_rows_outlined),
              label: Text(
                _table ? strings.statsShowChart : strings.statsShowTable,
              ),
              onPressed: () => setState(() => _table = !_table),
            ),
          ),
        ],
      ),
    );
  }
}

class _Table extends StatelessWidget {
  const _Table({required this.columns, required this.rows});

  final List<String> columns;
  final List<List<String>> rows;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget line(List<String> cells, TextStyle? style, {Key? key}) =>
        MergeSemantics(
          key: key,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (index, cell) in cells.indexed) ...[
                  if (index > 0) const SizedBox(width: 8),
                  Expanded(
                    flex: index == 0 ? 3 : 2,
                    child: Text(
                      cell,
                      style: style,
                      textAlign: index == 0 ? TextAlign.start : TextAlign.end,
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        line(
          columns,
          theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
          key: const ValueKey('table-header'),
        ),
        const Divider(height: 1),
        for (final (index, row) in rows.indexed)
          line(row, theme.textTheme.bodyMedium, key: ValueKey('row-$index')),
      ],
    );
  }
}
