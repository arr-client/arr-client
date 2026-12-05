library;

import 'package:core/core.dart';

enum SignInFate { fromFile, kept, removed, none }

extension TrustChange on InstanceImport {
  bool get _newOrigin => switch (previousUrl) {
    final previous? => isOtherOrigin(previous, url),
    null => false,
  };

  SignInFate get signIn {
    if (hasCredential) return SignInFate.fromFile;
    if (!hasStoredCredential) return SignInFate.none;
    return _newOrigin ? SignInFate.removed : SignInFate.kept;
  }

  bool get addsPin =>
      certPin != null && (certPin != previousCertPin || _newOrigin);

  bool get addsAuthority =>
      customCa != null && (customCa != previousCustomCa || _newOrigin);

  bool get addsTrust => addsPin || addsAuthority;

  bool get dropsPin => previousCertPin != null && certPin == null && _newOrigin;

  bool get dropsAuthority => previousCustomCa != null && customCa == null;

  bool get movesKeptSignIn => previousUrl != null && signIn == SignInFate.kept;
}
