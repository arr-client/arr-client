import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import 'app.dart';

void main() {
  const failure = Unreachable();

  testWidgets('says the failure in muted words with a muted icon', (
    tester,
  ) async {
    await tester.pumpWidget(
      testApp(QuietReadFailure(failure: failure, onRetry: () {})),
    );
    final context = tester.element(find.byType(QuietReadFailure));
    final muted = CinemaColors.of(context).textMuted;
    final error = Theme.of(context).colorScheme.error;

    expect(find.textContaining('The server did not answer'), findsOneWidget);
    expect(tester.widget<Text>(find.byType(Text).first).style?.color, muted);
    final icon = tester.widget<Icon>(find.byType(Icon));
    expect(icon.icon, Icons.cloud_off);
    expect(icon.color, muted);
    expect(icon.color, isNot(error));
  });

  testWidgets('a refused sign-in has a lock, not a warning', (tester) async {
    await tester.pumpWidget(
      testApp(
        QuietReadFailure(
          failure: const AuthFailed(authKind: AuthKind.apiKey),
          onRetry: () {},
        ),
      ),
    );
    expect(find.byIcon(Icons.lock_outline), findsOneWidget);
    expect(find.byIcon(Icons.error_outline), findsNothing);
  });

  testWidgets('a name that does not resolve has the cloud', (tester) async {
    await tester.pumpWidget(
      testApp(QuietReadFailure(failure: const DnsFailure(), onRetry: () {})),
    );
    expect(find.byIcon(Icons.cloud_off), findsOneWidget);
    expect(find.byIcon(Icons.info_outline), findsNothing);
  });

  for (final other in <ServiceFailure>[
    const PermissionDenied(),
    const ServerError(statusCode: 500),
    const MalformedResponse(),
    const OutcomeUnknown(),
  ]) {
    testWidgets('${other.runtimeType} has the info mark', (tester) async {
      await tester.pumpWidget(
        testApp(QuietReadFailure(failure: other, onRetry: () {})),
      );
      expect(find.byIcon(Icons.info_outline), findsOneWidget);
      expect(find.byIcon(Icons.cloud_off), findsNothing);
      expect(find.byIcon(Icons.lock_outline), findsNothing);
      expect(find.byIcon(Icons.block), findsNothing);
    });
  }

  testWidgets('a forbidden account is a permission, not a sign-in', (
    tester,
  ) async {
    await tester.pumpWidget(
      testApp(QuietReadFailure(failure: const Forbidden(), onRetry: () {})),
    );
    expect(find.byIcon(Icons.block), findsOneWidget);
    expect(find.byIcon(Icons.lock_outline), findsNothing);
    final text = tester.widget<Text>(find.byType(Text).first).data!;
    expect(text, startsWith('The server does not allow this account'));
    expect(text.toLowerCase(), isNot(contains('sign in')));
    expect(text.toLowerCase(), isNot(contains('sign-in')));
  });

  testWidgets('the heading goes before the reason in one announcement', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      testApp(
        QuietReadFailure(
          failure: failure,
          heading: 'Series could not be read',
          onRetry: () {},
        ),
      ),
    );
    final text = tester.widget<Text>(find.byType(Text).first).data!;
    expect(text, startsWith('Series could not be read\n'));
    final node = tester.getSemantics(find.byType(Text).first);
    expect(node.flagsCollection.isLiveRegion, isTrue);
    handle.dispose();
  });

  testWidgets('Retry is a 48 dp target with the label it is given', (
    tester,
  ) async {
    var retries = 0;
    await tester.pumpWidget(
      testApp(
        QuietReadFailure(
          failure: failure,
          retryLabel: 'Retry books',
          onRetry: () => retries++,
        ),
      ),
    );
    final button = find.widgetWithText(TextButton, 'Retry books');
    expect(tester.getSize(button).height, greaterThanOrEqualTo(48));
    expect(tester.getSize(button).width, greaterThanOrEqualTo(48));
    await tester.tap(button);
    expect(retries, 1);
  });

  testWidgets('plain Retry is the default label', (tester) async {
    await tester.pumpWidget(
      testApp(QuietReadFailure(failure: failure, onRetry: () {})),
    );
    expect(find.text('Retry'), findsOneWidget);
  });

  for (final scale in [1.0, 2.0, 3.0]) {
    testWidgets('fits 320 dp at ${(scale * 100).round()}% text', (
      tester,
    ) async {
      useScreenSize(tester, narrowWidth);
      await tester.pumpWidget(
        testApp(
          SingleChildScrollView(
            child: QuietReadFailure(failure: failure, onRetry: () {}),
          ),
          textScale: scale,
        ),
      );
      expect(tester.takeException(), isNull);
      await expectAccessible(tester);
    });
  }
}
