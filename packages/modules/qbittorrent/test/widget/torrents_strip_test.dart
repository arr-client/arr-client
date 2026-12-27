import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qbittorrent/qbittorrent_module.dart';
import 'package:ui/testing/text_fits.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';

const _location = '/instances/i1/qbittorrent/torrents';

class _Server {
  _Server(this.answer);

  Answer Function(int rid) answer;

  Completer<Answer>? gate;

  final paths = <String>[];

  final rids = <int>[];

  late final FakeHttp http = FakeHttp((request) {
    paths.add(request.path);
    rids.add(int.parse(request.query['rid']!.single));
    return answer(rids.last);
  });

  late final ServiceHttpClient client = _Gated(this);
}

class _Gated implements ServiceHttpClient {
  _Gated(this.server);

  final _Server server;

  @override
  Future<Answer> send(ServiceRequest request) async {
    if (server.gate case final gate?) await gate.future;
    return server.http.send(request);
  }
}

Map<String, Object?> _editedCopy(
  String version,
  String name,
  Map<String, Object?> state,
) {
  final data = maindata(version, name);
  final server = Map<String, Object?>.of(
    data['server_state']! as Map<String, Object?>,
  )..addAll(state);
  return {...data, 'server_state': server};
}

Future<void> _open(
  WidgetTester tester,
  _Server server, {
  Size size = const Size(400, 3000),
  double textScale = 1,
  ThemeData? theme,
  bool settle = true,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final instance = context(server.client);
  final module = QbittorrentModule();
  final router = GoRouter(
    initialLocation: _location,
    routes: [
      for (final screen in module.routes())
        GoRoute(
          path: '/instances/:instanceId/${screen.path}',
          builder: (context, state) => screen.builder(context, instance, {
            ...state.pathParameters,
            ...state.uri.queryParameters,
          }),
        ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp.router(
        theme: theme ?? ArrTheme.light(),
        localizationsDelegates: const [
          QbittorrentLocalizations.delegate,
          ...uiLocalizationsDelegates,
        ],
        routerConfig: router,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
      ),
    ),
  );
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
  }
}

Color _badgeColor(WidgetTester tester) {
  final box = tester.widget<DecoratedBox>(
    find.byKey(const ValueKey('torrents-connection')),
  );
  return (box.decoration as BoxDecoration).color!;
}

void main() {
  for (final version in ['4.4.5', '5.3.1']) {
    group('connection on the $version board', () {
      final cases =
          <
            (
              String,
              String,
              String,
              IconData,
              StateTone Function(ItemStateColors),
              String?,
            )
          >[
            (
              'maindata_disconnected.json',
              'disconnected',
              'Disconnected',
              Icons.link_off,
              (c) => c.missing,
              'qBittorrent has no connection; torrents cannot download or '
                  'seed.',
            ),
            (
              'maindata_states.json',
              'firewalled',
              'Firewalled',
              Icons.shield_outlined,
              (c) => c.needsAttention,
              'qBittorrent is firewalled; other peers may not be able '
                  'to reach it, so torrents may download and seed '
                  'slowly.',
            ),
            (
              'maindata_states.json?connected',
              'connected',
              'Connected',
              Icons.link,
              (c) => c.downloaded,
              null,
            ),
            (
              'maindata_full.json',
              'unknown',
              'Connection not reported',
              Icons.help_outline,
              (c) => c.unmonitored,
              null,
            ),
          ];
      for (final (file, name, word, icon, tone, meaning) in cases) {
        testWidgets(
          'shows $name with its word, icon and colour${file.endsWith("?connected") ? " (edited copy of a recorded fixture)" : ""}',
          (tester) async {
            final server = _Server(
              (_) => json(
                file.endsWith('?connected')
                    ? _editedCopy(
                        version,
                        file.replaceFirst('?connected', ''),
                        {'connection_status': 'connected'},
                      )
                    : maindata(version, file),
              ),
            );
            await _open(tester, server);

            final badge = find.byKey(const ValueKey('torrents-connection'));
            expect(
              find.descendant(of: badge, matching: find.text(word)),
              findsOneWidget,
            );
            expect(
              find.descendant(of: badge, matching: find.byIcon(icon)),
              findsOneWidget,
            );
            final colors = ItemStateColors.ofContext(
              tester.element(find.byKey(const ValueKey('torrents-connection'))),
            );
            expect(_badgeColor(tester), tone(colors).container);
            if (meaning == null) {
              expect(
                find.byKey(const ValueKey('torrents-meaning')),
                findsNothing,
              );
            } else {
              expect(find.text(meaning), findsOneWidget);
            }
            expect(server.paths.toSet(), {'api/v2/sync/maindata'});
          },
        );
      }
    });
  }

  group('speeds and limits', () {
    testWidgets(
      'shows the speeds and the limits as numbers (edited copy of a recorded fixture)',
      (tester) async {
        final server = _Server(
          (_) => json(
            _editedCopy('5.3.1', 'maindata_states.json', {
              'connection_status': 'connected',
              'dl_info_speed': 4404019,
              'up_info_speed': 122880,
              'dl_rate_limit': 10485760,
              'up_rate_limit': 0,
            }),
          ),
        );
        await _open(tester, server);

        expect(find.text('Down 4.2 MiB/s (limit 10.0 MiB/s)'), findsOneWidget);
        expect(find.text('Up 120.0 KiB/s (no limit)'), findsOneWidget);
        final colors = ItemStateColors.ofContext(
          tester.element(find.byKey(const ValueKey('torrents-connection'))),
        );
        expect(
          tester.widget<Icon>(find.byIcon(Icons.arrow_downward)).color,
          colors.downloading.accent,
        );
        expect(
          tester.widget<Icon>(find.byIcon(Icons.arrow_upward)).color,
          colors.downloaded.accent,
        );
      },
    );

    testWidgets('says no limit when the server reports none', (tester) async {
      await _open(
        tester,
        _Server((_) => json(maindata('4.4.5', 'maindata_states.json'))),
      );

      expect(find.text('Down 0 B/s (no limit)'), findsOneWidget);
      expect(find.text('Up 0 B/s (no limit)'), findsOneWidget);
    });

    testWidgets(
      'reads one plain sentence for TalkBack (edited copy of a recorded fixture)',
      (tester) async {
        final semantics = tester.ensureSemantics();
        await _open(
          tester,
          _Server(
            (_) => json(
              _editedCopy('5.3.1', 'maindata_states.json', {
                'connection_status': 'connected',
                'dl_info_speed': 4404019,
                'up_info_speed': 122880,
              }),
            ),
          ),
        );

        expect(
          find.bySemanticsLabel('Connected. Down 4.2 MiB/s, up 120.0 KiB/s'),
          findsOneWidget,
        );
        expect(find.bySemanticsLabel(RegExp('^Down ')), findsNothing);
        final node = tester.getSemantics(
          find.bySemanticsLabel('Connected. Down 4.2 MiB/s, up 120.0 KiB/s'),
        );
        expect(node.flagsCollection.isLiveRegion, isFalse);
        semantics.dispose();
      },
    );

    testWidgets(
      'updates with the poll and asks for nothing else (edited copies of a recorded fixture)',
      (tester) async {
        final server = _Server(
          (rid) => json(
            _editedCopy('5.3.1', 'maindata_states.json', {
              'connection_status': 'connected',
              'dl_info_speed': rid == 0 ? 1048576 : 2097152,
            }),
          ),
        );
        await _open(tester, server);
        expect(find.textContaining('Down 1.0 MiB/s'), findsOneWidget);

        await tester.pump(const Duration(seconds: 4));
        await tester.pump();

        expect(find.textContaining('Down 2.0 MiB/s'), findsOneWidget);
        expect(server.paths.toSet(), {'api/v2/sync/maindata'});
      },
    );
  });

  group('honest states', () {
    testWidgets('is hidden while the first read is loading', (tester) async {
      final server = _Server(
        (_) => json(maindata('5.3.1', 'maindata_states.json')),
      );
      final gate = Completer<Answer>();
      server.gate = gate;
      await _open(tester, server, settle: false);
      await tester.pump();

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.byKey(const ValueKey('torrents-connection')), findsNothing);
      gate.complete(ok('', type: null));
      server.gate = null;
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('torrents-connection')), findsOne);
    });

    testWidgets(
      'is hidden when the server sent no server state (edited copy of a recorded fixture)',
      (tester) async {
        final data = {...maindata('5.3.1', 'maindata_full.json')}
          ..remove('server_state');
        await _open(tester, _Server((_) => json(data)));

        expect(find.byType(FilterChip), findsWidgets);
        expect(find.byKey(const ValueKey('torrents-connection')), findsNothing);
        expect(find.textContaining('Down '), findsNothing);
      },
    );

    testWidgets(
      'keeps the last read with its age when a read fails (edited copy of a recorded fixture)',
      (tester) async {
        final server = _Server(
          (_) => json(
            _editedCopy('5.3.1', 'maindata_disconnected.json', {
              'dl_info_speed': 1048576,
            }),
          ),
        );
        await _open(tester, server);
        expect(find.text('Disconnected'), findsOneWidget);
        final colors = ItemStateColors.ofContext(
          tester.element(find.byKey(const ValueKey('torrents-connection'))),
        );
        expect(_badgeColor(tester), colors.missing.container);

        server.answer = (_) => error(const Unreachable());
        await tester.tap(find.text('Refresh'));
        await tester.pumpAndSettle();

        expect(find.text('As read less than a minute ago'), findsOneWidget);
        expect(find.textContaining('Down 1.0 MiB/s'), findsOneWidget);
        expect(find.text('Disconnected'), findsOneWidget);
        expect(_badgeColor(tester), colors.unmonitored.container);
        expect(find.byKey(const ValueKey('torrents-meaning')), findsNothing);
      },
    );
  });

  group('the list below', () {
    testWidgets(
      'stays lazy with the strip above it (edited copy of a recorded fixture)',
      (tester) async {
        final data = maindata('5.3.1', 'maindata_states.json');
        final template =
            (data['torrents']! as Map<String, Object?>).values.first!
                as Map<String, Object?>;
        final many = {
          ...data,
          'torrents': {
            for (var i = 0; i < 300; i++)
              'abcdef${'$i'.padLeft(34, '0')}': {
                ...template,
                'name': 'Item $i',
              },
          },
        };
        await _open(
          tester,
          _Server((_) => json(many)),
          size: const Size(400, 2400),
        );

        expect(find.byKey(const ValueKey('torrents-connection')), findsOne);
        expect(find.textContaining('Item ').evaluate().length, greaterThan(0));
        expect(find.textContaining('Item ').evaluate().length, lessThan(40));
      },
    );
  });

  group('with no torrents (edited copies of recorded fixtures)', () {
    Map<String, Object?> none(String file, [Map<String, Object?>? state]) => {
      ..._editedCopy('5.3.1', file, state ?? const {}),
      'torrents': <String, Object?>{},
    };

    const emptyMessage = 'Nothing is downloading right now.';

    testWidgets('a disconnected client shows the red strip and the message', (
      tester,
    ) async {
      await _open(
        tester,
        _Server((_) => json(none('maindata_disconnected.json'))),
      );

      expect(find.text('Disconnected'), findsOneWidget);
      expect(find.text(emptyMessage), findsOneWidget);
      final colors = ItemStateColors.ofContext(
        tester.element(find.byKey(const ValueKey('torrents-connection'))),
      );
      expect(_badgeColor(tester), colors.missing.container);
      expect(find.byKey(const ValueKey('torrents-meaning')), findsOneWidget);
    });

    testWidgets('a connected client shows the strip and the message', (
      tester,
    ) async {
      await _open(
        tester,
        _Server(
          (_) => json(
            none('maindata_states.json', {'connection_status': 'connected'}),
          ),
        ),
      );

      expect(find.text('Connected'), findsOneWidget);
      expect(find.text(emptyMessage), findsOneWidget);
    });

    testWidgets('a server with no server state shows only the message', (
      tester,
    ) async {
      final data = {...none('maindata_full.json')}..remove('server_state');
      await _open(tester, _Server((_) => json(data)));

      expect(find.text(emptyMessage), findsOneWidget);
      expect(find.byKey(const ValueKey('torrents-connection')), findsNothing);
    });

    testWidgets('a failed read after an empty list is grey with its age', (
      tester,
    ) async {
      final server = _Server((_) => json(none('maindata_disconnected.json')));
      await _open(tester, server);
      server.answer = (_) => error(const Unreachable());
      await tester.fling(find.byType(ListView), const Offset(0, 500), 1000);
      await tester.pumpAndSettle();

      expect(find.text('As read less than a minute ago'), findsOneWidget);
      expect(
        find.text('qBittorrent listed no torrents when it was last read.'),
        findsOneWidget,
      );
      expect(find.text(emptyMessage), findsNothing);
      final colors = ItemStateColors.ofContext(
        tester.element(find.byKey(const ValueKey('torrents-connection'))),
      );
      expect(_badgeColor(tester), colors.unmonitored.container);
      expect(find.byKey(const ValueKey('torrents-meaning')), findsNothing);
    });

    testWidgets('fits 320 dp at 3.0 x text in true black', (tester) async {
      final semantics = tester.ensureSemantics();
      await _open(
        tester,
        _Server((_) => json(none('maindata_disconnected.json'))),
        size: const Size(320, 2000),
        textScale: 3,
        theme: ArrTheme.dark(trueBlack: true),
      );

      expect(find.text(emptyMessage), findsOneWidget);
      expectTextFits(find.byType(RichText));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      expect(tester.takeException(), isNull);
      semantics.dispose();
    });
  });

  group('layout and access', () {
    final scales = [for (var i = 0; i <= 8; i++) 1.0 + i * 0.25];
    for (final (name, theme) in [
      ('light', ArrTheme.light()),
      ('dark', ArrTheme.dark()),
      ('true black', ArrTheme.dark(trueBlack: true)),
    ]) {
      for (final scale in scales) {
        testWidgets(
          'fits 320 dp at $scale x text in the $name theme (edited copy of a recorded fixture)',
          (tester) async {
            final semantics = tester.ensureSemantics();
            final server = _Server(
              (_) => json(
                _editedCopy('4.4.5', 'maindata_disconnected.json', {
                  'dl_info_speed': 4404019,
                  'up_info_speed': 122880,
                  'dl_rate_limit': 10485760,
                  'up_rate_limit': 5242880,
                }),
              ),
            );
            await _open(
              tester,
              server,
              size: const Size(320, 20000),
              textScale: scale,
              theme: theme,
            );
            server.answer = (_) => error(const Unreachable());
            await tester.tap(find.text('Refresh'));
            await tester.pumpAndSettle();

            expectTextFits(
              find.descendant(
                of: find.byKey(const ValueKey('torrents-connection')),
                matching: find.byType(RichText),
              ),
            );
            expectTextFits(find.textContaining('Down '));
            expectTextFits(find.textContaining('Up '));
            expectTextFits(find.textContaining('As read'));
            await expectLater(
              tester,
              meetsGuideline(androidTapTargetGuideline),
            );
            await expectLater(
              tester,
              meetsGuideline(labeledTapTargetGuideline),
            );
            await expectLater(tester, meetsGuideline(textContrastGuideline));
            expect(tester.takeException(), isNull);
            semantics.dispose();
          },
        );
      }

      testWidgets('shows the meaning of a firewall in the $name theme', (
        tester,
      ) async {
        await _open(
          tester,
          _Server((_) => json(maindata('4.4.5', 'maindata_states.json'))),
          size: const Size(320, 20000),
          textScale: 3,
          theme: theme,
        );

        expectTextFits(find.byKey(const ValueKey('torrents-meaning')));
        expect(tester.takeException(), isNull);
      });
    }
  });
}
