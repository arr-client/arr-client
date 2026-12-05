import 'package:core/core.dart';

typedef ServiceAnswers<T> = List<ServiceAnswer<T>>;

final class ServiceAnswer<T> {
  const ServiceAnswer({
    required this.instanceId,
    required this.name,
    required this.loading,
    this.value,
    this.fetchedAt,
    this.failure,
  });

  final String instanceId;

  final String name;

  final bool loading;

  final List<T>? value;

  final DateTime? fetchedAt;

  final ServiceFailure? failure;

  ServiceAnswer<T> reading() => ServiceAnswer(
    instanceId: instanceId,
    name: name,
    loading: true,
    value: value,
    fetchedAt: fetchedAt,
  );

  ServiceAnswer<T> answered(List<T> value, DateTime at) => ServiceAnswer(
    instanceId: instanceId,
    name: name,
    loading: false,
    value: value,
    fetchedAt: at,
  );

  ServiceAnswer<T> failed(ServiceFailure failure) => ServiceAnswer(
    instanceId: instanceId,
    name: name,
    loading: false,
    value: value,
    fetchedAt: fetchedAt,
    failure: failure,
  );
}
