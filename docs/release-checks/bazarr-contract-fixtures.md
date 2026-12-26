## Bazarr contract fixtures

New recordings, made from the containers above on 2026-12-10 (UTC), sanitised with `tool/sanitize_fixture.dart`, never written by hand:

- **Bazarr 1.5.0** (`packages/modules/bazarr/test/fixtures/1.5.0`): `providers` (one throttled for `ConnectionError`), `profiles`, `system_health`,
  `episodes_blacklist` and `movies_blacklist`, `episodes_history_actions` (actions 0, 1, 2, 4 and 5), and the refusals `blacklist_add_failed`,
  `delete_failed`, `sync_failed`, `not_found` ("Episode not found") and `search_unknown_movie` ("Movie not found").
- **Bazarr 1.6.2**: `episodes_history_actions`, and `blacklist_add_failed`, `delete_failed`, `sync_failed` and `not_found` recorded again so that they
  hold Bazarr's own words instead of a placeholder.
- The four refusal texts and the two 404 texts are fixed server messages and were added to the closed list of `tool/fixture_allow_list.dart` (the
  field `""`, a bare string); any other bare text is still redacted. `packages/modules/bazarr/test/contract/recorded_1_5_0_test.dart` reads each
  recording through the module.

Not recorded and not claimed: the answers of a search that finds (they are empty bodies), a failed job of 1.6.2 (`system/jobs` with a failed state),
a provider error in a search, history actions 3 and 6, and anything from a phone.
