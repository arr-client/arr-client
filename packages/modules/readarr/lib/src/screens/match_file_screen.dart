library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../adapters/unmapped.dart';
import '../l10n/generated/readarr_localizations.dart';
import '../models/unmapped_record.dart';
import 'tag_scrub_warning.dart';

class MatchFileScreen extends StatefulWidget {
  const MatchFileScreen({
    required this.unmapped,
    required this.file,
    super.key,
  });

  final ReadarrUnmapped unmapped;

  final UnmappedFile file;

  @override
  State<MatchFileScreen> createState() => _MatchFileScreenState();
}

class _MatchFileScreenState extends State<MatchFileScreen> {
  MatchAuthor? _author;
  MatchBook? _book;
  MatchEdition? _edition;
  var _confirming = false;

  Future<T?> _pick<T>({
    required String title,
    required String empty,
    required ServiceResult<List<T>> Function() load,
    required (String, String?) Function(T value) describe,
  }) => Navigator.of(context).push<T>(
    MaterialPageRoute(
      builder: (context) => _PickPage<T>(
        title: title,
        empty: empty,
        load: load,
        describe: describe,
      ),
    ),
  );

  Future<void> _pickAuthor() async {
    final strings = ReadarrLocalizations.of(context);
    final author = await _pick<MatchAuthor>(
      title: strings.matchChooseAuthor,
      empty: strings.matchNoAuthors,
      load: widget.unmapped.authors,
      describe: (author) => (author.name, null),
    );
    if (author == null || !mounted || author.id == _author?.id) return;
    setState(() {
      _author = author;
      _book = null;
      _edition = null;
    });
  }

  Future<void> _pickBook(MatchAuthor author) async {
    final strings = ReadarrLocalizations.of(context);
    final book = await _pick<MatchBook>(
      title: strings.matchChooseBook,
      empty: strings.matchNoBooks,
      load: () => widget.unmapped.books(author.id),
      describe: (book) => (book.title, book.year?.toString()),
    );
    if (book == null || !mounted || book.id == _book?.id) return;
    setState(() {
      _book = book;
      _edition = null;
    });
  }

  Future<void> _pickEdition(MatchBook book) async {
    final strings = ReadarrLocalizations.of(context);
    final edition = await _pick<MatchEdition>(
      title: strings.matchChooseEdition,
      empty: strings.matchNoEditions,
      load: () => widget.unmapped.editions(book.id),
      describe: (edition) =>
          (_editionTitle(strings, edition), _editionFacts(strings, edition)),
    );
    if (edition == null || !mounted) return;
    setState(() => _edition = edition);
  }

  Future<void> _confirm(FileMatch match) async {
    if (_confirming) return;
    _confirming = true;
    try {
      var scrub = await widget.unmapped.tagScrub();
      while (mounted) {
        if (!await _ask(match, scrub) || !mounted) return;
        final now = await widget.unmapped.tagScrub();
        if (!mounted) return;
        if (now == TagScrub.off || now == scrub) {
          Navigator.of(context).pop(match);
          return;
        }
        scrub = now;
      }
    } finally {
      _confirming = false;
    }
  }

  Future<bool> _ask(FileMatch match, TagScrub scrub) {
    final strings = ReadarrLocalizations.of(context);
    final facts = _editionFacts(strings, match.edition);
    final edition = [
      _editionTitle(strings, match.edition),
      ?facts,
    ].join(strings.separator);
    return showConfirmDialog(
      context,
      title: strings.matchImportTitle,
      target: widget.file.path,
      consequence: [
        strings.matchImportConsequence(
          match.book.title,
          match.author.name,
          edition,
        ),
        ?scrubWarning(strings, scrub),
      ].join('\n\n'),
      confirmLabel: strings.matchImport,
      destructive: false,
      readFirst: true,
    );
  }

  String _editionTitle(ReadarrLocalizations strings, MatchEdition edition) =>
      edition.title.isEmpty ? strings.untitledEdition : edition.title;

  String? _editionFacts(ReadarrLocalizations strings, MatchEdition edition) {
    final facts = [
      ?edition.format,
      if (edition.isbn case final isbn?) strings.isbn(isbn),
      if (edition.monitored) strings.monitoredEdition,
    ];
    return facts.isEmpty ? null : facts.join(strings.separator);
  }

  @override
  Widget build(BuildContext context) {
    final strings = ReadarrLocalizations.of(context);
    final theme = Theme.of(context);
    final author = _author;
    final book = _book;
    final edition = _edition;
    return Scaffold(
      appBar: AppBar(title: Text(strings.matchTitle)),
      body: SafeArea(
        top: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final margin = screenMargin(constraints.maxWidth);
            Widget choice(String label, String? chosen, VoidCallback? onTap) =>
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  enabled: onTap != null,
                  title: Text(label),
                  subtitle: Text(chosen ?? strings.matchNotChosen),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: onTap,
                );
            return ListView(
              padding: EdgeInsets.fromLTRB(margin, 12, margin, 32),
              children: [
                Text(widget.file.name, style: theme.textTheme.titleMedium),
                Text(widget.file.folder),
                const SizedBox(height: 12),
                choice(
                  strings.matchAuthor,
                  author?.name,
                  () => unawaited(_pickAuthor()),
                ),
                choice(
                  strings.matchBook,
                  book?.title,
                  author == null ? null : () => unawaited(_pickBook(author)),
                ),
                choice(
                  strings.matchEdition,
                  edition == null ? null : _editionTitle(strings, edition),
                  book == null ? null : () => unawaited(_pickEdition(book)),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: author == null || book == null || edition == null
                      ? null
                      : () => unawaited(
                          _confirm(
                            FileMatch(
                              author: author,
                              book: book,
                              edition: edition,
                            ),
                          ),
                        ),
                  child: Text(strings.matchImport),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _PickPage<T> extends StatefulWidget {
  const _PickPage({
    required this.title,
    required this.empty,
    required this.load,
    required this.describe,
  });

  final String title;

  final String empty;

  final ServiceResult<List<T>> Function() load;

  final (String, String?) Function(T value) describe;

  @override
  State<_PickPage<T>> createState() => _PickPageState<T>();
}

class _PickPageState<T> extends State<_PickPage<T>> {
  ViewState<List<T>> _view = const ViewLoading();
  var _filter = '';

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    setState(() => _view = const ViewLoading());
    final read = await widget.load();
    if (!mounted) return;
    setState(() {
      _view = switch (read) {
        Ok(:final value) => ViewData(value),
        Err(:final error) => ViewError(error),
      };
    });
  }

  @override
  Widget build(BuildContext context) {
    final strings = ReadarrLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: SafeArea(
        top: false,
        child: StateScaffold<List<T>>(
          state: _view,
          onRetry: () => unawaited(_load()),
          isEmpty: (values) => values.isEmpty,
          emptyMessage: widget.empty,
          builder: (context, values, {required isStale}) {
            final wanted = _filter.trim().toLowerCase();
            final shown = [
              for (final value in values)
                if (widget.describe(value).$1.toLowerCase().contains(wanted))
                  value,
            ];
            return LayoutBuilder(
              builder: (context, constraints) {
                final margin = screenMargin(constraints.maxWidth);
                return ListView.builder(
                  padding: EdgeInsets.fromLTRB(margin, 8, margin, 32),
                  itemCount: shown.isEmpty ? 2 : shown.length + 1,
                  itemBuilder: (context, index) {
                    if (index == 0) {
                      return TextField(
                        decoration: InputDecoration(
                          labelText: strings.matchFilter,
                          prefixIcon: const Icon(Icons.search),
                        ),
                        onChanged: (value) => setState(() => _filter = value),
                      );
                    }
                    if (shown.isEmpty) {
                      return Padding(
                        padding: const EdgeInsets.only(top: 16),
                        child: Text(strings.matchNothingFiltered),
                      );
                    }
                    final value = shown[index - 1];
                    final (title, facts) = widget.describe(value);
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(title),
                      subtitle: facts == null ? null : Text(facts),
                      onTap: () => Navigator.of(context).pop(value),
                    );
                  },
                );
              },
            );
          },
        ),
      ),
    );
  }
}
