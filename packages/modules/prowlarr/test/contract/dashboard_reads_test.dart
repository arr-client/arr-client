import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

void main() {
  group('the counts of the service page and the Home tile', () {
    test('are made from reads only: indexers, status, figures', () async {
      final harness = Harness();
      harness.server.routes['GET indexerstats'] = jsonAnswer(
        fixture('indexerstats'),
      );
      final provider = harness.indexers;
      if (provider is! IndexerStatistics) {
        fail('The indexer search of Prowlarr does not offer statistics');
      }

      await succeed(provider.indexers());
      await succeed(
        provider.indexerStatistics(
          from: DateTime.utc(2026, 12, 8),
          to: DateTime.utc(2026, 12, 10),
        ),
      );

      expect(
        harness.server.sent,
        unorderedEquals([
          'GET indexer',
          'GET indexerstatus',
          'GET indexerstats',
        ]),
      );
      for (final request in harness.server.requests) {
        expect(request.body, isNull);
      }
    });
  });
}
