import 'package:flutter_test/flutter_test.dart';
import 'package:seerr/src/adapters/records.dart';

void main() {
  group('the vote average of a title', () {
    test('is read where people voted', () {
      expect(voteRating({'voteAverage': 7.237, 'voteCount': 5}), 7.237);
    });

    test('an average that is a whole number is a double', () {
      final rating = voteRating({'voteAverage': 8, 'voteCount': 5});
      expect(rating, 8.0);
      expect(rating, isA<double>());
    });

    test('exactly 10 is kept', () {
      expect(voteRating({'voteAverage': 10, 'voteCount': 1}), 10.0);
    });

    test('above 10 is not a rating', () {
      expect(voteRating({'voteAverage': 10.5, 'voteCount': 5}), isNull);
    });

    test('an average of 0 is not a rating, whatever the count', () {
      expect(voteRating({'voteAverage': 0, 'voteCount': 5}), isNull);
      expect(voteRating({'voteAverage': 0.0, 'voteCount': 5}), isNull);
    });

    test('a negative average is not a rating', () {
      expect(voteRating({'voteAverage': -1.5, 'voteCount': 5}), isNull);
    });

    test('NaN and infinity are not ratings', () {
      expect(voteRating({'voteAverage': double.nan, 'voteCount': 5}), isNull);
      expect(
        voteRating({'voteAverage': double.infinity, 'voteCount': 5}),
        isNull,
      );
      expect(
        voteRating({'voteAverage': double.negativeInfinity, 'voteCount': 5}),
        isNull,
      );
    });

    test('no vote counted is not a rating', () {
      expect(voteRating({'voteAverage': 7.0, 'voteCount': 0}), isNull);
      expect(voteRating({'voteAverage': 7.0, 'voteCount': -2}), isNull);
    });

    test('a missing count is not a rating', () {
      expect(voteRating({'voteAverage': 7.0}), isNull);
      expect(voteRating({'voteAverage': 7.0, 'voteCount': null}), isNull);
      expect(voteRating({'voteAverage': 7.0, 'voteCount': '5'}), isNull);
      expect(voteRating({'voteAverage': 7.0, 'voteCount': 5.5}), isNull);
    });

    test('a missing or odd average is not a rating', () {
      expect(voteRating({'voteCount': 5}), isNull);
      expect(voteRating({'voteAverage': null, 'voteCount': 5}), isNull);
      expect(voteRating({'voteAverage': '7.0', 'voteCount': 5}), isNull);
    });
  });
}
