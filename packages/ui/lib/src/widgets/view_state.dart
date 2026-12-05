import 'package:core/core.dart';

sealed class ViewState<T> {
  const ViewState();
}

final class ViewLoading<T> extends ViewState<T> {
  const ViewLoading();
}

final class ViewError<T> extends ViewState<T> {
  const ViewError(this.failure);

  final ServiceFailure failure;
}

final class ViewData<T> extends ViewState<T> {
  const ViewData(this.value, {this.staleness});

  final T value;

  final Staleness? staleness;
}

final class Staleness {
  const Staleness({required this.fetchedAt, this.failure});

  final DateTime fetchedAt;

  final ServiceFailure? failure;
}
