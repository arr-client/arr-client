import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

void main() {
  const below = {recordedVersion: 1, bookshelfVersion: 0};
  for (final version in [recordedVersion, bookshelfVersion]) {
    group('the book files of $version', () {
      test('count the files below the quality cutoff as recorded', () async {
        final recorded = records('bookfile_author_1', version);
        final harness = Harness();
        harness.server
          ..authors.first['id'] = recorded.first['authorId']
          ..bookFiles.clear()
          ..bookFiles.addAll(recorded);
        final author = authorRef(recorded.first['authorId']! as int);

        final files = await ok(harness.library.files(author));

        expect(files, hasLength(recorded.length));
        final flagged = recorded.where(
          (file) => file['qualityCutoffNotMet'] == true,
        );
        expect(files.belowCutoff, flagged.length);
        expect(files.belowCutoff, below[version]);
        expect(
          files
              .where((file) => file.qualityCutoffNotMet)
              .map((file) => file.id),
          flagged.map((file) => file['id']),
        );
      });

      test('read a missing flag as not below, never as a guess', () async {
        final recorded = records('bookfile_author_1', version);
        for (final file in recorded) {
          file.remove('qualityCutoffNotMet');
        }
        final harness = Harness();
        harness.server
          ..authors.first['id'] = recorded.first['authorId']
          ..bookFiles.clear()
          ..bookFiles.addAll(recorded);

        final files = await ok(
          harness.library.files(authorRef(recorded.first['authorId']! as int)),
        );

        expect(files.belowCutoff, 0);
      });
    });
  }
}
