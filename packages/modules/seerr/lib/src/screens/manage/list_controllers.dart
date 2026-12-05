library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ui/ui.dart';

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

final class RequestListController extends ListingController<MediaRequest> {
  RequestListController(super.source);

  @override
  SeerrList get list => SeerrList.requests;

  @override
  ServiceResult<ResultPage<MediaRequest>> fetch(int number) =>
      source.guard(() => source.requests.list(page: number));

  @override
  int identify(MediaRequest item) => item.id;

  @override
  DiscoveryRef titleOf(MediaRequest item) => item.titleRef;
}

final issueListProvider = NotifierProvider.autoDispose
    .family<IssueListController, ViewState<Listing<Issue>>, SeerrSource>(
      IssueListController.new,
    );

final class IssueListController extends ListingController<Issue> {
  IssueListController(super.source);

  @override
  SeerrList get list => SeerrList.issues;

  @override
  bool? mayList(SessionUser? user) => user == null ? null : maySeeIssues(user);

  @override
  ServiceResult<ResultPage<Issue>> fetch(int number) =>
      source.guard(() => source.requests.issues(page: number));

  @override
  int identify(Issue item) => item.id;
}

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
