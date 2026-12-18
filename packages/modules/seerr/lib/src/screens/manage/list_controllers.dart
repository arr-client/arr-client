library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ui/ui.dart';

import '../../adapters/issue_query.dart';
import '../../adapters/request_query.dart';
import '../seerr_source.dart';
import 'listing_controller.dart';
import 'manage_changes.dart';
import 'manage_rules.dart';

final requestListProvider = NotifierProvider.autoDispose
    .family<
      RequestListController,
      ViewState<Listing<MediaRequest>>,
      SeerrSource
    >(RequestListController.new);

typedef RequestView = ({RequestChoices choices, SessionUser? user});

final requestViewProvider =
    NotifierProvider.family<RequestViewController, RequestView, String>(
      RequestViewController.new,
    );

final class RequestViewController extends Notifier<RequestView> {
  RequestViewController(this.instanceId);

  final String instanceId;

  @override
  RequestView build() => (choices: const RequestChoices(), user: null);

  void choose(RequestChoices choices) =>
      state = (choices: choices, user: state.user);

  void seen(SessionUser? user) {
    if (user == null) return;
    state = (choices: state.choices, user: user);
  }
}

final class RequestListController extends ListingController<MediaRequest> {
  RequestListController(super.source);

  @override
  SeerrList get list => SeerrList.requests;

  @override
  ViewState<Listing<MediaRequest>> build() {
    ref.listen(requestViewProvider(source.instanceId), (before, after) {
      if (before != null && before.choices != after.choices) {
        unawaited(restart());
      }
    });
    return super.build();
  }

  @override
  void sessionRead(SessionUser? user) =>
      ref.read(requestViewProvider(source.instanceId).notifier).seen(user);

  @override
  ServiceResult<ResultPage<MediaRequest>> fetch(int number) {
    final query = ref
        .read(requestViewProvider(source.instanceId))
        .choices
        .resolve(sessionUser);
    return source.guard(() => source.requests.filtered(query, page: number));
  }

  @override
  int identify(MediaRequest item) => item.id;

  @override
  DiscoveryRef titleOf(MediaRequest item) => item.titleRef;
}

final issueViewProvider =
    NotifierProvider.family<IssueViewController, IssueChoices, String>(
      IssueViewController.new,
    );

final class IssueViewController extends Notifier<IssueChoices> {
  IssueViewController(this.instanceId);

  final String instanceId;

  @override
  IssueChoices build() => const IssueChoices();

  void choose(IssueChoices choices) => state = choices;
}

final issueCountsProvider = FutureProvider.autoDispose
    .family<Result<IssueCounts, ServiceFailure>, SeerrSource>(
      (ref, source) => source.guard(source.requests.issueCounts),
    );

final issueListProvider = NotifierProvider.autoDispose
    .family<IssueListController, ViewState<Listing<Issue>>, SeerrSource>(
      IssueListController.new,
    );

final class IssueListController extends ListingController<Issue> {
  IssueListController(super.source);

  @override
  SeerrList get list => SeerrList.issues;

  @override
  ViewState<Listing<Issue>> build() {
    ref.listen(issueViewProvider(source.instanceId), (before, after) {
      if (before != after) unawaited(restart());
    });
    return super.build();
  }

  @override
  Future<void> reload() {
    if (ref.mounted) ref.invalidate(issueCountsProvider(source));
    return super.reload();
  }

  @override
  Future<bool> poll() {
    if (ref.mounted) ref.invalidate(issueCountsProvider(source));
    return super.poll();
  }

  @override
  bool? mayList(SessionUser? user) => user == null ? null : maySeeIssues(user);

  @override
  ServiceResult<ResultPage<Issue>> fetch(int number) => source.guard(
    () => source.requests.issuesMatching(
      ref.read(issueViewProvider(source.instanceId)),
      page: number,
    ),
  );

  @override
  int identify(Issue item) => item.id;
}

typedef IssueTitleKey = (SeerrSource, DiscoveryRef);

final issueTitleProvider = FutureProvider.autoDispose
    .family<DiscoveryTitle?, IssueTitleKey>((ref, key) async {
      final (source, wanted) = key;
      final answer = await source.guard(() => source.discovery.detail(wanted));
      return switch (answer) {
        Ok(:final value) => value,
        Err() => null,
      };
    });

typedef IssueKey = (SeerrSource, int);

final class IssuePage {
  const IssuePage({required this.user, this.issue});

  final SessionUser user;

  final Issue? issue;
}

final issueProvider = NotifierProvider.autoDispose
    .family<IssueController, ViewState<IssuePage>, IssueKey>(
      IssueController.new,
    );

final class IssueController extends Notifier<ViewState<IssuePage>> {
  IssueController(this.key);

  final IssueKey key;

  DateTime _fetchedAt = DateTime.now();
  var _reads = 0;

  @override
  ViewState<IssuePage> build() {
    ref.listen(
      listChangesProvider((key.$1, SeerrList.issues)),
      (_, _) => unawaited(reload()),
    );
    unawaited(Future.microtask(reload));
    return const ViewLoading();
  }

  Future<void> reload() {
    if (!ref.mounted) return Future.value();
    switch (state) {
      case ViewData(:final value):
        state = ViewData(value, staleness: Staleness(fetchedAt: _fetchedAt));
      case ViewError():
        state = const ViewLoading();
      case ViewLoading():
        break;
    }
    return _fetch(++_reads);
  }

  Future<void> _fetch(int number) async {
    final (source, id) = key;
    final session = await source.guard(source.requests.session);
    if (!ref.mounted || number != _reads) return;
    final SessionUser user;
    switch (session) {
      case Ok(:final value):
        user = value;
      case Err(:final error):
        _fail(error);
        return;
    }
    if (!maySeeIssues(user)) {
      state = ViewData(IssuePage(user: user));
      return;
    }
    final answer = await source.guard(() => source.requests.issueDetail(id));
    if (!ref.mounted || number != _reads) return;
    switch (answer) {
      case Ok(:final value):
        _fetchedAt = DateTime.now();
        state = ViewData(IssuePage(user: user, issue: value));
      case Err(:final error):
        _fail(error);
    }
  }

  void _fail(ServiceFailure failure) {
    state = switch (state) {
      _ when failure is NotFound => const ViewError(NotFound()),
      ViewData(:final value) => ViewData(
        value,
        staleness: Staleness(fetchedAt: _fetchedAt, failure: failure),
      ),
      ViewLoading() || ViewError() => ViewError(failure),
    };
  }
}
