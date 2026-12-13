library;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../adapters/account.dart';
import 'seerr_source.dart';

final accountProvider = FutureProvider.autoDispose
    .family<Result<SeerrAccount, ServiceFailure>, SeerrSource>(
      (ref, source) => source.guard(source.requests.account),
    );
