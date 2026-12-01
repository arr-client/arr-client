/// What an import changes of trust and sign-in (contracts/backup-format.md).
library;

import 'package:arr_client/features/settings/backup/trust_change.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

InstanceImport _import({
  ImportAction action = ImportAction.replace,
  String url = 'https://nas.test/radarr',
  String? previousUrl,
  bool hasCredential = false,
  bool? stored,
  String? certPin,
  String? previousCertPin,
  String? customCa,
  String? previousCustomCa,
}) => InstanceImport(
  id: 'id',
  profileId: 'profile',
  name: 'Films',
  nameInFile: 'Films',
  action: action,
  url: Uri.parse(url),
  previousUrl: previousUrl == null ? null : Uri.parse(previousUrl),
  hasCredential: hasCredential,
  hasStoredCredential: stored ?? action == ImportAction.replace,
  certPin: certPin,
  previousCertPin: previousCertPin,
  customCa: customCa,
  previousCustomCa: previousCustomCa,
);

void main() {
  test('who gets the sign-in details', () {
    expect(_import().signIn, SignInFate.kept);
    expect(_import(hasCredential: true).signIn, SignInFate.fromFile);
    expect(_import(action: ImportAction.add).signIn, SignInFate.none);
    // Nothing is saved to keep or to remove.
    for (final previous in [null, 'https://other.test/radarr']) {
      final open = _import(stored: false, previousUrl: previous);
      expect(open.signIn, SignInFate.none);
      expect(open.movesKeptSignIn, isFalse);
    }
    final path = _import(previousUrl: 'https://nas.test/old');
    expect(path.signIn, SignInFate.kept);
    expect(path.movesKeptSignIn, isTrue);
    for (final other in [
      'http://nas.test/radarr',
      'https://other.test/radarr',
      'https://nas.test:8443/radarr',
    ]) {
      final moved = _import(previousUrl: other);
      expect(moved.signIn, SignInFate.removed, reason: other);
      expect(moved.movesKeptSignIn, isFalse);
    }
  });

  test('trust is added by what is new, or for another server', () {
    expect(_import(certPin: 'a').addsPin, isTrue);
    expect(_import(certPin: 'a', previousCertPin: 'b').addsPin, isTrue);
    expect(_import(certPin: 'a', previousCertPin: 'a').addsTrust, isFalse);
    expect(_import(customCa: 'a').addsAuthority, isTrue);
    expect(_import(customCa: 'a', previousCustomCa: 'a').addsTrust, isFalse);
    final moved = _import(
      previousUrl: 'https://other.test/radarr',
      certPin: 'a',
      previousCertPin: 'a',
      customCa: 'b',
      previousCustomCa: 'b',
    );
    expect(moved.addsPin, isTrue);
    expect(moved.addsAuthority, isTrue);
  });

  test('trust is dropped as the import drops it', () {
    // A pin stays while the server does; an authority does not stay.
    final same = _import(previousCertPin: 'a', previousCustomCa: 'b');
    expect(same.dropsPin, isFalse);
    expect(same.dropsAuthority, isTrue);
    final moved = _import(
      previousUrl: 'https://other.test/radarr',
      previousCertPin: 'a',
    );
    expect(moved.dropsPin, isTrue);
    expect(moved.addsTrust, isFalse);
  });
}
