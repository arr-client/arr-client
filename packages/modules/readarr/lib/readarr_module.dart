library;

import 'dart:convert';

import 'package:core/core.dart';
import 'package:flutter/widgets.dart';

import 'src/adapters/activity.dart';
import 'src/adapters/book_editor.dart';
import 'src/adapters/files.dart';
import 'src/adapters/library.dart';
import 'src/adapters/lookup.dart';
import 'src/adapters/manage.dart';
import 'src/adapters/overview.dart';
import 'src/adapters/series.dart';
import 'src/adapters/system.dart';
import 'src/adapters/unmapped.dart';
import 'src/api/readarr_api.dart';
import 'src/screens/readarr_screens.dart';
import 'src/screens/readarr_sources.dart';
import 'src/screens/unconfirmed_imports.dart';
import 'src/screens/unmapped_files_screen.dart';

export 'src/l10n/generated/readarr_localizations.dart'
    show ReadarrLocalizations;

const _product = 'Readarr';

const _descriptor = ModuleDescriptor(
  displayName: _product,
  icon: IconData(0xf1c2, fontFamily: 'MaterialIcons'),
  accent: Color(0xFFA63A3A),
  category: ModuleCategory.books,
  authKinds: [AuthKind.apiKey],
  apiKeyHeader: ApiKeyHeader('X-Api-Key'),
  defaultPort: 8787,
  apiKeyPlace: ApiKeyPlace.settingsGeneralSecurity,
  minimumVersion: '0.4',
  testedVersion: '0.4.21.182',
);

final _versionPattern = RegExp(r'^\d{1,9}(\.\d{1,9})*$');

final class ReadarrModule implements ServiceModule {
  final _sources = Expando<ReadarrSources>();

  final _unconfirmed = <String, UnconfirmedImports>{};

  UnconfirmedImports unconfirmedFor(InstanceContext context) =>
      _unconfirmed.putIfAbsent(
        '${context.instance.id} ${context.instance.url}',
        UnconfirmedImports.new,
      );

  @override
  String get id => 'readarr';

  @override
  ModuleDescriptor get descriptor => _descriptor;

  @override
  SessionHandler? get sessionHandler => null;

  @override
  ServiceResult<ProbeResult> probe(InstanceContext context) async {
    final answer = await context.http.send(
      ServiceRequest(HttpMethod.get, 'api/v1/system/status'),
    );
    return switch (answer) {
      Ok(:final value) => _readStatus(value),
      Err(:final error) => Err(_classify(error)),
    };
  }

  @override
  Set<CapabilityKind> capabilitiesFor(
    ProbeResult probe,
    SessionInfo? session,
  ) => const {
    CapabilityKind.library,
    CapabilityKind.lookup,
    CapabilityKind.command,
    CapabilityKind.release,
    CapabilityKind.queue,
    CapabilityKind.history,
    CapabilityKind.calendar,
    CapabilityKind.wanted,
    CapabilityKind.health,
  };

  @override
  T? capability<T extends Capability>(InstanceContext context) {
    final Capability? found = switch (T) {
      const (LibraryProvider) => ReadarrLibraryAdapter(
        ReadarrApi(context),
        context.cache,
      ),
      const (LookupProvider) => ReadarrLookupAdapter(ReadarrApi(context)),
      const (CommandProvider) => ReadarrCommandAdapter(ReadarrApi(context)),
      const (ReleaseProvider) => ReadarrReleaseAdapter(ReadarrApi(context)),
      const (QueueProvider) => ReadarrQueueAdapter(ReadarrApi(context)),
      const (HistoryProvider) => ReadarrHistoryAdapter(ReadarrApi(context)),
      const (CalendarProvider) => ReadarrCalendarAdapter(ReadarrApi(context)),
      const (WantedProvider) => ReadarrWantedAdapter(ReadarrApi(context)),
      const (HealthProvider) => ReadarrSystemAdapter(ReadarrApi(context)),
      _ => null,
    };
    return found as T?;
  }

  @override
  List<ModuleScreen> routes() => readarrScreens(
    (context) => _sources[context.http] ??= ReadarrSources(
      instanceId: context.instance.id,
      library: ReadarrLibraryAdapter(ReadarrApi(context), context.cache),
      history: ReadarrHistoryAdapter(ReadarrApi(context)).pageHistory,
      commands: ReadarrCommandAdapter(ReadarrApi(context)),
      artwork: context.artwork,
      navigator: context.navigator,
      editor: ReadarrBookEditor(ReadarrApi(context)),
      files: ReadarrFiles(ReadarrApi(context)),
      series: ReadarrSeries(ReadarrApi(context)).ofAuthor,
      removals: context.cache.removals,
      booksLayout: context.booksLayout,
    ),
    (context) {
      final api = ReadarrApi(context);
      return UnmappedFilesScreen(
        key: ValueKey(context.instance.id),
        unmapped: ReadarrUnmapped(api),
        commands: ReadarrCommandAdapter(api),
        unconfirmed: unconfirmedFor(context),
      );
    },
  );
}

ServiceFailure _classify(HttpError error) {
  final response = error.response;
  if (response != null &&
      response.statusCode == 400 &&
      response.text.contains('Invalid Hostname')) {
    return const HostRejected();
  }
  return switch (error.failure) {
    NotFound() => const WrongService(),
    final failure => failure,
  };
}

Result<ProbeResult, ServiceFailure> _readStatus(ServiceResponse response) {
  final text = response.text.trimLeft();
  if (text.startsWith('<')) return const Err(ProxyInterception());

  final Object? status;
  try {
    status = jsonDecode(text);
  } on FormatException {
    return const Err(MalformedResponse());
  }

  if (status is! Map<String, Object?> || status['appName'] != _product) {
    return const Err(WrongService());
  }
  final version = status['version'];
  if (version is! String || !_versionPattern.hasMatch(version)) {
    return const Err(MalformedResponse());
  }
  if (_compareVersions(version, _descriptor.minimumVersion) < 0) {
    return Err(
      UnsupportedVersion(version: version, minimum: _descriptor.minimumVersion),
    );
  }
  return Ok(
    ProbeResult(
      product: _product,
      version: version,
      newerThanTested: _compareVersions(version, _descriptor.testedVersion) > 0,
    ),
  );
}

int _compareVersions(String a, String b) {
  final left = a.split('.').map(int.parse).toList();
  final right = b.split('.').map(int.parse).toList();
  for (var i = 0; i < left.length || i < right.length; i++) {
    final order = (i < left.length ? left[i] : 0).compareTo(
      i < right.length ? right[i] : 0,
    );
    if (order != 0) return order;
  }
  return 0;
}
