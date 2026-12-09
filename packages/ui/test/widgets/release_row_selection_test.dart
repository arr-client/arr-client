import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/text_fits.dart';
import 'package:ui/ui.dart';

import 'app.dart';

const _release = Release(
  guid: 'g',
  indexerId: 1,
  indexer: 'Example',
  title: 'Some.Release-GRP',
  protocol: DownloadProtocol.torrent,
  size: 1,
  ageHours: 1,
  rawJson: {},
);

Widget _row({
  ReleaseSelection? selection,
  GrabMark? mark,
  VoidCallback? onGrab,
}) => SingleChildScrollView(
  child: ReleaseRow(
    release: _release,
    mark: mark,
    unknownNote: 'Unknown',
    onGrab: onGrab,
    selection: selection,
  ),
);

void main() {
  testWidgets('shows the grab button without a selection', (tester) async {
    await tester.pumpWidget(testApp(_row(onGrab: () {})));

    expect(find.text('Grab'), findsOneWidget);
    expect(find.byType(Checkbox), findsNothing);
  });

  testWidgets('shows a checkbox in place of the grab button', (tester) async {
    final changes = <bool>[];
    await tester.pumpWidget(
      testApp(
        _row(
          onGrab: () {},
          selection: ReleaseSelection(selected: false, onChanged: changes.add),
        ),
      ),
    );

    expect(find.text('Grab'), findsNothing);
    await tester.tap(find.byType(Checkbox));
    await tester.pump();
    expect(changes, [true]);
  });

  testWidgets('names the checkbox by its release for a screen reader', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      testApp(
        _row(selection: ReleaseSelection(selected: true, onChanged: (_) {})),
      ),
    );

    final node = tester.getSemantics(
      find.bySemanticsLabel('Select: Some.Release-GRP'),
    );

    expect(
      node,
      isSemantics(
        label: 'Select: Some.Release-GRP',
        hasCheckedState: true,
        isChecked: true,
        hasEnabledState: true,
        isEnabled: true,
        hasTapAction: true,
      ),
    );
    semantics.dispose();
  });

  testWidgets('shows why a release cannot be selected, and disables it', (
    tester,
  ) async {
    await tester.pumpWidget(
      testApp(
        _row(
          selection: const ReleaseSelection(
            selected: false,
            onChanged: null,
            note: 'Not in a batch',
          ),
        ),
      ),
    );

    expect(find.text('Not in a batch'), findsOneWidget);
    expect(tester.widget<Checkbox>(find.byType(Checkbox)).onChanged, isNull);
  });

  testWidgets('keeps the status of a release that is sending or sent', (
    tester,
  ) async {
    await tester.pumpWidget(
      testApp(
        _row(
          mark: GrabMark.accepted,
          selection: ReleaseSelection(selected: false, onChanged: (_) {}),
        ),
      ),
    );

    expect(find.text('Grab accepted'), findsOneWidget);
    expect(find.byType(Checkbox), findsNothing);
  });

  testWidgets('fits 320 dp at 300% text, with a long note', (tester) async {
    useSmallScreen(tester);
    await tester.pumpWidget(
      testApp(
        _row(
          selection: const ReleaseSelection(
            selected: false,
            onChanged: null,
            note:
                'An earlier grab of this is of unknown outcome. Grab it alone '
                'to repeat it.',
          ),
        ),
        textScale: 3,
      ),
    );

    expect(tester.takeException(), isNull);
    expectTextFits(find.byType(RichText));
    await expectAccessibleTargets(tester);
  });
}
