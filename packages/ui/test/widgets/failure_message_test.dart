import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import 'app.dart';

void main() {
  testWidgets('a long version and minimum fit at 320dp and 300% text', (
    tester,
  ) async {
    useSmallScreen(tester);
    await tester.pumpWidget(
      testApp(
        Builder(
          builder: (context) => SingleChildScrollView(
            child: Text(
              failureMessage(
                context,
                const UnsupportedVersion(
                  version: '1.17.2.4511-nightly.20260101.abcdef0123456789',
                  minimum: '1.17.2.4511',
                ),
              ),
            ),
          ),
        ),
        textScale: 3,
      ),
    );

    expect(tester.takeException(), isNull);
    expect(find.textContaining('1.17.2.4511 or later'), findsOneWidget);
  });

  testWidgets('every failure has its own message', (tester) async {
    await tester.pumpWidget(testApp(const SizedBox()));
    final context = tester.element(find.byType(SizedBox));
    const certificate = CertificateInfo(sha256: '00');
    const failures = <ServiceFailure>[
      Unreachable(),
      Unreachable(networkNotCovered: true),
      DnsFailure(),
      CertificateUntrusted(certificate),
      CertificateChanged(certificate),
      AuthFailed(),
      Forbidden(),
      WrongService(),
      ProxyInterception(),
      Redirected(),
      HostRejected(),
      UnsupportedVersion(minimum: '1.5'),
      WritesRefused(),
      PermissionDenied(),
      NotFound(),
      Conflict(),
      Validation([]),
      ServerError(),
      MalformedResponse(),
      OutcomeUnknown(),
    ];

    final messages = {
      for (final failure in failures) failureMessage(context, failure),
    };

    expect(messages, hasLength(failures.length));
  });

  testWidgets('includes what the server or module said', (tester) async {
    await tester.pumpWidget(testApp(const SizedBox()));
    final context = tester.element(find.byType(SizedBox));
    String message(ServiceFailure failure) => failureMessage(context, failure);

    expect(
      message(AuthFailed(hint: (_) => 'The address may be banned.')),
      endsWith('\nThe address may be banned.'),
    );
    expect(
      message(const Redirected(host: 'login.example.test')),
      contains('login.example.test'),
    );
    expect(
      message(const UnsupportedVersion(version: '3.2', minimum: '4.0')),
      allOf(contains('3.2'), contains('4.0')),
    );
    expect(message(const UnsupportedVersion(minimum: '4.0')), contains('4.0'));
    expect(
      message(const Unreachable(networkNotCovered: true)),
      allOf(
        startsWith(message(const Unreachable())),
        contains('hotspot or USB tether'),
      ),
    );
    expect(
      message(const Conflict(['Series is being moved'])),
      endsWith(':\nSeries is being moved'),
    );
    expect(
      message(const Validation(['Path is taken', 'Tag is unknown'])),
      endsWith(':\nPath is taken\nTag is unknown'),
    );
    expect(message(const ServerError(statusCode: 503)), contains('error 503.'));
    expect(
      message(
        const ServerError(
          statusCode: 500,
          message: 'All providers are throttled',
        ),
      ),
      allOf(contains('error 500.'), endsWith('\nAll providers are throttled')),
    );
    expect(
      message(const ServerError(message: 'Boom')),
      allOf(contains('reported an error.'), endsWith('\nBoom')),
    );
  });

  testWidgets('a rejected credential names what the service uses', (
    tester,
  ) async {
    await tester.pumpWidget(testApp(const SizedBox()));
    final context = tester.element(find.byType(SizedBox));
    String message(AuthKind? kind) =>
        failureMessage(context, AuthFailed(authKind: kind));

    expect(message(AuthKind.apiKey), contains('API key'));
    expect(message(AuthKind.apiKey), isNot(contains('token')));
    expect(message(AuthKind.userPassword), contains('user name or password'));
    expect(message(AuthKind.mediaServerAccount), contains('account'));
    for (final kind in [...AuthKind.values, null]) {
      expect(message(kind), contains('Edit the service'));
      expect(message(kind), isNot(contains('token or login')));
    }
  });
}
