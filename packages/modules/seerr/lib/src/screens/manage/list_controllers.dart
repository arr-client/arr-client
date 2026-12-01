/// The lists of requests and of issues of one instance, and one issue.
library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ui/ui.dart';

import '../seerr_source.dart';
import 'listing_controller.dart';
import 'manage_changes.dart';
import 'manage_rules.dart';

/// The requests of one instance, while a screen shows them. The server lists
/// those that the user may see.
final requestListProvider = NotifierProvider.autoDispose
    .family<
      RequestListController,
      ViewState<Listing<MediaRequest>>,
      SeerrSource
    >(RequestListController.new);

/// Reads the requests, and the titles that they are for.
final class RequestListController extends ListingController<MediaRequest> {
  /// For [source].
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

/// The issues of one instance, while a screen shows them.
final issueListProvider = NotifierProvider.autoDispose
    .family<IssueListController, ViewState<Listing<Issue>>, SeerrSource>(
      IssueListController.new,
    );

/// Reads the issues, for who may see them.
final class IssueListController extends ListingController<Issue> {
  /// For [source].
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

/// One issue of one instance.
typedef IssueKey = (SeerrSource, int);

/// One issue as last read, and who is looking at it.
final class IssuePage {
  /// Creates an [IssuePage].
  const IssuePage({required this.user, this.issue});

  /// What the user may do.
  final SessionUser user;

  /// Null where the user may not see issues, and then it was not read.
  final Issue? issue;
}

/// One issue, while a screen shows it.
final issueProvider = NotifierProvider.autoDispose
    .family<IssueController, ViewState<IssuePage>, IssueKey>(
      IssueController.new,
    );

/// Reads an issue when first asked for, on refresh and after each change sent.
/// What was read stays, with its age, if a later read fails.
final class IssueController extends Notifier<ViewState<IssuePage>> {
  /// For [key].
  IssueController(this.key);

  /// The issue.
  final IssueKey key;

  DateTime _fetchedAt = DateTime.now();
  var _reads = 0;

  @override
  ViewState<IssuePage> build() {
    ref.listen(
      listChangesProvider((key.$1, SeerrList.issues)),
      (_, _) => unawaited(reload()),
    );
    // Not at once: there is no state to change until this returns.
    unawaited(Future.microtask(reload));
    return const ViewLoading();
  }

  /// Reads again.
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
