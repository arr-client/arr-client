/// Core's rules of requesting, for the user that the screens have read.
library;

import 'package:core/core.dart';

/// Why the variant of [title] is not offered to [user], or null if it is.
RequestBlock? requestBlock(
  DiscoveryTitle title,
  SessionUser user, {
  required bool is4k,
}) => title.requestBlock(user.permissions, is4k: is4k);

/// Whether anything is to be said about the 4K variant of [title].
bool shows4k(DiscoveryTitle title, SessionUser? user) =>
    title.shows4k(user?.permissions ?? const {});
