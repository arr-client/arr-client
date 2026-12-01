import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import '../providers.dart';
import 'detail_refresh.dart';

/// The subtitles of a movie, series or episode, as each subtitle service
/// linked to its instance has them, with the way to that service's screen of
/// it (spec story 10, scenario 3).
///
/// Without a linked service it is empty and reads nothing: the link is never
/// guessed.
class SubtitlesSlot extends ConsumerWidget {
  const SubtitlesSlot({required this.item, this.parent, super.key});

  final ItemRef item;

  /// An episode's series.
  final ItemRef? parent;

  /// What a subtitle service calls the item: by the ids of the server it
  /// serves.
  SubtitleMedia? get _media => switch ((item.kind, parent)) {
    (MediaKind.movie, _) => SubtitleMedia.movie(item.remoteId),
    (MediaKind.series, _) => SubtitleMedia.series(item.remoteId),
    (MediaKind.episode, final series?) => SubtitleMedia.episode(
      seriesId: series.remoteId,
      episodeId: item.remoteId,
    ),
    _ => null,
  };

  bool _serves(Instance subtitles) => subtitles.links.any(
    (link) =>
        link.type == InstanceLinkType.subtitlesFor &&
        link.instanceId == item.instanceId,
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scope = ref.watch(scopeProvider);
    final media = _media;
    // A link outlives its target being disabled, and an id means nothing
    // without the instance it is of.
    if (scope == null ||
        media == null ||
        scope.instance(item.instanceId) == null) {
      return const SizedBox.shrink();
    }
    final linked = [
      for (final (active, provider) in scope.providers(CapabilityKind.subtitle))
        if (_serves(active.instance)) (active, provider),
    ];
    if (linked.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 16),
        Semantics(
          header: true,
          child: Text(
            AppLocalizations.of(context).subtitleSlotTitle,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        for (final (active, provider) in linked)
          _Service(
            // An edit of the instance brings another provider, which has not
            // been asked yet.
            key: ObjectKey(provider),
            item: item,
            active: active,
            provider: provider,
            media: media,
          ),
      ],
    );
  }
}

/// What one subtitle service has. It is asked when this comes on screen, again
/// each time its page is returned to, as it may have been changed since, and
/// when the page is refreshed.
class _Service extends ConsumerStatefulWidget {
  const _Service({
    required this.item,
    required this.active,
    required this.provider,
    required this.media,
    super.key,
  });

  final ItemRef item;
  final ActiveInstance active;
  final SubtitleProvider provider;
  final SubtitleMedia media;

  @override
  ConsumerState<_Service> createState() => _ServiceState();
}

class _ServiceState extends ConsumerState<_Service>
    with AutomaticKeepAliveClientMixin {
  ViewState<SubtitleTitle> _state = const ViewLoading();
  var _fetchedAt = DateTime.now();
  var _reads = 0;
  var _visible = false;

  /// Scrolling it away does not forget what was read.
  @override
  bool get wantKeepAlive => true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Off for a page covered by another, and a tab not selected.
    final visible = TickerMode.valuesOf(context).enabled;
    if (visible && !_visible) {
      _markOld();
      unawaited(_read());
    }
    _visible = visible;
  }

  /// Shows what is there as being read again. A build must follow.
  void _markOld() {
    _state = switch (_state) {
      ViewData(:final value) => ViewData(
        value,
        staleness: Staleness(fetchedAt: _fetchedAt),
      ),
      ViewLoading() || ViewError() => const ViewLoading(),
    };
  }

  void _retry() {
    setState(_markOld);
    unawaited(_read());
  }

  Future<void> _read() async {
    final number = ++_reads;
    final answer = await _ask();
    // Only the newest read is believed, and nothing of an instance that has
    // been edited, disabled or switched away from.
    if (!mounted || number != _reads || !widget.active.isCurrent) return;
    setState(() => _take(answer));
  }

  void _take(Result<SubtitleTitle, ServiceFailure> answer) {
    switch (answer) {
      case Ok(:final value):
        _fetchedAt = DateTime.now();
        _state = ViewData(value);
      case Err(:final error):
        _state = switch (_state) {
          // A title that is gone has nothing left to show.
          ViewData(:final value) when error is! NotFound => ViewData(
            value,
            staleness: Staleness(fetchedAt: _fetchedAt, failure: error),
          ),
          _ => ViewError(error),
        };
    }
  }

  ServiceResult<SubtitleTitle> _ask() async {
    final log = ref.read(appServicesProvider).log;
    try {
      return await widget.provider.forMedia(widget.media);
    } catch (error) {
      // The type only: the text of an error may quote an address or a secret.
      log.log(
        LogLevel.error,
        'Subtitles could not be read (${error.runtimeType})',
      );
      return const Err(MalformedResponse());
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    // A server may only have queued what was asked of it when the page was
    // returned to.
    ref.listen(detailRefreshProvider(widget.item), (_, _) => _retry());
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final name = widget.active.instance.name;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 8),
        Text(name, style: theme.textTheme.titleSmall),
        ...switch (_state) {
          ViewLoading() => [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: LinearProgressIndicator(
                semanticsLabel: strings.subtitleSlotLoading(name),
              ),
            ),
          ],
          ViewError(failure: NotFound()) => [
            Text(strings.subtitleSlotNotListed(name)),
            _retryButton(context),
          ],
          ViewError(:final failure) => [
            Semantics(
              liveRegion: true,
              child: Text(failureMessage(context, failure)),
            ),
            _retryButton(context),
          ],
          ViewData(:final value, :final staleness) => [
            if (staleness != null)
              StaleNotice(staleness: staleness, onRetry: _retry),
            ..._title(strings, value),
            const SizedBox(height: 8),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: OutlinedButton.icon(
                onPressed: _open,
                icon: const Icon(Icons.subtitles_outlined),
                label: Text(strings.subtitleSlotManage(name)),
              ),
            ),
          ],
        },
      ],
    );
  }

  void _open() => unawaited(
    context.push<void>(widget.provider.detailRoute(widget.media).location),
  );

  Widget _retryButton(BuildContext context) => Align(
    alignment: AlignmentDirectional.centerEnd,
    child: TextButton(
      onPressed: _retry,
      child: Text(UiLocalizations.of(context).retry),
    ),
  );

  List<Widget> _title(AppLocalizations strings, SubtitleTitle title) {
    final nothingMissing = Text(strings.subtitleSlotNothingMissing);
    // A series has a number only, and no files of its own.
    if (widget.media.kind == SubtitleKind.series) {
      return [
        if (title.missingCount == 0)
          nothingMissing
        else
          Text(strings.subtitleSlotMissingCount(title.missingCount)),
      ];
    }
    return [
      if (title.missing.isEmpty)
        nothingMissing
      else
        Text(strings.subtitleSlotMissing(_languages(strings, title.missing))),
      Text(
        title.files.isEmpty
            ? strings.subtitleSlotNoFiles
            : strings.subtitleSlotFiles(
                _languages(strings, title.files.map((file) => file.language)),
              ),
      ),
    ];
  }

  String _languages(
    AppLocalizations strings,
    Iterable<SubtitleLanguage> languages,
  ) => [
    for (final language in languages)
      _language(strings, serverText(language.code) ?? '?', language),
  ].join(', ');

  String _language(
    AppLocalizations strings,
    String code,
    SubtitleLanguage language,
  ) => switch ((language.forced, language.hi)) {
    (true, true) => strings.subtitleLanguageForcedHi(code),
    (true, false) => strings.subtitleLanguageForced(code),
    (false, true) => strings.subtitleLanguageHi(code),
    (false, false) => code,
  };
}
