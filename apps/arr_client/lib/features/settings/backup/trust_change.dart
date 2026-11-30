/// What an import does to the trust in one service's server, and to who gets
/// its sign-in details (contracts/backup-format.md "Applying an import").
library;

import 'package:core/core.dart';

/// What happens to the sign-in details of an imported service.
enum SignInFate {
  /// The file carries them, and they replace any saved here.
  fromFile,

  /// Those saved here, if any, stay and are sent as the import says.
  kept,

  /// Those saved here are removed: the address is of another server.
  removed,

  /// A new service for which the file carries none.
  none,
}

/// What importing an [InstanceImport] changes of sign-in and trust.
extension TrustChange on InstanceImport {
  bool get _newOrigin => switch (previousUrl) {
    final previous? => isOtherOrigin(previous, url),
    null => false,
  };

  /// What happens to the sign-in details.
  SignInFate get signIn {
    if (hasCredential) return SignInFate.fromFile;
    if (action == ImportAction.add) return SignInFate.none;
    return _newOrigin ? SignInFate.removed : SignInFate.kept;
  }

  /// Whether a certificate is accepted that was not, or for another server.
  bool get addsPin =>
      certPin != null && (certPin != previousCertPin || _newOrigin);

  /// Whether an authority is trusted that was not, or for another server.
  bool get addsAuthority =>
      customCa != null && (customCa != previousCustomCa || _newOrigin);

  /// Whether the user has to heed the certificate trust.
  bool get addsTrust => addsPin || addsAuthority;

  /// Whether the accepted certificate stops being accepted. Without one in the
  /// file, it stays while the server does.
  bool get dropsPin => previousCertPin != null && certPin == null && _newOrigin;

  /// Whether the imported authority is removed.
  bool get dropsAuthority => previousCustomCa != null && customCa == null;

  /// Whether sign-in details saved here are sent to another address of the
  /// same server.
  bool get movesKeptSignIn => previousUrl != null && signIn == SignInFate.kept;
}
