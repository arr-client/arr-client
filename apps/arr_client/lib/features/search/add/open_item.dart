import 'package:core/core.dart';

import '../../../app/navigation/locations.dart';

String? itemLocation(ActiveInstance? instance, ItemRef ref, String title) {
  final library = instance?.capability(CapabilityKind.library);
  if (library == null) return null;
  try {
    return library.detailRoute(ref).location;
  } on UnimplementedError {
    return itemPlaceholderLocation(ref.instanceId, title);
  }
}
