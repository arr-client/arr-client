## Prowlarr contract fixtures

The recordings of Prowlarr 3.1.0.5799 existed already (`packages/modules/prowlarr/test/fixtures/3.1.0.5799`). In this round seven recordings of
a refused grab were made again from the container, on 2026-12-09 (UTC), sanitised with `tool/sanitize_fixture.dart`, with the server's own message:
`grab_client_rejected` (409, a duplicate in qBittorrent), `grab_indexer_failed` (409), `grab_client_refused` (500, a client that answers "Fails."),
`grab_client_unreachable` (500, a client that is stopped), `grab_no_client` (500), `grab_expired` (404) and `grab_client_missing` (500). Only
those fixed server messages were added to the closed `message` list of `tool/fixture_allow_list.dart`; the `description` of each (a stack trace) stays
redacted. `packages/modules/prowlarr/test/contract/grab_wire_test.dart` sends them through the app's real network client and no longer holds wording
taken from source. The other recordings of the round (search with 100 results, history and statistics windows) were not added; those already in the
repository stay.

Not recorded and not claimed: a grab on 1.17.2.4511 or any other version, a Usenet grab, the answer of an application that has a health problem, and
every screen, emulator or phone.
