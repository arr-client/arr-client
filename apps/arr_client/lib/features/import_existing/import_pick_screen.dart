library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/providers.dart';
import '../../src/l10n/generated/app_localizations.dart';
import 'import_controller.dart';
import 'import_match.dart';
import 'import_row_tile.dart';
import 'import_row_view.dart';
import 'import_text.dart';

class ChooseMatchScreen extends ConsumerStatefulWidget {
  const ChooseMatchScreen({
    required this.instanceId,
    required this.folder,
    required this.initial,
    super.key,
  });

  final String instanceId;
  final UnmappedFolder folder;
  final List<AddCandidate> initial;

  @override
  ConsumerState<ChooseMatchScreen> createState() => _ChooseMatchState();
}

class _ChooseMatchState extends ConsumerState<ChooseMatchScreen> {
  late final _term = TextEditingController(text: widget.folder.name);
  late List<AddCandidate> _found = widget.initial;
  ServiceFailure? _failure;
  var _searching = false;

  @override
  void dispose() {
    _term.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final term = _term.text.trim();
    if (term.isEmpty || _searching) return;
    setState(() {
      _searching = true;
      _failure = null;
    });
    final answer = await ref
        .read(importProvider(widget.instanceId).notifier)
        .search(term);
    if (!mounted) return;
    setState(() {
      _searching = false;
      switch (answer) {
        case Ok(:final value):
          _found = value;
        case Err(:final error):
          _failure = error;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final kind =
        ref.watch(
          scopeProvider.select((scope) => importKind(scope, widget.instanceId)),
        ) ??
        MediaKind.series;
    final text = ImportText(strings, kind);
    final theme = Theme.of(context);
    final artwork = ref
        .watch(scopeProvider)
        ?.instance(widget.instanceId)
        ?.context
        .artwork;
    return Scaffold(
      appBar: AppBar(title: Text(text.chooseTitle)),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final margin = screenMargin(constraints.maxWidth);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(margin, 8, margin, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        strings.seriesImportChooseFor(widget.folder.name),
                        style: theme.textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _term,
                        textInputAction: TextInputAction.search,
                        onSubmitted: (_) => unawaited(_search()),
                        decoration: InputDecoration(
                          labelText: text.searchLabel,
                          border: const OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(48, 48),
                          ),
                          icon: const Icon(Icons.search),
                          label: Text(strings.seriesImportSearchAction),
                          onPressed: _searching
                              ? null
                              : () => unawaited(_search()),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: _searching
                      ? Center(
                          child: CircularProgressIndicator(
                            semanticsLabel: UiLocalizations.of(context).loading,
                          ),
                        )
                      : switch (_failure) {
                          final failure? => Padding(
                            padding: EdgeInsets.all(margin),
                            child: Text(failureWords(context, failure, kind)),
                          ),
                          null when _found.isEmpty => Padding(
                            padding: EdgeInsets.all(margin),
                            child: Text(text.noResults),
                          ),
                          null => ListView.builder(
                            padding: EdgeInsets.fromLTRB(margin, 0, margin, 16),
                            itemCount: _found.length,
                            itemBuilder: (context, index) => _Choice(
                              candidate: _found[index],
                              artwork: artwork,
                              onTap: () {
                                ref
                                    .read(
                                      importProvider(widget.instanceId)
                                          .notifier,
                                    )
                                    .choose(widget.folder.path, _found[index]);
                                Navigator.of(context).pop();
                              },
                            ),
                          ),
                        },
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({
    required this.candidate,
    required this.artwork,
    required this.onTap,
  });

  final AddCandidate candidate;
  final ArtworkLoader? artwork;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final taken = inLibrary(candidate);
    final line = titleLine(candidate);
    final overview = candidate.overview;
    return Semantics(
      container: true,
      button: !taken,
      enabled: !taken,
      label: taken ? strings.seriesImportChosenInLibrary(line) : line,
      excludeSemantics: true,
      onTap: taken ? null : onTap,
      child: InkWell(
        onTap: taken ? null : onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox.fromSize(
                  size: importPosterSize,
                  child: ArtworkPoster(
                    kind: candidate.kind,
                    images: candidate.images,
                    artwork: artwork,
                    width: importPosterSize.width,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(line, style: theme.textTheme.titleMedium),
                      if (taken) ...[
                        const SizedBox(height: 4),
                        StateLabel(
                          facts: (
                            icon: Icons.library_add_check_outlined,
                            word: strings.seriesImportStateInLibrary,
                            tone: ServiceStatusColors.of(context).neutral,
                            detail: null,
                          ),
                        ),
                      ],
                      if (overview != null)
                        Text(
                          overview,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
