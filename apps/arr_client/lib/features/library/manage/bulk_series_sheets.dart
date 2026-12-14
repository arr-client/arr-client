library;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../../src/l10n/generated/app_localizations.dart';
import 'bulk_edit_sheet.dart';

Future<String?> showMonitoringSheet(
  BuildContext context, {
  required List<BulkService> services,
  required List<MonitorOption> options,
  bool seriesOnly = true,
  bool authorsOnly = false,
  List<String> notSent = const [],
  Map<String, int> alsoMonitors = const {},
}) => showModalBottomSheet<String>(
  context: context,
  isScrollControlled: true,
  useRootNavigator: true,
  useSafeArea: true,
  showDragHandle: true,
  builder: (context) => _MonitoringSheet(
    services: services,
    options: options,
    seriesOnly: seriesOnly,
    authorsOnly: authorsOnly,
    notSent: notSent,
    alsoMonitors: alsoMonitors,
  ),
);

class _MonitoringSheet extends StatefulWidget {
  const _MonitoringSheet({
    required this.services,
    required this.options,
    required this.seriesOnly,
    required this.authorsOnly,
    required this.notSent,
    required this.alsoMonitors,
  });

  final List<BulkService> services;
  final List<MonitorOption> options;
  final bool seriesOnly;
  final bool authorsOnly;
  final List<String> notSent;
  final Map<String, int> alsoMonitors;

  @override
  State<_MonitoringSheet> createState() => _MonitoringSheetState();
}

class _MonitoringSheetState extends State<_MonitoringSheet> {
  String? _chosen;

  List<String> get _titles => [
    for (final service in widget.services) ...service.titles,
  ];

  String get _names => widget.services.map((s) => s.name).join(', ');

  int get _monitorsArtists => widget.alsoMonitors[_chosen] ?? 0;

  Future<void> _review() async {
    final chosen = widget.options.firstWhere((option) => option.id == _chosen);
    final strings = AppLocalizations.of(context);
    final count = _titles.length;
    final description = chosen.description?.call(context);
    final confirmed = await showConfirmDialog(
      context,
      title: strings.bulkMonitoringConfirmTitle(count),
      target: [
        for (final service in widget.services)
          strings.bulkListed(service.titles.length, service.name),
        ...widget.notSent,
      ].join('\n'),
      consequence: [
        strings.bulkMonitoringWill(chosen.label(context), description ?? ''),
        widget.seriesOnly
            ? strings.bulkMonitoringConsequence
            : widget.authorsOnly
            ? strings.bulkMonitoringConsequenceAuthors
            : strings.bulkMonitoringConsequenceTitles,
        if (_monitorsArtists > 0)
          strings.bulkMonitoringMonitorsArtists(_monitorsArtists),
      ].join('\n'),
      options: count == 1 ? null : Text(_titles.join('\n')),
      confirmLabel: strings.bulkMonitoringConfirm(count),
      destructive: false,
    );
    if (confirmed && mounted) Navigator.pop(context, chosen.id);
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              strings.bulkMonitoringTitle(_titles.length, _names),
              style: theme.textTheme.titleLarge,
            ),
          ),
          const SizedBox(height: 8),
          if (widget.options.isEmpty)
            Text(strings.bulkMonitoringNoOptions)
          else ...[
            Text(
              widget.seriesOnly
                  ? strings.bulkMonitoringIntro
                  : strings.bulkMonitoringIntroTitles,
            ),
            RadioGroup<String>(
              groupValue: _chosen,
              onChanged: (value) => setState(() => _chosen = value),
              child: Column(
                children: [
                  for (final option in widget.options)
                    RadioListTile<String>(
                      contentPadding: EdgeInsets.zero,
                      value: option.id,
                      title: Text(option.label(context)),
                      subtitle: switch (option.description?.call(context)) {
                        final text? => Text(text),
                        null => null,
                      },
                    ),
                ],
              ),
            ),
            if (_monitorsArtists > 0) ...[
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const ExcludeSemantics(
                    child: Icon(Icons.info_outline, size: 20),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      strings.bulkMonitoringMonitorsArtists(_monitorsArtists),
                    ),
                  ),
                ],
              ),
            ],
          ],
          const SizedBox(height: 8),
          FilledButton(
            onPressed: _chosen == null ? null : _review,
            child: Text(strings.bulkReview),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(UiLocalizations.of(context).cancel),
          ),
        ],
      ),
    );
  }
}

typedef BulkDeleteChoice = ({bool deleteFiles, bool addImportExclusion});

Future<BulkDeleteChoice?> showBulkDeleteDialog(
  BuildContext context, {
  required List<BulkService> services,
  required int files,
  required int bytes,
  bool seriesOnly = true,
  List<String> notSent = const [],
}) => showDialog<BulkDeleteChoice>(
  context: context,
  builder: (context) => _BulkDeleteDialog(
    services: services,
    files: files,
    bytes: bytes,
    seriesOnly: seriesOnly,
    notSent: notSent,
  ),
);

class _BulkDeleteDialog extends StatefulWidget {
  const _BulkDeleteDialog({
    required this.services,
    required this.files,
    required this.bytes,
    required this.seriesOnly,
    required this.notSent,
  });

  final List<BulkService> services;
  final int files;
  final int bytes;
  final bool seriesOnly;
  final List<String> notSent;

  @override
  State<_BulkDeleteDialog> createState() => _BulkDeleteDialogState();
}

class _BulkDeleteDialogState extends State<_BulkDeleteDialog> {
  var _deleteFiles = false;
  var _exclude = false;
  var _understood = false;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final titles = [for (final service in widget.services) ...service.titles];
    final count = titles.length;
    final names = widget.services.map((service) => service.name).join(', ');
    final size = formatBytes(context, widget.bytes);

    Widget choice({
      required bool value,
      required String title,
      required String effect,
      required void Function(bool value) set,
    }) => CheckboxListTile(
      contentPadding: EdgeInsets.zero,
      controlAffinity: ListTileControlAffinity.leading,
      value: value,
      title: Text(title),
      subtitle: Text(effect),
      onChanged: (value) => setState(() => set(value ?? false)),
    );

    return AlertDialog(
      scrollable: true,
      title: Text(strings.bulkDeleteTitle(count)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final service in widget.services)
            Text(
              strings.bulkListed(service.titles.length, service.name),
              style: theme.textTheme.titleMedium,
            ),
          for (final line in widget.notSent) Text(line),
          const SizedBox(height: 8),
          Text(
            (widget.seriesOnly
                ? strings.bulkDeleteTotals(count, widget.files, size)
                : strings.bulkDeleteTotalsTitles(count, widget.files, size)),
          ),
          const SizedBox(height: 8),
          Text(
            widget.seriesOnly
                ? strings.bulkDeleteConsequence(names)
                : strings.bulkDeleteConsequenceTitles(names),
          ),
          const SizedBox(height: 8),
          Text(titles.join('\n')),
          const SizedBox(height: 8),
          choice(
            value: _deleteFiles,
            title: strings.deleteFiles,
            effect: _deleteFiles
                ? (widget.seriesOnly
                      ? strings.bulkDeleteFilesOn(widget.files, size)
                      : strings.bulkDeleteFilesOnTitles(widget.files, size))
                : strings.deleteFilesOff,
            set: (value) => _deleteFiles = value,
          ),
          choice(
            value: _exclude,
            title: strings.deleteExclude,
            effect: _exclude
                ? strings.deleteExcludeOn
                : strings.deleteExcludeOff,
            set: (value) => _exclude = value,
          ),
          const Divider(),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: _understood,
            title: Text(strings.bulkDeleteAcknowledge(count)),
            onChanged: (value) => setState(() => _understood = value ?? false),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(UiLocalizations.of(context).cancel),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: theme.colorScheme.error,
            foregroundColor: theme.colorScheme.onError,
          ),
          onPressed: _understood
              ? () => Navigator.pop(context, (
                  deleteFiles: _deleteFiles,
                  addImportExclusion: _exclude,
                ))
              : null,
          child: Text(strings.bulkDeleteConfirm(count)),
        ),
      ],
    );
  }
}
