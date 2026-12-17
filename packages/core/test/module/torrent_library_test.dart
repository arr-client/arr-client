import 'package:core/core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

class _Library implements TorrentLibrary {
  const _Library();

  @override
  bool get configured => true;

  @override
  bool get complete => true;

  @override
  bool get failed => false;

  @override
  bool? inQueue(Iterable<String> hashes) => false;

  @override
  Widget? line(BuildContext context, Iterable<String> hashes) => null;
}

void main() {
  testWidgets(
    'without a scope the builder gets a library that claims nothing',
    (tester) async {
      TorrentLibrary? seen;
      await tester.pumpWidget(
        TorrentLibraryHost(
          builder: (context, library) {
            seen = library;
            return const SizedBox.shrink();
          },
        ),
      );

      expect(seen?.configured, isFalse);
      expect(seen?.complete, isFalse);
      expect(seen?.failed, isFalse);
      expect(seen?.inQueue(['a']), isNull);
    },
  );

  testWidgets('with a scope the builder gets what the scope hosts', (
    tester,
  ) async {
    TorrentLibrary? seen;
    await tester.pumpWidget(
      TorrentLibraryScope(
        host: (context, builder) => builder(context, const _Library()),
        child: TorrentLibraryHost(
          builder: (context, library) {
            seen = library;
            return const SizedBox.shrink();
          },
        ),
      ),
    );

    expect(seen?.configured, isTrue);
  });
}
