import 'result.dart';
import 'service_failure.dart';

typedef ServiceResult<T> = Future<Result<T, ServiceFailure>>;
