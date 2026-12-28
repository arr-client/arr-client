import 'dart:async';
import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/testing/text_fits.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';
import 'support.dart';

const _movie = 'seerr/titles/movie/155';
const _series = 'seerr/titles/series/1100';
const _asking = 'request?is4k=false';
const _asking4k = 'request?is4k=true';

const _waits = 'A manager will look at this first.';
const _approvesAtOnce =
    'This is approved as soon as you send it, so it can start downloading.';
const _mayRefuse = 'Seerr decides when you send, and may say no.';

Map<String, Object?> _usage({
  int used = 0,
  int? limit,
  int? remaining,
  int? days = 7,
}) => {
  'days': ?days,
  'limit': limit ?? 0,
  'used': used,
  'remaining': ?remaining,
  'restricted': false,
};

Answer _quota(Map<String, Object?> movie, [Map<String, Object?>? series]) =>
    json({'movie': movie, 'tv': series ?? _usage(limit: 3, remaining: 1)});

HeldServer _server({
  String me = 'auth_me_member',
  Map<String, Object?>? mediaInfo,
  Answer? quota,
}) {
  final answer = quota ?? _quota(_usage(used: 2, limit: 5, remaining: 3));
  return HeldServer()
    ..set('GET api/v1/auth/me', ok(fixture(me)))
    ..set('GET api/v1/user/2/quota', answer)
    ..set('GET api/v1/user/1/quota', answer)
    ..set(
      'GET api/v1/movie/155',
      json({...recorded('movie_credits'), 'mediaInfo': mediaInfo}),
    )
    ..set(
      'GET api/v1/tv/1100',
      json({...recorded('tv'), 'name': 'A series', 'mediaInfo': null}),
    );
}

Map<String, Object?> _info(int status, {int? request, bool is4k = false}) => {
  'id': 4,
  'status': is4k ? 1 : status,
  'status4k': is4k ? status : 1,
  'requests': [
    if (request != null) {'id': 1, 'status': request, 'is4k': is4k},
  ],
};

Future<void> _open(
  WidgetTester tester,
  HeldServer server, {
  String at = _movie,
  String ask = _asking,
  Size size = const Size(400, 3000),
  double textScale = 1,
  Brightness brightness = Brightness.light,
  bool trueBlack = false,
  bool followsPlatform = false,
  RecordingArtwork? artwork,
}) async {
  await openSeerr(
    tester,
    server,
    at: '$at/$ask',
    size: size,
    textScale: textScale,
    brightness: brightness,
    trueBlack: trueBlack,
    followsPlatform: followsPlatform,
    artwork: artwork,
  );
}

Finder _chip(String word) => find.widgetWithText(StateChip, word);

void _expectChip(
  WidgetTester tester,
  String word,
  ItemState state,
  IconData icon,
) {
  final chip = tester.widget<StateChip>(_chip(word));
  final tone = state.tone(tester.element(_chip(word)));
  expect(chip.tone.container, tone.container, reason: word);
  expect(chip.tone.onContainer, tone.onContainer, reason: word);
  expect(chip.tone.accent, tone.accent, reason: word);
  expect(chip.icon, icon, reason: word);
}

LinearProgressIndicator _meter(WidgetTester tester) => tester
    .widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator));

Finder _images() => find.byType(Image);

class _CountingHttp extends HttpOverrides {
  int clients = 0;

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    clients++;
    return super.createHttpClient(context);
  }
}

ImageProvider<Object> _unwrap(ImageProvider<Object> provider) {
  var current = provider;
  while (current is ResizeImage) {
    current = current.imageProvider;
  }
  return current;
}

List<ImageProvider<Object>> _providers(WidgetTester tester) {
  final found = <ImageProvider<Object>>[];
  void visit(Element element) {
    final widget = element.widget;
    if (widget is Image) found.add(_unwrap(widget.image));
    if (widget is FadeInImage) {
      found
        ..add(_unwrap(widget.placeholder))
        ..add(_unwrap(widget.image));
    }
    if (widget is DecoratedBox) {
      final decoration = widget.decoration;
      if (decoration is BoxDecoration && decoration.image != null) {
        found.add(_unwrap(decoration.image!.image));
      }
    }
    element.visitChildren(visit);
  }

  tester.binding.rootElement!.visitChildren(visit);
  return found;
}

void _expectWhole(Finder text) {
  expect(text, findsOneWidget);
  expectTextFits(text);
  final paragraph = _paragraphOf(text);
  final plain = paragraph.text.toPlainText();
  expect(paragraph.maxLines, isNull, reason: '"$plain" has a line limit');
  expect(paragraph.didExceedMaxLines, isFalse, reason: '"$plain" is cut off');
  expect(paragraph.overflow, isNot(TextOverflow.ellipsis), reason: plain);
  expect(plain, isNot(contains('…')), reason: plain);
}

RenderParagraph _paragraphOf(Finder text) =>
    find
            .descendant(of: text, matching: find.byType(RichText))
            .evaluate()
            .single
            .renderObject!
        as RenderParagraph;

List<SemanticsNode> _spoken(WidgetTester tester, String words) {
  final found = <SemanticsNode>[];
  void visit(SemanticsNode node) {
    if (node.label.contains(words)) found.add(node);
    node.visitChildren((child) {
      visit(child);
      return true;
    });
  }

  visit(tester.getSemantics(find.byType(Scaffold).first));
  return found;
}

bool _isLive(SemanticsNode node) =>
    node.getSemanticsData().flagsCollection.isLiveRegion;

void main() {
  group('the header', () {
    testWidgets('shows the poster and backdrop of the title', (tester) async {
      final artwork = RecordingArtwork(on: true);
      await _open(tester, _server(), artwork: artwork);

      expect(find.byType(TitleHeader), findsOneWidget);
      final header = tester.widget<TitleHeader>(find.byType(TitleHeader));
      expect(header.backdrop, isNotNull);
      expect(header.poster, isNotNull);
      expect(header.title, recorded('movie_credits')['title']);
      expect(
        find.text(recorded('movie_credits')['title']! as String),
        findsWidgets,
      );
      expect(find.text('Movie · 2008'), findsOneWidget);
      expect(
        artwork.asked.map((image) => image.type),
        containsAll([MediaImageType.fanart, MediaImageType.poster]),
      );
      expect(_images(), findsWidgets);
    });

    testWidgets('names the ultra HD version in a chip, not a bare heading', (
      tester,
    ) async {
      await _open(tester, _server(me: 'auth_me_admin'), ask: _asking4k);

      expect(
        find.descendant(
          of: find.byType(TitleHeader),
          matching: find.widgetWithText(StateChip, 'Ultra HD (4K)'),
        ),
        findsOneWidget,
      );
      expect(find.text('4K'), findsNothing);
      expect(find.text('Standard'), findsNothing);
    });

    testWidgets('the standard version has no ultra HD chip', (tester) async {
      await _open(tester, _server());

      expect(find.text('Ultra HD (4K)'), findsNothing);
      expect(find.text('Standard'), findsNothing);
    });

    testWidgets('with artwork off it asks for no picture at all', (
      tester,
    ) async {
      final http = _CountingHttp();
      final before = HttpOverrides.current;
      HttpOverrides.global = http;
      addTearDown(() => HttpOverrides.global = before);
      final artwork = RecordingArtwork(on: false);

      await _open(tester, _server(), artwork: artwork);

      expect(
        tester.widget<TitleHeader>(find.byType(TitleHeader)).backdrop,
        isNull,
      );
      expect(_providers(tester), isEmpty);
      expect(find.byType(FadeInImage), findsNothing);
      expect(http.clients, 0);
      expect(find.text('Movie · 2008'), findsOneWidget);
    });

    testWidgets('is not drawn while the title is read or when it fails', (
      tester,
    ) async {
      final server = _server();
      final router = await openSeerr(tester, server);
      final read = server.held['GET api/v1/movie/155'] = Completer<void>();
      unawaited(router.push('/instances/i1/$_movie/$_asking'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(TitleHeader), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsWidgets);
      read.complete();
      await settle(tester);
      expect(find.byType(TitleHeader), findsOneWidget);

      final broken = _server()
        ..set('GET api/v1/movie/155', unsent(const Unreachable()));
      await _open(tester, broken);
      expect(find.byType(TitleHeader), findsNothing);
      expect(find.text('Retry'), findsWidgets);
      expect(filledButton('Request movie'), findsNothing);
    });

    testWidgets('stays, with the button off, when a refresh fails', (
      tester,
    ) async {
      final server = _server();
      await _open(tester, server);
      expect(filledEnabled(tester, 'Request movie'), isTrue);

      server.set('GET api/v1/movie/155', unsent(const Unreachable()));
      await tapOn(tester, find.byTooltip('Refresh'));

      expect(find.byType(StaleNotice), findsOneWidget);
      expect(find.byType(TitleHeader), findsOneWidget);
      expect(filledEnabled(tester, 'Request movie'), isFalse);
    });
  });

  group('why nothing is offered', () {
    testWidgets('available is green with a check, and not an error', (
      tester,
    ) async {
      await _open(tester, _server(mediaInfo: _info(5)));

      _expectChip(
        tester,
        'Available',
        ItemState.downloaded,
        Icons.check_circle,
      );
      expect(find.text('This is already available.'), findsOneWidget);
      expect(find.byType(FilledButton), findsNothing);
      expect(
        tester.widget<StateChip>(_chip('Available')).tone.container,
        isNot(
          ItemState.missing.tone(tester.element(_chip('Available'))).container,
        ),
      );
    });

    testWidgets('available stays green when an older request was declined', (
      tester,
    ) async {
      await _open(tester, _server(mediaInfo: _info(5, request: 3)));

      _expectChip(
        tester,
        'Available',
        ItemState.downloaded,
        Icons.check_circle,
      );
      expect(_chip('Declined'), findsNothing);
    });

    testWidgets('partly available is the partial tone', (tester) async {
      await _open(tester, _server(mediaInfo: _info(4, request: 2)));

      _expectChip(
        tester,
        'Partly available',
        ItemState.partial,
        Icons.incomplete_circle,
      );
      expect(find.text('This is already available.'), findsOneWidget);
    });

    testWidgets('requested and waiting is amber with a clock', (tester) async {
      await _open(tester, _server(mediaInfo: _info(2, request: 1)));

      _expectChip(
        tester,
        'Waiting for approval',
        ItemState.needsAttention,
        Icons.schedule,
      );
      expect(find.text('This has already been requested.'), findsOneWidget);
      expect(find.byType(FilledButton), findsNothing);
    });

    testWidgets('requested and approved is the downloading tone', (
      tester,
    ) async {
      await _open(tester, _server(mediaInfo: _info(3, request: 2)));

      _expectChip(
        tester,
        'Approved',
        ItemState.downloading,
        Icons.thumb_up_outlined,
      );
      expect(find.text('This has already been requested.'), findsOneWidget);
    });

    testWidgets('a request that failed is not painted as available', (
      tester,
    ) async {
      await _open(tester, _server(mediaInfo: _info(2, request: 4)));

      _expectChip(tester, 'Failed', ItemState.missing, Icons.error_outline);
      expect(find.text('This has already been requested.'), findsOneWidget);
    });

    testWidgets('blocklisted is grey with a stop sign', (tester) async {
      await _open(tester, _server(mediaInfo: _info(6)));

      _expectChip(tester, 'Blocklisted', ItemState.unmonitored, Icons.block);
      expect(
        find.text('The server blocks requests for this title.'),
        findsOneWidget,
      );
      expect(find.byType(FilledButton), findsNothing);
    });

    testWidgets('not permitted is grey with a lock', (tester) async {
      await _open(tester, _server(), ask: _asking4k);

      _expectChip(
        tester,
        'Not allowed',
        ItemState.unmonitored,
        Icons.lock_outline,
      );
      expect(find.text('Your account may not request this.'), findsOneWidget);
      expect(find.byType(FilledButton), findsNothing);
    });

    testWidgets('the 4K version says its own state', (tester) async {
      await _open(
        tester,
        _server(me: 'auth_me_admin', mediaInfo: _info(5, is4k: true)),
        ask: _asking4k,
      );

      _expectChip(
        tester,
        'Available',
        ItemState.downloaded,
        Icons.check_circle,
      );
      expect(find.text('Ultra HD (4K)'), findsOneWidget);
    });

    for (final (name, status, request, word, state, icon) in [
      (
        'partly available',
        4,
        2,
        'Partly available',
        ItemState.partial,
        Icons.incomplete_circle,
      ),
      (
        'requested and waiting',
        2,
        1,
        'Waiting for approval',
        ItemState.needsAttention,
        Icons.schedule,
      ),
      (
        'requested and approved',
        3,
        2,
        'Approved',
        ItemState.downloading,
        Icons.thumb_up_outlined,
      ),
      (
        'a request that failed',
        2,
        4,
        'Failed',
        ItemState.missing,
        Icons.error_outline,
      ),
      (
        'blocklisted',
        6,
        null,
        'Blocklisted',
        ItemState.unmonitored,
        Icons.block,
      ),
    ]) {
      testWidgets('the 4K version, $name, says its own state', (tester) async {
        await _open(
          tester,
          _server(
            me: 'auth_me_admin',
            mediaInfo: _info(status, request: request, is4k: true),
          ),
          ask: _asking4k,
        );

        _expectChip(tester, word, state, icon);
        expect(find.text('Ultra HD (4K)'), findsOneWidget);
        expect(find.byType(FilledButton), findsNothing);
      });
    }

    testWidgets('offers the form again when only the other version is there', (
      tester,
    ) async {
      await _open(tester, _server(mediaInfo: _info(5, is4k: true)));

      expect(_chip('Available'), findsNothing);
      expect(filledEnabled(tester, 'Request movie'), isTrue);
    });
  });

  group('the quota', () {
    testWidgets('says how many requests are left this week, with a meter', (
      tester,
    ) async {
      await _open(tester, _server());

      expect(find.text('3 requests left this week'), findsOneWidget);
      expect(_meter(tester).value, closeTo(0.6, 1e-9));
      expect(find.text('Movie requests'), findsNothing);
      expect(find.textContaining('used'), findsNothing);
      expect(find.text(_mayRefuse), findsNothing);
      expect(filledEnabled(tester, 'Request movie'), isTrue);
    });

    testWidgets('says one in the singular', (tester) async {
      await _open(
        tester,
        _server(quota: _quota(_usage(used: 4, limit: 5, remaining: 1))),
      );

      expect(find.text('1 request left this week'), findsOneWidget);
      expect(_meter(tester).value, closeTo(0.2, 1e-9));
    });

    testWidgets('names the period the server counts over', (tester) async {
      for (final (days, words) in [
        (30, '3 requests left this month'),
        (1, '3 requests left today'),
        (14, '3 requests left in 14 days'),
        (null, '3 requests left'),
      ]) {
        await _open(
          tester,
          _server(
            quota: _quota(_usage(used: 2, limit: 5, remaining: 3, days: days)),
          ),
        );
        expect(find.text(words), findsOneWidget, reason: '$days');
      }
    });

    testWidgets('is hidden when the limit is unlimited', (tester) async {
      await _open(
        tester,
        _server(quota: _quota(_usage(used: 9, limit: 0, remaining: 0))),
      );

      expect(find.textContaining('requests left'), findsNothing);
      expect(find.textContaining('No requests left'), findsNothing);
      expect(find.byType(LinearProgressIndicator), findsNothing);
      expect(find.text(_mayRefuse), findsNothing);
      expect(filledEnabled(tester, 'Request movie'), isTrue);
    });

    testWidgets('is hidden when the quota cannot be read', (tester) async {
      await _open(tester, _server(quota: answered(500, '{}')));

      expect(find.textContaining('left'), findsNothing);
      expect(find.byType(LinearProgressIndicator), findsNothing);
      expect(filledEnabled(tester, 'Request movie'), isTrue);
    });

    testWidgets('says none are left, keeps the button and never says no', (
      tester,
    ) async {
      await _open(tester, _server(quota: ok(fixture('quota_exhausted'))));

      expect(find.text('No requests left this week'), findsOneWidget);
      expect(_meter(tester).value, 0);
      expect(find.text(_mayRefuse), findsOneWidget);
      expect(filledEnabled(tester, 'Request movie'), isTrue);
    });

    testWidgets('reckons from the limit when the server gives no remainder', (
      tester,
    ) async {
      await _open(tester, _server(quota: _quota(_usage(used: 1, limit: 4))));

      expect(find.text('3 requests left this week'), findsOneWidget);
      expect(_meter(tester).value, closeTo(0.75, 1e-9));
    });

    testWidgets('believes the remainder the server gives', (tester) async {
      await _open(
        tester,
        _server(quota: _quota(_usage(used: 1, limit: 5, remaining: 2))),
      );

      expect(find.text('2 requests left this week'), findsOneWidget);
      expect(_meter(tester).value, closeTo(0.4, 1e-9));
    });

    testWidgets('believes a remainder of none the server gives', (
      tester,
    ) async {
      await _open(
        tester,
        _server(quota: _quota(_usage(used: 1, limit: 5, remaining: 0))),
      );

      expect(find.text('No requests left this week'), findsOneWidget);
      expect(_meter(tester).value, 0);
    });

    testWidgets('does not believe a remainder below none', (tester) async {
      await _open(
        tester,
        _server(quota: _quota(_usage(used: 1, limit: 5, remaining: -3))),
      );

      expect(find.text('4 requests left this week'), findsOneWidget);
    });

    testWidgets('the meter is a share below full at one under the limit', (
      tester,
    ) async {
      await _open(
        tester,
        _server(quota: _quota(_usage(used: 1, limit: 4, remaining: 3))),
      );

      expect(_meter(tester).value, closeTo(0.75, 1e-9));
      expect(find.text('3 requests left this week'), findsOneWidget);
    });

    testWidgets('reads the recorded Jellyseerr and Overseerr quota', (
      tester,
    ) async {
      for (final product in [Product.jellyseerr, Product.overseerr]) {
        await _open(tester, _server(quota: ok(fixture('quota_used', product))));
        expect(
          find.text('No requests left this week'),
          findsOneWidget,
          reason: product.label,
        );
        expect(_meter(tester).value, 0, reason: product.label);
        expect(find.text(_mayRefuse), findsOneWidget, reason: product.label);
      }
    });

    testWidgets('the meter never goes past full', (tester) async {
      await _open(
        tester,
        _server(quota: _quota(_usage(limit: 4, remaining: 9))),
      );

      expect(_meter(tester).value, 1);
    });

    testWidgets('the meter is full at the limit and empty past it', (
      tester,
    ) async {
      await _open(
        tester,
        _server(quota: _quota(_usage(limit: 4, remaining: 4))),
      );
      expect(_meter(tester).value, 1);
      expect(find.text('4 requests left this week'), findsOneWidget);

      await _open(tester, _server(quota: _quota(_usage(used: 9, limit: 4))));
      expect(_meter(tester).value, 0);
      expect(find.text('No requests left this week'), findsOneWidget);
      expect(find.text(_mayRefuse), findsOneWidget);
    });

    testWidgets('a movie never says how many it uses', (tester) async {
      await _open(tester, _server());

      expect(find.textContaining('This uses'), findsNothing);
    });

    testWidgets('the 4K version shows the same quota', (tester) async {
      await _open(tester, _server(me: 'auth_me_admin'), ask: _asking4k);

      expect(find.text('3 requests left this week'), findsOneWidget);
    });

    testWidgets('a series says what the seasons chosen use', (tester) async {
      await _open(tester, _server(), at: _series);

      expect(find.text('1 request left this week'), findsOneWidget);
      expect(find.textContaining('This uses'), findsNothing);
      expect(filledEnabled(tester, 'Choose seasons'), isFalse);

      await tapOn(tester, find.text('Season 1'));
      expect(find.text('This uses 1 of them.'), findsOneWidget);
      expect(find.text(_mayRefuse), findsNothing);
      expect(filledEnabled(tester, 'Request 1 season'), isTrue);

      await tapOn(tester, find.text('All seasons'));
      expect(find.text('This uses 2 of them.'), findsOneWidget);
      expect(find.text('This uses 1 of them.'), findsNothing);
      expect(find.text(_mayRefuse), findsOneWidget);
      expect(filledEnabled(tester, 'Request 2 seasons'), isTrue);

      await tapOn(tester, find.text('All seasons'));
      expect(find.textContaining('This uses'), findsNothing);
      expect(filledEnabled(tester, 'Choose seasons'), isFalse);
    });

    testWidgets('a series with room for every season never says no', (
      tester,
    ) async {
      await _open(
        tester,
        _server(
          quota: _quota(
            _usage(limit: 5, remaining: 5),
            _usage(limit: 4, used: 1, remaining: 3),
          ),
        ),
        at: _series,
      );

      expect(find.text('3 requests left this week'), findsOneWidget);
      await tapOn(tester, find.text('All seasons'));
      expect(find.text('This uses 2 of them.'), findsOneWidget);
      expect(find.text(_mayRefuse), findsNothing);
    });

    testWidgets('a series with no limit shows nothing about it', (
      tester,
    ) async {
      await _open(
        tester,
        _server(quota: _quota(_usage(limit: 5), _usage(limit: 0))),
        at: _series,
      );

      await tapOn(tester, find.text('All seasons'));
      expect(find.textContaining('This uses'), findsNothing);
      expect(find.textContaining('left'), findsNothing);
    });
  });

  group('what will happen', () {
    testWidgets('a member waits for a manager', (tester) async {
      await _open(tester, _server());

      expect(find.text(_waits), findsOneWidget);
      expect(find.text(_approvesAtOnce), findsNothing);
    });

    testWidgets('a manager is approved at once', (tester) async {
      await _open(tester, _server(me: 'auth_me_admin'));

      expect(find.text(_approvesAtOnce), findsOneWidget);
      expect(find.text(_waits), findsNothing);
    });

    testWidgets('never names Radarr, Sonarr or Seerr', (tester) async {
      for (final (me, at) in [
        ('auth_me_member', _movie),
        ('auth_me_admin', _movie),
        ('auth_me_member', _series),
        ('auth_me_admin', _series),
      ]) {
        await _open(tester, _server(me: me), at: at);
        final said = [
          for (final element in find.byType(Text).evaluate())
            (element.widget as Text).data ?? '',
        ];
        final plans = said.where(
          (line) => line == _waits || line == _approvesAtOnce,
        );
        expect(plans, hasLength(1), reason: '$me $at');
        expect(plans.single, isNot(contains('Seerr')), reason: '$me $at');
        expect(said.join('\n'), isNot(contains('Radarr')), reason: '$me $at');
        expect(said.join('\n'), isNot(contains('Sonarr')), reason: '$me $at');
      }
    });

    testWidgets('the 4K version of a manager is approved at once', (
      tester,
    ) async {
      await _open(tester, _server(me: 'auth_me_admin'), ask: _asking4k);

      expect(find.text(_approvesAtOnce), findsOneWidget);
    });
  });

  group('the button', () {
    testWidgets('is on with room, off while seasons are unchosen', (
      tester,
    ) async {
      await _open(tester, _server());
      expect(filledEnabled(tester, 'Request movie'), isTrue);

      await _open(tester, _server(), at: _series);
      expect(filledEnabled(tester, 'Choose seasons'), isFalse);
      await tapOn(tester, find.text('Season 2'));
      expect(filledEnabled(tester, 'Request 1 season'), isTrue);
    });

    testWidgets('is at least 48 dp high and wide', (tester) async {
      await _open(tester, _server());

      final size = tester.getSize(filledButton('Request movie'));
      expect(size.height, greaterThanOrEqualTo(48));
      expect(size.width, greaterThanOrEqualTo(48));
      final handle = tester.ensureSemantics();
      final node = tester.getSemantics(filledButton('Request movie'));
      expect(node.rect.height, greaterThanOrEqualTo(48));
      expect(node.rect.width, greaterThanOrEqualTo(48));
      handle.dispose();
    });
  });

  group('large text and dark themes at 320 dp', () {
    for (final (name, brightness, trueBlack) in [
      ('light', Brightness.light, false),
      ('dark', Brightness.dark, false),
      ('true black', Brightness.dark, true),
    ]) {
      for (var step = 0; step <= 8; step++) {
        final scale = 1 + step * 0.25;
        testWidgets('a movie holds at text $scale, $name', (tester) async {
          await _open(
            tester,
            _server(me: 'auth_me_admin'),
            size: const Size(320, 8000),
            textScale: scale,
            brightness: brightness,
            trueBlack: trueBlack,
            ask: _asking4k,
            artwork: RecordingArtwork(on: true),
          );

          expect(tester.takeException(), isNull);
          expectTextFits(find.text('Ultra HD (4K)'));
          _expectWhole(find.text('3 requests left this week'));
          _expectWhole(find.text(_approvesAtOnce));
          expectTextFits(find.byType(FilledButton));
        });

        testWidgets('a series holds at text $scale, $name', (tester) async {
          await _open(
            tester,
            _server(),
            at: _series,
            size: const Size(320, 8000),
            textScale: scale,
            brightness: brightness,
            trueBlack: trueBlack,
          );
          await tapOn(tester, find.text('All seasons'));

          expect(tester.takeException(), isNull);
          _expectWhole(find.text('1 request left this week'));
          _expectWhole(find.text('This uses 2 of them.'));
          _expectWhole(find.text(_mayRefuse));
          _expectWhole(find.text(_waits));
        });

        testWidgets('a title that is there holds at text $scale, $name', (
          tester,
        ) async {
          await _open(
            tester,
            _server(mediaInfo: _info(2, request: 1)),
            size: const Size(320, 8000),
            textScale: scale,
            brightness: brightness,
            trueBlack: trueBlack,
          );

          expect(tester.takeException(), isNull);
          _expectWhole(find.text('Waiting for approval'));
          _expectWhole(find.text('This has already been requested.'));
        });
      }
    }
  });

  group('for a screen reader', () {
    testWidgets('reads the title, the state, the quota, the plan, the button', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _open(tester, _server(), size: const Size(400, 3000));

      final title = tester.getTopLeft(
        find.text(recorded('movie_credits')['title']! as String).first,
      );
      final quota = tester.getTopLeft(find.text('3 requests left this week'));
      final plan = tester.getTopLeft(find.text(_waits));
      final button = tester.getTopLeft(filledButton('Request movie'));
      expect(title.dy, lessThan(quota.dy));
      expect(quota.dy, lessThan(plan.dy));
      expect(plan.dy, lessThan(button.dy));

      expect(
        find.bySemanticsLabel(RegExp('3 requests left this week')),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel(RegExp(_waits)), findsOneWidget);
      handle.dispose();
    });

    testWidgets('a series is read seasons, then what they use, then the plan', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _open(tester, _server(), at: _series);
      await tapOn(tester, find.text('All seasons'));

      final season = tester.getTopLeft(find.text('Season 2'));
      final quota = tester.getTopLeft(find.text('1 request left this week'));
      final uses = tester.getTopLeft(find.text('This uses 2 of them.'));
      final plan = tester.getTopLeft(find.text(_waits));
      expect(season.dy, lessThan(quota.dy));
      expect(quota.dy, lessThan(uses.dy));
      expect(uses.dy, lessThan(plan.dy));
      handle.dispose();
    });

    testWidgets('the meter is not read out as a percentage', (tester) async {
      final handle = tester.ensureSemantics();
      await _open(tester, _server());

      var meters = 0;
      void visit(SemanticsNode node) {
        final data = node.getSemanticsData();
        if (data.value.contains('%')) meters++;
        node.visitChildren((child) {
          visit(child);
          return true;
        });
      }

      visit(tester.getSemantics(find.byType(Scaffold).first));
      expect(meters, 0);
      handle.dispose();
    });

    testWidgets('the state chip says its state in words', (tester) async {
      final handle = tester.ensureSemantics();
      await _open(tester, _server(mediaInfo: _info(5)));

      expect(find.bySemanticsLabel(RegExp('Available')), findsWidgets);
      expect(
        find.bySemanticsLabel(RegExp('This is already available.')),
        findsOneWidget,
      );
      expect(
        tester.getTopLeft(_chip('Available')).dy,
        lessThan(tester.getTopLeft(find.text('This is already available.')).dy),
      );
      expect(
        tester.getTopLeft(find.text('Movie · 2008')).dy,
        lessThan(tester.getTopLeft(_chip('Available')).dy),
      );
      expectColourNotAlone(tester);
      handle.dispose();
    });

    testWidgets('the cost of the seasons is announced as it changes', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _open(tester, _server(), at: _series);
      await tapOn(tester, find.text('All seasons'));

      final uses = _spoken(tester, 'This uses 2 of them.');
      expect(uses, hasLength(1));
      expect(uses.single.label.trim(), 'This uses 2 of them.');
      expect(_isLive(uses.single), isTrue);
      final refuse = _spoken(tester, _mayRefuse);
      expect(refuse, hasLength(1));
      expect(refuse.single.label.trim(), _mayRefuse);
      expect(_isLive(refuse.single), isTrue);
      handle.dispose();
    });

    testWidgets('passes the accessibility guidelines in both themes', (
      tester,
    ) async {
      await _open(
        tester,
        _server(),
        size: const Size(400, 900),
        followsPlatform: true,
      );

      await expectAccessible(tester);
    });
  });
}
