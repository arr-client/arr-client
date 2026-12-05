import '../module/result.dart';
import '../module/service_failure.dart';
import 'active_instance.dart';

final class InstanceResult<R> {
  const InstanceResult(this.instance, [this.result]);

  final ActiveInstance instance;

  final Result<R, ServiceFailure>? result;
}

final class Aggregate<R> {
  const Aggregate(this.parts);

  final List<InstanceResult<R>> parts;

  bool get isComplete => parts.every((part) => part.result != null);

  List<(ActiveInstance, R)> get values => [
    for (final part in parts)
      if (part.result case Ok(:final value)) (part.instance, value),
  ];

  List<(ActiveInstance, ServiceFailure)> get failures => [
    for (final part in parts)
      if (part.result case Err(:final error)) (part.instance, error),
  ];
}
