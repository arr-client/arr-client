import 'download_state.dart';

final class DownloadProgress {
  const DownloadProgress({
    required this.instanceId,
    required this.hash,
    required this.progress,
    required this.downSpeed,
    required this.state,
    this.infohashV1,
    this.eta,
  }) : assert(progress >= 0 && progress <= 1, 'progress is from 0 to 1');

  static double progressFrom(num reported) =>
      reported.isNaN ? 0 : reported.clamp(0, 1).toDouble();

  final String instanceId;

  final String hash;

  final String? infohashV1;

  final double progress;

  final int downSpeed;

  final Duration? eta;

  final DownloadState state;
}
