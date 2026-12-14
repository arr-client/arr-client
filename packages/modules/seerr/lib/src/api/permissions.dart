library;

import 'package:core/core.dart';

const _admin = 2;
const _manageRequests = 16;
const _requestAdvanced = 8192;
const _requestView = 16384;
const _request = 32;
const _autoApprove = 128;
const _autoApproveMovie = 256;
const _autoApproveTv = 512;
const _request4k = 1024;
const _request4kMovie = 2048;
const _request4kTv = 4096;
const _autoApprove4k = 32768;
const _autoApprove4kMovie = 65536;
const _autoApprove4kTv = 131072;
const _requestMovie = 262144;
const _requestTv = 524288;
const _manageIssues = 1048576;
const _viewIssues = 2097152;
const _createIssues = 4194304;

Set<ServicePermission> permissionsOf(
  int bits, {
  required bool movie4k,
  required bool series4k,
}) {
  bool has(int any) => bits & (any | _admin) != 0;
  return {
    if (has(_request | _requestMovie)) ServicePermission.requestMovies,
    if (has(_request | _requestTv)) ServicePermission.requestSeries,
    if (movie4k && has(_request4k | _request4kMovie))
      ServicePermission.request4kMovies,
    if (series4k && has(_request4k | _request4kTv))
      ServicePermission.request4kSeries,
    if (has(_manageRequests)) ServicePermission.manageRequests,
    if (has(_manageRequests | _requestView)) ServicePermission.viewRequests,
    if (has(_autoApprove | _autoApproveMovie | _manageRequests))
      ServicePermission.autoApproveMovies,
    if (has(_autoApprove | _autoApproveTv | _manageRequests))
      ServicePermission.autoApproveSeries,
    if (has(_autoApprove4k | _autoApprove4kMovie | _manageRequests))
      ServicePermission.autoApprove4kMovies,
    if (has(_autoApprove4k | _autoApprove4kTv | _manageRequests))
      ServicePermission.autoApprove4kSeries,
    if (has(_createIssues | _manageIssues)) ServicePermission.reportIssues,
    if (has(_createIssues | _viewIssues | _manageIssues))
      ServicePermission.viewIssues,
    if (has(_manageIssues)) ServicePermission.manageIssues,
    if (has(_requestAdvanced | _manageRequests))
      ServicePermission.chooseDestination,
  };
}

bool seesEveryRequest(int bits) =>
    bits & (_admin | _manageRequests | _requestView) != 0;

bool seesEveryIssue(int bits) =>
    bits & (_admin | _manageIssues | _viewIssues) != 0;

bool mayViewIssues(int bits) =>
    bits & (_admin | _manageIssues | _viewIssues | _createIssues) != 0;
