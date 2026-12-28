library;

import 'dart:math' as math;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/seerr_localizations.dart';
import 'request_look.dart';
import 'standing_look.dart';

StandingLook blockLook(
  SeerrLocalizations strings,
  DiscoveryTitle title,
  RequestBlock block, {
  required bool is4k,
}) {
  final status = is4k ? title.requestStatus4k : title.requestStatus;
  final availability = is4k ? title.availability4k : title.availability;
  final seen = requestLook(strings, status, availability, forTitle: true);
  return switch (block) {
    RequestBlock.notPermitted => (
      tone: ItemState.unmonitored,
      icon: Icons.lock_outline,
      word: strings.stateNotAllowed,
    ),
    RequestBlock.blocklisted => (
      tone: ItemState.unmonitored,
      icon: Icons.block,
      word: strings.stateBlocklisted,
    ),
    RequestBlock.available || RequestBlock.requested => (
      tone: seen!.state,
      icon: seen.icon,
      word: seen.word,
    ),
  };
}

String blockSentence(SeerrLocalizations strings, RequestBlock block) =>
    switch (block) {
      RequestBlock.notPermitted => strings.blockNotPermitted,
      RequestBlock.blocklisted => strings.blockBlocklisted,
      RequestBlock.available => strings.blockAvailable,
      RequestBlock.requested => strings.blockRequested,
    };

class RequestBlockNote extends StatelessWidget {
  const RequestBlockNote({
    required this.title,
    required this.block,
    required this.is4k,
    super.key,
  });

  final DiscoveryTitle title;

  final RequestBlock block;

  final bool is4k;

  @override
  Widget build(BuildContext context) {
    final strings = SeerrLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        StandingChip(blockLook(strings, title, block, is4k: is4k)),
        const SizedBox(height: 8),
        Text(blockSentence(strings, block)),
      ],
    );
  }
}

class FourKChip extends StatelessWidget {
  const FourKChip({super.key});

  @override
  Widget build(BuildContext context) => StateChip(
    tone: ItemState.unmonitored.tone(context),
    icon: Icons.four_k,
    text: SeerrLocalizations.of(context).request4kChip,
  );
}

int quotaLeft(QuotaUsage usage) {
  final limit = usage.limit;
  if (limit == null) return 0;
  return usage.remaining ?? math.max(0, limit - usage.used);
}

String quotaLeftLabel(SeerrLocalizations strings, int left, int? days) =>
    switch (days) {
      null => strings.quotaLeftPlain(left),
      1 => strings.quotaLeftToday(left),
      7 => strings.quotaLeftWeek(left),
      30 => strings.quotaLeftMonth(left),
      final days => strings.quotaLeftDays(left, days),
    };

class RequestQuotaNote extends StatelessWidget {
  const RequestQuotaNote({
    required this.usage,
    required this.chosen,
    super.key,
  });

  final QuotaUsage usage;

  final int chosen;

  static const meterHeight = 8.0;

  static const meterMaxWidth = 360.0;

  @override
  Widget build(BuildContext context) {
    final limit = usage.limit;
    if (limit == null) return const SizedBox.shrink();
    final strings = SeerrLocalizations.of(context);
    final left = quotaLeft(usage);
    final uses = chosen > 0;
    final mayRefuse = left == 0 || chosen > left;
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            quotaLeftLabel(strings, left, usage.days),
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: meterMaxWidth),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(meterHeight / 2),
              child: LinearProgressIndicator(
                value: (left / limit).clamp(0.0, 1.0),
                minHeight: meterHeight,
              ),
            ),
          ),
          if (uses)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Semantics(
                liveRegion: true,
                child: Text(strings.quotaUses(chosen)),
              ),
            ),
          if (mayRefuse)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Semantics(
                liveRegion: true,
                child: Text(strings.quotaMayRefuse),
              ),
            ),
        ],
      ),
    );
  }
}

String requestPlanLine(SeerrLocalizations strings, RequestPlan plan) =>
    switch (plan) {
      RequestPlan.approvedAtOnce => strings.requestPlanApproved,
      RequestPlan.waiting => strings.requestPlanWaiting,
    };
