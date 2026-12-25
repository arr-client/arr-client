## Seerr contract fixtures

New recordings, made from the containers above on 2026-12-12 and 13 (UTC), sanitised with `tool/sanitize_fixture.dart`, never written by hand:

- **Jellyseerr 2.7.3** (`packages/modules/seerr/test/fixtures/2.7.3`, 44 new files): `auth_local`, `auth_local_wrong`, `auth_jellyfin`, `auth_jellyfin_wrong`; `discover_trending`,
  `discover_movies`, `discover_movies_upcoming`, `discover_tv`, `discover_tv_upcoming`, `search`, `tv`; `request_created_user`, `request_created_admin`, `request_created_admin_4k`,
  `request_created_admin_tv`, `request_created_chosen`, `request_created_tv`, `request_duplicate`, `request_no_4k`, `request_over_quota`,
  `quota_exhausted`, `request_count`, `requests_failed`, `requests_member_all`, `requests_mixed`; `approve`, `approve_again`, `approve_forbidden`, `approve_missing`, `decline`,
  `decline_again`, `retry`, `retry_not_failed`; `issue_created`, `issue_comment`, `issue_resolved`, `issue_reopened`, `issue_forbidden`, `issue_missing`; `service_radarr`,
  `service_radarr_server`, `service_radarr_4k_server`, `service_sonarr`, `service_sonarr_server`.
- **Seerr 3.5.2** (`packages/modules/seerr/test/fixtures/3.5.2`, 7 new files): `approve_forbidden`, `approve_missing`, `issue_forbidden`, `issue_missing`, `issue_reopened`,
  `quota_exhausted`, `retry_not_failed`.
- **#664, 2026-12-15 (UTC)**: `requests_destination` of Seerr 3.5.2 and of Jellyseerr 2.7.3 (`GET request`; Seerr 3.5.2 holds six requests, three with a chosen profile and three made with the defaults; Jellyseerr 2.7.3 holds three, two with a profile and one with the defaults), recorded from throwaway containers (Seerr v3.5.2, Jellyseerr 2.7.3, Jellyfin 10.11.11 and one Radarr 7.0.3 from `tool/devstack/compose.yaml`) and sanitised with `tool/sanitize_fixture.dart`; the containers, volumes and network were removed.
- Two texts of Seerr, `Only failed requests can be retried.` and `Issue not found.`, were added to the closed list of `tool/fixture_allow_list.dart` (the field `message`, with a test);
  any other message is still replaced. `packages/modules/seerr/test/contract/recorded_round_test.dart` reads each recording through the module: the created requests and their statuses,
  the refusals in the servers' words, the repeated answers of Jellyseerr read as the status they carry, the refusals of approvals and issues, the quota, an issue from report to reopening,
  the request list and the shelves; on Seerr, the `409` of a retry and the refusals.

Not recorded and not claimed: Overseerr 1.35.0 (no writes, no sign-in), Quick Connect on Seerr (it was recorded before), the Account page's answers beyond `auth/me`, any real `downloadStatus`, a
a cold-cache `serviceErrors` answer made in this round for a Sonarr that was stopped (the earlier recording `requests_failed.json`, #610, holds a Radarr and a Sonarr entry of servers that never answered, and the round's own recordings name Radarr only), and anything from a phone.
