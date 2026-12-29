library;

import 'fake_server.dart';

const shellQueuePollPaths = {'/api/v3/queue'};

bool isShellQueuePoll(ReceivedRequest request) =>
    request.method == 'GET' && shellQueuePollPaths.contains(request.path);

int askedBeyondPolls(Iterable<ReceivedRequest> requests) =>
    requests.where((request) => !isShellQueuePoll(request)).length;
