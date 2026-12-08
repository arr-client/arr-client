import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('no fact is empty', () {
    expect(const CandidateFacts().isEmpty, isTrue);
  });

  test('each fact of a movie makes it not empty', () {
    final withFact = <CandidateFacts>[
      const CandidateFacts(runtimeMinutes: 90),
      const CandidateFacts(studio: 'A'),
      const CandidateFacts(certification: 'R'),
      const CandidateFacts(movieStatus: MovieStatus.released),
      const CandidateFacts(genres: ['Drama']),
      const CandidateFacts(rating: 7),
      const CandidateFacts(disambiguation: 'US band'),
      const CandidateFacts(typeLabel: 'Group'),
      const CandidateFacts(trackCount: 12),
    ];

    for (final facts in withFact) {
      expect(facts.isEmpty, isFalse);
    }
  });
}
