import 'package:flutter_test/flutter_test.dart';

import '../../integration_test/support/asked.dart';
import '../../integration_test/support/fake_server.dart';

ReceivedRequest _request(String method, String path) =>
    (method: method, path: path, query: const {}, headers: const {}, body: '');

void main() {
  test('the shell queue poll of both servers is not counted as asking', () {
    final requests = [
      for (var i = 0; i < 5; i++) _request('GET', '/api/v3/queue'),
    ];
    expect(askedBeyondPolls(requests), 0);
  });

  test('every other read and every write is counted', () {
    final requests = [
      _request('GET', '/api/v3/queue'),
      _request('GET', '/api/v3/series'),
      _request('GET', '/api/v3/queue/details'),
      _request('DELETE', '/api/v3/queue'),
      _request('POST', '/api/v3/command'),
    ];
    expect(askedBeyondPolls(requests), 4);
  });
}
