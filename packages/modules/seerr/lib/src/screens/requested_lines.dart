library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/seerr_localizations.dart';
import '../routes.dart';
import 'request_look.dart';

class RequestedLines extends StatelessWidget {
  const RequestedLines({
    required this.instanceId,
    required this.found,
    this.service,
    super.key,
  });

  final String instanceId;

  final TitleRequests found;

  final String? service;

  @override
  Widget build(BuildContext context) {
    final strings = SeerrLocalizations.of(context);
    final lines = [
      for (final is4k in const [false, true])
        if (found.newest(is4k: is4k) case final entry?)
          if (requestLook(
                strings,
                entry.status,
                is4k ? found.availability4k : found.availability,
                forTitle: true,
              )
              case final look?)
            _Line(
              instanceId: instanceId,
              ref: found.ref,
              look: look,
              is4k: is4k,
              requester: serverText(entry.requester),
              service: serverText(service),
            ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: lines,
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({
    required this.instanceId,
    required this.ref,
    required this.look,
    required this.is4k,
    required this.requester,
    required this.service,
  });

  final String instanceId;

  final DiscoveryRef ref;

  final RequestLook look;

  final bool is4k;

  final String? requester;

  final String? service;

  @override
  Widget build(BuildContext context) {
    final strings = SeerrLocalizations.of(context);
    final theme = Theme.of(context);
    final name = requester;
    final place = service;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: MergeSemantics(
        child: Semantics(
          hint: strings.requestedInSeerrOpens,
          child: InkWell(
            onTap: () => unawaited(
              context.push<void>(
                ModuleRoute(
                  instanceId: instanceId,
                  path: titleRefPath(titlePattern, ref),
                ).location,
              ),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      name == null
                          ? strings.requestedInSeerr
                          : strings.requestedInSeerrBy(name),
                      style: theme.textTheme.titleSmall,
                    ),
                    if (place != null) Text(place),
                    const SizedBox(height: 4),
                    RequestStateChip(look, is4k: is4k),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
