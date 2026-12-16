library;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../calendar/service_answer.dart';
import '../../calendar/today.dart';
import 'client_board_data.dart';

final class SpeedSample {
  const SpeedSample.reading(this.at, int this.down, int this.up);

  const SpeedSample.gap(this.at) : down = null, up = null;

  final DateTime at;
  final int? down;
  final int? up;

  bool get isGap => down == null;
}

final class SpeedWindow {
  const SpeedWindow([this.samples = const []]);

  static const span = Duration(minutes: 10);
  static const capacity = 600;

  final List<SpeedSample> samples;

  SpeedWindow add(DateTime at, int down, int up) =>
      _trimmed([...samples, SpeedSample.reading(at, down, up)]);

  SpeedWindow gap(DateTime at) {
    if (samples.isEmpty || samples.last.isGap) return this;
    return _trimmed([...samples, SpeedSample.gap(at)]);
  }

  SpeedWindow _trimmed(List<SpeedSample> list) {
    final newest = list.last.at;
    var kept = [
      for (final sample in list)
        if (newest.difference(sample.at) <= span) sample,
    ];
    if (kept.length > capacity) kept = kept.sublist(kept.length - capacity);
    final first = kept.indexWhere((sample) => !sample.isGap);
    return SpeedWindow(
      first < 0 ? const [] : List.unmodifiable(kept.sublist(first)),
    );
  }

  List<SpeedSample> get readings => [
    for (final sample in samples)
      if (!sample.isGap) sample,
  ];

  bool get ready => readings.length >= 2;

  bool get unreadable => samples.isNotEmpty && samples.last.isGap;

  int get minutes {
    final all = readings;
    if (all.length < 2) return 1;
    final seconds = all.last.at.difference(all.first.at).inSeconds;
    return (seconds / 60).ceil().clamp(1, span.inMinutes);
  }

  int get nowDown => readings.last.down!;

  int get nowUp => readings.last.up!;

  int get peakDown => _peak((sample) => sample.down!);

  int get peakUp => _peak((sample) => sample.up!);

  int get peak => peakDown > peakUp ? peakDown : peakUp;

  int _peak(int Function(SpeedSample) pick) =>
      readings.map(pick).fold(0, (best, value) => value > best ? value : best);
}

final speedWindowProvider = NotifierProvider.autoDispose
    .family<SpeedWindowNotifier, SpeedWindow, String>(SpeedWindowNotifier.new);

class SpeedWindowNotifier extends Notifier<SpeedWindow> {
  SpeedWindowNotifier(this.instanceId);

  final String instanceId;

  Object? _seen;

  @override
  SpeedWindow build() {
    ref.watch(scopeProvider.select((scope) => scope?.profileId));
    final board = clientBoardProvider(instanceId);
    ref.listen(board, (_, answers) => state = _take(state, answers));
    _seen = null;
    return _take(const SpeedWindow(), ref.read(board));
  }

  SpeedWindow _take(
    SpeedWindow window,
    ServiceAnswers<ClientSummary>? answers,
  ) {
    final answer = answers?.firstOrNull;
    if (answer == null) return window;
    if (answer.failure != null) return window.gap(ref.read(clockProvider)());
    final summary = answer.value?.firstOrNull;
    if (summary == null) {
      _seen = null;
      return answer.loading ? const SpeedWindow() : window;
    }
    if (answer.loading || identical(_seen, answer.value)) return window;
    final at = answer.fetchedAt;
    if (at == null) return window;
    _seen = answer.value;
    return window.add(at, summary.downSpeed, summary.upSpeed);
  }
}
