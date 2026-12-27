library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../adapters/extras.dart';
import '../l10n/generated/seerr_localizations.dart';
import 'person_credits.dart';
import 'request_look.dart';
import 'request_rules.dart';
import 'seerr_source.dart';
import 'title_extras.dart';
import 'title_parts.dart';

enum PersonQuickChoice { request, open }

const personQuickPosterWidth = 96.0;

const personQuickButtonHeight = 48.0;

typedef QuickLookPress = ({VoidCallback onLongPress, String longPressLabel});

QuickLookPress quickLookPress(
  BuildContext context, {
  required SeerrSource source,
  required PersonCredit credit,
  required bool isStale,
  required Future<void> Function() onOpen,
  required VoidCallback onChanged,
}) {
  final strings = SeerrLocalizations.of(context);
  Future<void> show() async {
    final choice = await showPersonQuickSheet(
      context,
      source: source,
      credit: credit,
      isStale: isStale,
    );
    if (!context.mounted) return;
    switch (choice) {
      case PersonQuickChoice.open:
        await onOpen();
      case PersonQuickChoice.request:
        await context.push<void>(
          source.requests.requestRoute(credit.title, is4k: false).location,
        );
        onChanged();
      case null:
    }
  }

  return (
    onLongPress: () => unawaited(show()),
    longPressLabel: creditLook(strings, credit.title) == null
        ? strings.personQuickActionRequest
        : strings.personQuickActionLook,
  );
}

Future<PersonQuickChoice?> showPersonQuickSheet(
  BuildContext context, {
  required SeerrSource source,
  required PersonCredit credit,
  required bool isStale,
}) => showModalBottomSheet<PersonQuickChoice>(
  context: context,
  isScrollControlled: true,
  useRootNavigator: true,
  useSafeArea: true,
  showDragHandle: true,
  builder: (context) =>
      PersonQuickSheet(source: source, credit: credit, isStale: isStale),
);

class PersonQuickSheet extends StatefulWidget {
  const PersonQuickSheet({
    required this.source,
    required this.credit,
    required this.isStale,
    super.key,
  });

  final SeerrSource source;

  final PersonCredit credit;

  final bool isStale;

  @override
  State<PersonQuickSheet> createState() => _PersonQuickSheetState();
}

class _PersonQuickSheetState extends State<PersonQuickSheet> {
  ServiceResult<SessionUser>? _session;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final asking =
        creditLook(SeerrLocalizations.of(context), widget.credit.title) == null;
    if (_session == null && asking) {
      _session = widget.source.guard(widget.source.requests.session);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = SeerrLocalizations.of(context);
    final theme = Theme.of(context);
    final title = widget.credit.title;
    final look = creditLook(strings, title);
    final overview = serverText(title.overview);
    return Semantics(
      scopesRoute: true,
      explicitChildNodes: true,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TitlePoster(
                  title: title,
                  artwork: widget.source.artwork,
                  width: personQuickPosterWidth,
                  initials: true,
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(
                          plain(title.title),
                          style: theme.textTheme.titleLarge,
                        ),
                      ),
                      Text(
                        creditLine(strings, title, widget.credit.role),
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (look != null)
                        RequestStateChip(look)
                      else
                        IconLine(
                          Icons.add_circle_outline,
                          strings.personQuickNotInLibrary,
                        ),
                    ],
                  ),
                ),
              ],
            ),
            if (overview != null) ...[
              const SizedBox(height: 12),
              Text(overview, maxLines: 6, overflow: TextOverflow.ellipsis),
            ],
            const SizedBox(height: 12),
            if (look == null)
              _Ask(session: _session, title: title, isStale: widget.isStale),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (look == null) _requestButton(context),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(48, personQuickButtonHeight),
                  ),
                  onPressed: () =>
                      Navigator.of(context).pop(PersonQuickChoice.open),
                  child: Text(strings.personQuickOpen),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _requestButton(BuildContext context) {
    final strings = SeerrLocalizations.of(context);
    final session = _session;
    return FutureBuilder<Result<SessionUser, ServiceFailure>>(
      future: session,
      builder: (context, snapshot) {
        final user = switch (snapshot.data) {
          Ok(:final value) => value,
          _ => null,
        };
        final allowed =
            !widget.isStale &&
            user != null &&
            requestBlock(widget.credit.title, user, is4k: false) == null;
        return FilledButton(
          style: FilledButton.styleFrom(
            minimumSize: const Size(48, personQuickButtonHeight),
          ),
          onPressed: allowed
              ? () => Navigator.of(context).pop(PersonQuickChoice.request)
              : null,
          child: Text(strings.personQuickRequest),
        );
      },
    );
  }
}

class _Ask extends StatelessWidget {
  const _Ask({
    required this.session,
    required this.title,
    required this.isStale,
  });

  final ServiceResult<SessionUser>? session;

  final DiscoveryTitle title;

  final bool isStale;

  @override
  Widget build(BuildContext context) {
    final strings = SeerrLocalizations.of(context);
    if (isStale) return Text(strings.personQuickStale);
    return FutureBuilder<Result<SessionUser, ServiceFailure>>(
      future: session,
      builder: (context, snapshot) {
        final text = switch (snapshot.data) {
          null => strings.personQuickChecking,
          Err() => strings.personQuickCheckFailed,
          Ok(:final value) =>
            requestBlock(title, value, is4k: false) == null
                ? null
                : strings.personQuickNotPermitted,
        };
        if (text == null) return const SizedBox.shrink();
        return Semantics(liveRegion: true, child: Text(text));
      },
    );
  }
}
