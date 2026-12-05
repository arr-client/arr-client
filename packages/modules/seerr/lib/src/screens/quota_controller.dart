library;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'seerr_source.dart';

final quotaProvider = FutureProvider.autoDispose
    .family<Result<Quota, ServiceFailure>, SeerrSource>(
      (ref, source) => source.guard(source.requests.quota),
    );
