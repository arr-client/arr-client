library;

import 'package:core/core.dart';

RequestBlock? requestBlock(
  DiscoveryTitle title,
  SessionUser user, {
  required bool is4k,
}) => title.requestBlock(user.permissions, is4k: is4k);

bool shows4k(DiscoveryTitle title, SessionUser? user) =>
    title.shows4k(user?.permissions ?? const {});
