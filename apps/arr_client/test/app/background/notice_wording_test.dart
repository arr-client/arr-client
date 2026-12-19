library;

import 'dart:io';
import 'dart:ui';

import 'package:arr_client/app/background/device_notifications.dart';
import 'package:arr_client/app/background/notice_wording.dart';
import 'package:arr_client/app/background/notification_channel_id.dart';
import 'package:arr_client/app/composition.dart';
import 'package:core/core.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support.dart';

class _Discovery implements DiscoveryProvider {
  _Discovery(this.answer);

  final Result<DiscoveryTitle, ServiceFailure> answer;

  @override
  ServiceResult<DiscoveryTitle> detail(DiscoveryRef ref) async => answer;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Module extends FakeModule {
  _Module(this.answer) : super('seerr', offers: {CapabilityKind.discovery});

  final Result<DiscoveryTitle, ServiceFailure> answer;

  @override
  T? capability<T extends Capability>(InstanceContext context) {
    final Capability? found = switch (T) {
      const (DiscoveryProvider) => _Discovery(answer),
      _ => null,
    };
    return found as T?;
  }
}

const _dune = Ok<DiscoveryTitle, ServiceFailure>(
  DiscoveryTitle(
    tmdbId: 1,
    mediaType: DiscoveryMediaType.movie,
    title: 'Dune',
    availability: Availability.unknown,
    availability4k: Availability.unknown,
  ),
);

Future<ActiveInstance> _instance([
  Result<DiscoveryTitle, ServiceFailure> title = _dune,
]) async {
  final module = _Module(title);
  final services = await AppServices.start(
    database: NativeDatabase.memory(),
    secrets: MemorySecrets(),
    connectivity: FakeConnectivity(),
    localNetwork: FakePermission(),
    cacheDirectory: () async => Directory('build/test-cache'),
    modules: [module],
    inBackground: true,
  );
  addTearDown(services.close);
  await services.profiles.ensureDefaultProfile();
  await services.profiles.addInstance(
    (await services.preferences.read()).activeProfileId!,
    InstanceDraft(
      name: 'Requests',
      serviceType: module.id,
      url: Uri.parse('http://server.invalid'),
      authKind: AuthKind.apiKey,
      probe: module.snapshot,
    ),
    credential: const Credential(apiKey: 'zq-key-0123456789'),
  );
  await services.registry.refresh();
  return services.registry.scope!.instances.single;
}

MediaRequest _request({
  RequestStatus status = RequestStatus.pending,
  Availability availability = Availability.unknown,
}) => MediaRequest(
  id: 4,
  titleRef: const DiscoveryRef(mediaType: DiscoveryMediaType.movie, tmdbId: 1),
  requestedBy: const ServiceUser(id: 2, name: 'Alex'),
  status: status,
  availability: availability,
  is4k: false,
);

void main() {
  final strings = notificationStrings(const [Locale('xx')]);

  test('a pending request names the title and who asked', () async {
    final instance = await _instance();

    final shown = await wordNotice(
      PendingRequestNotice(instanceId: 'a', request: _request()),
      instance,
      strings,
    );

    expect(shown.channel, NotificationChannelId.pendingRequest);
    expect(shown.title, 'New request');
    expect(shown.body, 'Dune, requested by Alex');
    expect(shown.payload, '/instances/${instance.instance.id}/open/requests');
  });

  test('a failed request names the title and the server it was for', () async {
    final instance = await _instance();

    final shown = await wordNotice(
      FailedRequestNotice(
        instanceId: 'a',
        request: _request(status: RequestStatus.failed),
      ),
      instance,
      strings,
    );

    expect(shown.channel, NotificationChannelId.serviceHealth);
    expect(shown.title, 'Request failed');
    expect(shown.body, 'Dune: Seerr could not send it to Radarr');
    expect(shown.payload, '/instances/${instance.instance.id}/open/requests');
  });

  test('a failed series says Sonarr, and a title that cannot be read is '
      'still said', () async {
    final shown = await wordNotice(
      FailedRequestNotice(
        instanceId: 'a',
        request: MediaRequest(
          id: 4,
          titleRef: const DiscoveryRef(
            mediaType: DiscoveryMediaType.series,
            tmdbId: 1,
          ),
          requestedBy: const ServiceUser(id: 2, name: 'Alex'),
          status: RequestStatus.failed,
          availability: Availability.unknown,
          is4k: false,
        ),
      ),
      await _instance(const Err(Unreachable())),
      strings,
    );

    expect(shown.body, 'A series: Seerr could not send it to Sonarr');
  });

  test('a title that cannot be read does not hold it back', () async {
    final shown = await wordNotice(
      PendingRequestNotice(instanceId: 'a', request: _request()),
      await _instance(const Err(Unreachable())),
      strings,
    );

    expect(shown.body, 'A movie, requested by Alex');
  });

  test(
    'a pending request of a requester with no name says only the title',
    () async {
      final shown = await wordNotice(
        PendingRequestNotice(
          instanceId: 'a',
          request: MediaRequest(
            id: 4,
            titleRef: const DiscoveryRef(
              mediaType: DiscoveryMediaType.movie,
              tmdbId: 1,
            ),
            requestedBy: const ServiceUser(id: 2, name: ''),
            status: RequestStatus.pending,
            availability: Availability.unknown,
            is4k: false,
          ),
        ),
        await _instance(),
        strings,
      );

      expect(shown.body, 'Dune');
    },
  );

  test("the user's own request says what changed", () async {
    final instance = await _instance();
    Future<String> title(RequestChange change, RequestStatus status) async {
      final shown = await wordNotice(
        OwnRequestNotice(
          instanceId: 'a',
          request: _request(status: status, availability: Availability.partial),
          change: change,
        ),
        instance,
        strings,
      );
      expect(shown.body, 'Dune');
      return shown.title;
    }

    expect(
      await title(RequestChange.approved, RequestStatus.approved),
      'Request approved',
    );
    expect(
      await title(RequestChange.declined, RequestStatus.declined),
      'Request declined',
    );
    expect(
      await title(RequestChange.partlyAvailable, RequestStatus.approved),
      'Partly available',
    );
    expect(
      await title(RequestChange.available, RequestStatus.completed),
      'Now available',
    );
    expect(
      await title(RequestChange.completed, RequestStatus.completed),
      'Request completed',
    );
  });

  test('a download problem names the movie where it is known', () async {
    final instance = await _instance();
    Future<String> body(String? subject) async => (await wordNotice(
      DownloadProblemNotice(
        instanceId: 'a',
        title: 'Dune.2021.1080p',
        subject: subject,
      ),
      instance,
      strings,
    )).body;

    expect(await body('Dune (2021)'), 'Dune (2021)');
    expect(await body(null), 'Dune.2021.1080p');
  });

  test('a download problem opens the entry it is about', () async {
    final instance = await _instance();

    final shown = await wordNotice(
      DownloadProblemNotice(instanceId: 'a', title: 'A.Film', queueId: 9),
      instance,
      strings,
    );

    expect(
      shown.payload,
      '/instances/${instance.instance.id}/open/queue?queue=9',
    );
  });

  test('an import is worded as content, with the title and no body', () async {
    final instance = await _instance();
    Future<ShownNotification> shown({
      String? title,
      MediaKind kind = MediaKind.movie,
    }) => wordNotice(
      ImportedNotice(
        instanceId: 'a',
        event: HistoryEvent(
          id: 1,
          eventType: HistoryEventType.imported,
          date: DateTime.utc(2026, 12, 1),
          sourceTitle: 'Dune.2021.1080p',
          seriesTitle: title,
          itemRef: ItemRef(instanceId: 'a', kind: kind, remoteId: 7),
        ),
      ),
      instance,
      strings,
    );

    final dune = await shown(title: 'Dune');
    expect(dune.title, 'Dune is ready to watch');
    expect(dune.body, '');
    expect(dune.channel, NotificationChannelId.imported);
    expect(dune.channel.quiet, isFalse);
    expect(
      (await shown(title: 'A Series', kind: MediaKind.episode)).title,
      'A Series is ready to watch',
    );
    expect((await shown()).title, 'Dune.2021.1080p is ready to watch');
    expect(
      (await shown(title: 'An Author - A Book', kind: MediaKind.book)).title,
      'An Author - A Book was imported',
    );
    expect(
      (await shown(title: 'An Artist - An Album', kind: MediaKind.album)).title,
      'An Artist - An Album was imported',
    );
  });

  test('a summary of trouble only is quiet, any other is not', () async {
    final instance = await _instance();
    Future<NotificationChannelId> channel(bool troubleOnly) async =>
        (await wordNotice(
          SummaryNotice(instanceId: 'a', count: 6, troubleOnly: troubleOnly),
          instance,
          strings,
        )).channel;

    expect(await channel(true), NotificationChannelId.serviceHealth);
    expect(await channel(false), NotificationChannelId.summary);
  });

  test('every trouble kind is on the one quiet channel', () async {
    final instance = await _instance();
    final shown = [
      await wordNotice(
        DownloadProblemNotice(instanceId: 'a', title: 'A.Film'),
        instance,
        strings,
      ),
      await wordNotice(
        FailedRequestNotice(
          instanceId: 'a',
          request: _request(status: RequestStatus.failed),
        ),
        instance,
        strings,
      ),
    ];
    expect(
      shown.map((n) => n.channel),
      everyElement(NotificationChannelId.serviceHealth),
    );
    expect(NotificationChannelId.serviceHealth.quiet, isTrue);
    expect(NotificationChannelId.values.where((id) => id.quiet), [
      NotificationChannelId.serviceHealth,
    ]);
    expect(channelTexts(strings).where((c) => c.quiet).map((c) => c.id), [
      NotificationChannelId.serviceHealth,
    ]);
    expect(
      NotificationChannelId.values.map((id) => id.name),
      isNot(anyElement(isIn(NotificationChannelId.retired))),
    );
  });

  test('a later notice about the same thing replaces the earlier', () async {
    final instance = await _instance();
    Future<int> id(String download) async => (await wordNotice(
      DownloadProblemNotice(
        instanceId: 'a',
        title: 'A.Film',
        downloadId: download,
      ),
      instance,
      strings,
    )).id;

    expect(await id('a'), await id('a'));
    expect(await id('a'), isNot(await id('b')));
    expect(await id('a'), inInclusiveRange(0, 0x7fffffff));
  });
}
