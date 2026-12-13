library;

import 'package:flutter/foundation.dart';

enum IssueFilter {
  open('open'),
  resolved('resolved'),
  all('all');

  const IssueFilter(this.wire);

  final String wire;
}

enum IssueSort {
  added(null),
  modified('modified');

  const IssueSort(this.wire);

  final String? wire;
}

@immutable
final class IssueChoices {
  const IssueChoices({
    this.filter = IssueFilter.open,
    this.sort = IssueSort.added,
  });

  final IssueFilter filter;

  final IssueSort sort;

  IssueChoices copyWith({IssueFilter? filter, IssueSort? sort}) =>
      IssueChoices(filter: filter ?? this.filter, sort: sort ?? this.sort);

  @override
  bool operator ==(Object other) =>
      other is IssueChoices && other.filter == filter && other.sort == sort;

  @override
  int get hashCode => Object.hash(filter, sort);
}

@immutable
final class IssueCounts {
  const IssueCounts({
    required this.open,
    required this.resolved,
    required this.everyone,
  });

  final int open;

  final int resolved;

  final bool everyone;

  int get all => open + resolved;

  int of(IssueFilter filter) => switch (filter) {
    IssueFilter.open => open,
    IssueFilter.resolved => resolved,
    IssueFilter.all => all,
  };
}
