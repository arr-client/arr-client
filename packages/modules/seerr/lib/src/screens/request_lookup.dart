library;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../adapters/board.dart';
import '../adapters/discovery.dart';
import 'requested_lines.dart';

final class SeerrRequestLookup extends SeerrRequestBoard
    implements RequestLookup {
  SeerrRequestLookup(super.context, super.feed, {super.sends})
    : _titles = SeerrDiscoveryAdapter(context),
      _instanceId = context.instance.id;

  final SeerrDiscoveryAdapter _titles;

  final String _instanceId;

  @override
  ServiceResult<TitleRequests> requestsOf(DiscoveryRef ref) =>
      _titles.requestsOf(ref);

  @override
  Widget requestLines(TitleRequests found, {String? service}) =>
      RequestedLines(instanceId: _instanceId, found: found, service: service);
}
