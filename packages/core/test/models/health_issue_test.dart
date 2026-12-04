import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

HealthIssue _issue(String message) =>
    HealthIssue(source: 'Check', level: HealthLevel.error, message: message);

void main() {
  group('messageKey', () {
    for (final key in [
      'DownloadClientStatusCheckAllClientMessage',
      'IndexerRssHealthCheckNoAvailableIndexers',
      'RootFolderCheckSingleMessage',
    ]) {
      test('is the message when it is the key $key', () {
        expect(_issue(key).messageKey, key);
      });
    }

    for (final sentence in [
      'All download clients are unavailable due to failures',
      'Unable to communicate with qb. Name does not resolve (qb:8080)',
      'Check',
      'No indexers',
      'redacted-311',
      '',
    ]) {
      test('is null for the sentence "$sentence"', () {
        expect(_issue(sentence).messageKey, isNull);
      });
    }
  });
}
