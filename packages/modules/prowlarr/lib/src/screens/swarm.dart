library;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/prowlarr_localizations.dart';
import 'result_kind.dart';

const deadSeeders = 0;

const fewSeedersMax = 4;

const wellSeededMin = fewSeedersMax + 1;

enum Swarm { dead, few, healthy }

Swarm? swarmOf(Release release) {
  if (release.protocol == DownloadProtocol.usenet) return null;
  final seeders = release.seeders;
  if (seeders == null || seeders < deadSeeders) return null;
  if (seeders == deadSeeders) return Swarm.dead;
  if (seeders <= fewSeedersMax) return Swarm.few;
  return Swarm.healthy;
}

extension SwarmLook on Swarm {
  String word(ProwlarrLocalizations strings) => switch (this) {
    Swarm.dead => strings.swarmDead,
    Swarm.few => strings.swarmFew,
    Swarm.healthy => strings.swarmHealthy,
  };

  IconData get icon => switch (this) {
    Swarm.dead => Icons.error_outline,
    Swarm.few => Icons.warning_amber,
    Swarm.healthy => Icons.check_circle,
  };

  StateTone tone(BuildContext context) {
    final colors = ItemStateColors.ofContext(context);
    return switch (this) {
      Swarm.dead => colors.missing,
      Swarm.few => colors.needsAttention,
      Swarm.healthy => colors.downloaded,
    };
  }
}

class SwarmRow extends StatelessWidget {
  const SwarmRow({required this.swarm, required this.child, super.key});

  final Swarm? swarm;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final look = swarm;
    if (look == null) return child;
    final tone = look.tone(context);
    return StateAccent.toned(
      tone: tone,
      child: Material(
        color: tone.container,
        child: Padding(
          padding: const EdgeInsetsDirectional.only(
            start: StateAccent.barWidth + 8,
            end: 8,
          ),
          child: child,
        ),
      ),
    );
  }
}

class SwarmChip extends StatelessWidget {
  const SwarmChip(this.swarm, {super.key});

  final Swarm swarm;

  @override
  Widget build(BuildContext context) => StateChip(
    tone: swarm.tone(context),
    icon: swarm.icon,
    text: swarm.word(ProwlarrLocalizations.of(context)),
  );
}

class ResultBadges extends StatelessWidget {
  const ResultBadges({required this.kind, required this.swarm, super.key});

  final ResultKind? kind;

  final Swarm? swarm;

  @override
  Widget build(BuildContext context) {
    final kind = this.kind;
    final swarm = this.swarm;
    if (kind == null && swarm == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            if (kind != null) ResultKindTile(kind),
            if (swarm != null) SwarmChip(swarm),
          ],
        ),
      ),
    );
  }
}
