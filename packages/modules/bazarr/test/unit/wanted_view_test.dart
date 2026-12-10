import 'package:bazarr/src/screens/wanted_view.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

SubtitleWant _want(int id, List<SubtitleLanguage> missing) => SubtitleWant(
  media: SubtitleMedia.movie(id),
  title: 'T$id',
  missing: missing,
);

const _en = SubtitleLanguage(code: 'en');
const _fr = SubtitleLanguage(code: 'fr');
const _de = SubtitleLanguage(code: 'de', hi: true);
const _it = SubtitleLanguage(code: 'it', forced: true);

Future<Result<void, ServiceFailure>> _answer(Result<void, ServiceFailure> r) =>
    Future.value(r);

List<SearchOutcome> _outcomes(SearchRun run) => [
  for (final step in run.steps) step.outcome,
];

void main() {
  group('what a wanted entry lacks', () {
    test('is missing when one plain language is lacking', () {
      expect(wantedKindOf(_want(1, [_de, _en])), WantedKind.missing);
    });

    test(
      'is extras only when every language is forced or hearing impaired',
      () {
        expect(wantedKindOf(_want(1, [_de, _it])), WantedKind.extrasOnly);
      },
    );

    test('is none when nothing is listed', () {
      expect(wantedKindOf(_want(1, [])), WantedKind.none);
    });
  });

  group('the limits of one run', () {
    test('counts one request per language', () {
      expect(
        requestCount([
          _want(1, [_en, _fr]),
          _want(2, [_de]),
        ]),
        3,
      );
    });

    test('allows 10 titles and no more', () {
      final selected = [
        for (var id = 0; id < 9; id++) _want(id, [_en]),
      ];

      expect(canAdd(selected, _want(99, [_en])), isTrue);
      expect(
        canAdd([
          ...selected,
          _want(98, [_en]),
        ], _want(99, [_en])),
        isFalse,
      );
    });

    test('allows 20 requests and no more', () {
      final selected = [
        _want(1, [_en, _fr, _de, _it, _en, _fr, _de, _it, _en, _fr]),
        _want(2, [_en, _fr, _de, _it, _en, _fr, _de, _it]),
      ];

      expect(requestCount(selected), 18);
      expect(canAdd(selected, _want(3, [_en, _fr])), isTrue);
      expect(canAdd(selected, _want(3, [_en, _fr, _de])), isFalse);
    });

    test('does not add a title with nothing to search', () {
      expect(canAdd(const [], _want(1, [])), isFalse);
    });
  });

  group('a run', () {
    SearchRun planned(List<SubtitleWant> wants, {Set<int> held = const {}}) =>
        SearchRun(
          planSearch(wants, held: (media) => held.contains(media.radarrId)),
        );

    test('sends one request at a time in order, each once', () async {
      final run = planned([
        _want(1, [_en, _fr]),
        _want(2, [_de]),
      ]);
      final asked = <String>[];
      var running = 0;
      var most = 0;

      await run.run((step) async {
        running++;
        most = running > most ? running : most;
        asked.add('${step.want.title}:${step.language.code}');
        await Future<void>.delayed(Duration.zero);
        running--;
        return const Ok(null);
      });

      expect(asked, ['T1:en', 'T1:fr', 'T2:de']);
      expect(most, 1);
      expect(_outcomes(run), everyElement(SearchOutcome.requested));
      expect(run.done, isTrue);
      expect(run.stopped, isFalse);
    });

    test('goes on after a refusal', () async {
      final run = planned([
        _want(1, [_en, _fr]),
      ]);
      var calls = 0;

      await run.run(
        (step) =>
            _answer(calls++ == 0 ? const Err(Validation([])) : const Ok(null)),
      );

      expect(_outcomes(run), [SearchOutcome.refused, SearchOutcome.requested]);
      expect(run.stopped, isFalse);
    });

    test(
      'stops at a request with no answer and never sends it again',
      () async {
        final run = planned([
          _want(1, [_en, _fr]),
          _want(2, [_de]),
        ]);
        final asked = <String>[];

        await run.run((step) {
          asked.add('${step.want.title}:${step.language.code}');
          return _answer(
            asked.length == 2 ? const Err(OutcomeUnknown()) : const Ok(null),
          );
        });

        expect(asked, ['T1:en', 'T1:fr']);
        expect(_outcomes(run), [
          SearchOutcome.requested,
          SearchOutcome.noAnswer,
          SearchOutcome.notSent,
        ]);
        expect(run.stopped, isTrue);
        expect(run.done, isTrue);
      },
    );

    test('stops at a failure that may have been sent', () async {
      final run = planned([
        _want(1, [_en, _fr]),
      ]);

      await run.run((step) => _answer(const Err(ServerError())));

      expect(_outcomes(run), [SearchOutcome.noAnswer, SearchOutcome.notSent]);
    });

    test('stops at a failure that sent nothing and names it', () async {
      final run = planned([
        _want(1, [_en, _fr]),
      ]);

      await run.run((step) => _answer(const Err(AuthFailed())));

      expect(_outcomes(run), [SearchOutcome.notSent, SearchOutcome.notSent]);
      expect(run.steps.first.failure, isA<AuthFailed>());
      expect(run.steps.last.failure, isNull);
    });

    test('leaves out a title held by an earlier request', () async {
      final run = planned(
        [
          _want(1, [_en]),
          _want(2, [_fr]),
        ],
        held: {1},
      );
      final asked = <String>[];

      await run.run((step) {
        asked.add(step.want.title);
        return _answer(const Ok(null));
      });

      expect(asked, ['T2']);
      expect(_outcomes(run), [SearchOutcome.leftOut, SearchOutcome.requested]);
    });

    test('leaves out a request the sender refuses to start', () async {
      final run = planned([
        _want(1, [_en]),
        _want(2, [_fr]),
      ]);
      Future<Result<void, ServiceFailure>>? send(SearchStep step) =>
          step.want.title == 'T1' ? null : _answer(const Ok(null));

      await run.run(send);

      expect(_outcomes(run), [SearchOutcome.leftOut, SearchOutcome.requested]);
    });

    test('stops after the request under way and marks the rest', () async {
      final run = planned([
        _want(1, [_en, _fr]),
        _want(2, [_de]),
      ]);
      final asked = <String>[];

      await run.run((step) async {
        asked.add(step.language.code);
        run.stop();
        return const Ok(null);
      });

      expect(asked, ['en']);
      expect(_outcomes(run), [
        SearchOutcome.requested,
        SearchOutcome.stopped,
        SearchOutcome.stopped,
      ]);
      expect(run.userStopped, isTrue);
      expect(run.done, isTrue);
    });

    test(
      'keeps the outcome of a request with no answer after a stop',
      () async {
        final run = planned([
          _want(1, [_en, _fr]),
        ]);

        await run.run((step) async {
          run.stop();
          return const Err(OutcomeUnknown());
        });

        expect(_outcomes(run), [SearchOutcome.noAnswer, SearchOutcome.notSent]);
      },
    );

    test('counts what was answered while it runs', () async {
      final run = planned([
        _want(1, [_en, _fr]),
      ]);
      final seen = <int>[];
      run.addListener(() => seen.add(run.answered));

      await run.run((step) => _answer(const Ok(null)));

      expect(seen, contains(0));
      expect(run.answered, 2);
      expect(run.count(SearchOutcome.requested), 2);
    });
  });
}
