# Alert inventory: every surface that can shout, and what happens to it

Status: inventory of 2026-12-19, made by **reading the source** at `b90a3e80` (nothing was run). It
answers the owner's "all the 'alerts' need to stop" (see
[the decision](../decisions/2026-12-19-discovery-first.md) and [discovery-first.md](discovery-first.md)).

Paths: `app/` is `apps/arr_client/lib/`, `ui/` is `packages/ui/lib/src/`, `X:` is
`packages/modules/X/lib/src/screens/`. Line numbers are those of `b90a3e80` and will drift.

## 1. Rules for the recommendations

- **Remove**: the surface goes; nothing replaces it in the main flow.
- **Health**: moved to one quiet **Service health** page, reached from Settings (slice 1 of
  discovery-first), and from a service's own page as a plain "Service health" row. Quiet style there
  too: level words and icons in `textMuted`, no filled red or orange boxes, no live regions.
- **Quiet**: kept where it is, restyled: no error colour, no tinted fill; the dim dot and "Read at"
  stamp for old data (section 8).
- **Keep**: stays visible because the user **must act to continue**. Only one cause qualifies: a
  service refuses the key or sign-in (nothing loads until the user signs in again).

Nothing in the app can turn any of the in-app surfaces off today: `Preferences` and
`DisplayPreferences` (`packages/core/lib/src/preferences/`) hold only theme, true black, dynamic colour,
third-party artwork, app lock and date and time formats. The only controls are notification
subscriptions (section 7) and "Mark as seen" in the queue.

The state colours (`ui/theme/item_state_colors.dart`) are fixed: `missing` red, `needsAttention`
orange. `ServiceStatusColors` maps connected to green, warning to orange, problem and unauthorised to
red.

## 2. Home (both views)

Home opens on the Services view by default (`packages/core/lib/src/preferences/preferences_repository.dart`,
`homeView` returns `HomeView.services` with no row).

| # | Surface | Where | Trigger | Default | Recommendation |
|---|---|---|---|---|---|
| H1 | **Needs attention band** (`AttentionBand`), filled red or orange box, `priority_high`, live region, up to 5 rows then "N more" | `app/features/home/attention_band.dart`, data `attention_data.dart`; top of both Home views | Always shown when a service is enabled: green "Everything is working, read at 12:04", grey "Checking your services", or rows below | Always on, no setting | **Remove** from Home. The whole band moves to Service health. The green "everything is working" line goes too (it is reassurance noise). |
| H1a | row "Signed out" (red, `no_accounts`, "Fix sign-in") | band | key refused or permission denied | always | **Keep**, as one row in the Home services strip: "Sign in again to {service}". The user must act or nothing from that service loads. |
| H1b | row "Cannot be reached" (red, `cloud_off`, Try again) | band | connection offline | always | **Quiet**: the service's mark in the strip gets the dim dot and "Not reachable"; its rails are left out, and the Tonight feed has one quiet line with the reason ("Sonarr is not reachable, so its shows are missing here"; for an untrusted or changed certificate, "review it") that opens the service page or certificate review (section 9). |
| H1c | row "Could not be read" (orange, `sync_problem`) | band | any failed read (health, queue, request board, client board) | always | **Health**. |
| H1d | row "N health errors" (red) and "N health warnings" (orange) | band | server health checks: update available, indexer failures, download client unavailable, root folder missing, proxy, and the app's own: qBittorrent disconnected, firewalled, free space under 5 GiB (`packages/modules/qbittorrent/lib/src/adapters/health.dart`, `lowDiskSpaceBytes`), Seerr cannot reach a Radarr or Sonarr (`seerr/lib/src/adapters/board.dart`), every Bazarr health item as a warning | always | **Health**. |
| H1e | row "N torrents with an error" (red) | band | qBittorrent `ClientSummary.errored` | always | **Health**. |
| H1f | row "N requests waiting for approval" (orange) | band | Seerr pending, for an account that may manage requests | always | **Remove** from Home; the count stays on Discover > Requests, as a plain number (not orange). |
| H1g | row "N downloads need attention" (red or orange) | band | `QueueTally` errors and warnings, not marked seen | always | **Remove**. Activity keeps the list for whoever looks (section 5). |
| H2 | **Unreachable profile offer**, `MaterialBanner`, `cloud_off`, live region, "Switch to {profile}", not dismissable | `app/features/home/unreachable_offer.dart`, shown by `app/app/screens/destination_screens.dart` | a service unreachable or DNS failure **and** another profile exists | always | **Quiet**: one line in the services strip under the unreachable service, "Try {profile}", no banner. |
| H3 | **Active downloads** section, worst first, orange or red accent and tint, "Warning ·" / "Error ·" headlines, server message | `app/features/home/active_downloads_section.dart`, rows `app/features/activity/queue/queue_entry_summary.dart` | queue entries | on the Overview | **Remove** from Home. Downloads live in Activity. |
| H3a | "Live progress from {client} is unavailable." | `app/features/activity/queue/client_progress_notice.dart`, in H3 | download client not read | in H3 | **Remove** from Home; **Quiet** in Activity. |
| H4 | **Health** section, `error_outline` in `colorScheme.error`, `warning_amber_outlined` in tertiary, every issue including notices, "No problems reported." | `app/features/home/health_section.dart` | server health | on the Overview and every service page | **Health**. |
| H5 | **Disk space** section (neutral bars, no low-space colour) | `app/features/home/disk_space_section.dart` | disk read | on the Overview | **Health** (it is not content). |
| H6 | **Per-service read notices** on every Home section: `ServiceNotice` strip with `StaleNotice` "Saved data from N minutes ago" or the failure text, Retry | `app/features/home/home_section.dart` (`homeServiceStates`), `app/features/calendar/calendar_tiles.dart` (`ServiceNotice`) | a section's read is old or failed | always | **Quiet**: the dim dot and stamp after the rail heading; a failed rail is left out of Home and the failure is listed in Service health. |
| H7 | **More services** list with `InstanceStatus` red `error_outline` / `lock` lines | `app/features/home/services_section.dart` | connection state | on the Overview | **Replace** by the quiet services strip (H1a, H1b). |
| H8 | Downloaded today count | `app/features/home/downloaded_today_section.dart` | imports today | on the Overview | not an alert; moves to Statistics. |
| H9 | `HomeFreshness` reload on return | `app/features/home/home_freshness.dart` | return after 10 s | on | not visible; keep (the feed uses 5 minutes, discovery-first section 9). |

## 3. Service tiles (Home > Services)

`app/features/home/service_tiles.dart`, data `service_tiles_data.dart`. Replaced by the quiet strip
(discovery-first section 2); until then:

| # | Surface | Trigger | Default | Recommendation |
|---|---|---|---|---|
| T1 | **Tile status line, 1.5 dp border and fill** in the status tone: Connected green `check_circle`, Warning orange `warning_amber`, Problem red `error_outline`, Unauthorised red `lock`, grey for checking, not checked, unsupported | Problem: any health error, **any failed read of any kind** (queue, calendar, imports, health, requests, indexers, subtitles, torrents) or offline. Warning: any health warning, or Seerr pending requests for an approver | always | **Remove** the colours and the status line; **Keep** only Unauthorised as words ("Sign in again"); offline gets the dim dot. |
| T2 | "N needs attention, tap to open the queue" (orange) / "N need attention: some failed…" (red) pill, opens the queue with the Warning filter | queue tally | always when > 0 | **Remove**. |
| T3 | "N problems" (plain) | health errors and warnings; shown even at 0 on a tile with no other counter | always | **Remove** (Health). |
| T4 | qBittorrent "N stalled" (orange `hourglass_empty`, counts `stalledDL`), "N paused or stopped" (orange), "N torrents with an error" (red) | client summary | when > 0 | **Remove**. This is exactly the "torrent has stalled" tech support. |
| T5 | Seerr pending (orange), declined (red), failed (red), open issues (orange) | request board | when > 0 | **Remove** from Home; plain counts on Discover > Requests. |
| T6 | Prowlarr "indexers paused" (orange) | indexer board | when > 0 | **Remove** (Health). |
| T7 | Bazarr wanted (orange `subtitles_off`), providers failing (red), throttled (orange) | subtitle board | when > 0 | **Remove** (Health). |
| T8 | "N missing" (red `error_outline`, 48 dp) on Radarr, Sonarr, Lidarr, Readarr | missing board | when > 0 | **Remove** from Home. Missing stays in Wanted, neutral. |
| T9 | Queue waiting (grey), queue seen (plain) | queue | when > 0 | **Remove**. |

## 4. Service pages, per module

`app/features/home/service_page.dart`: header `InstanceStatus`, then dashboard blocks
(`app/features/home/dashboard/`), then `HealthSection`. The service page stays (it is reached on
purpose), but it leads with content and trouble moves to a single quiet "Service health" row.

| # | Surface | Where | Trigger | Recommendation |
|---|---|---|---|---|
| S1 | `InstanceStatus` header, red `lock`, `block` (unsupported), `error_outline` (offline) | `app/features/settings/instances/status.dart`, also Settings > Services | connection state | **Keep** signed out and unsupported version (the user must act); **Quiet** offline (dim dot and words). |
| S2 | `HealthSection` at the bottom of every service page | `service_page.dart` | server health | **Health** (a "Service health" row, with the count as plain text). |
| S3 | Radarr, Lidarr, Readarr **Needs attention block**: every needs-attention queue entry with orange or red accent and chip, and a red "N errors reported by the server" row; ignores "Mark as seen" | `dashboard/movie_attention_block.dart` | queue and health | **Remove**. |
| S4 | **Missing block**: a rail of red "Missing" cells with a count | `dashboard/missing_block.dart` | missing items | **Quiet**: keep the rail (it is a way to find titles) but with posters and the neutral "Not downloaded" word and icon, no red fill. |
| S5 | Red "missing" count tiles in stats blocks and week blocks | `dashboard/movie_stats_block.dart`, `music_stats_block.dart`, `book_stats_block.dart`, `movie_week_block.dart`, `week_block.dart` (red bar segment) | counts | **Quiet**: the chart palette, not the alarm red; words kept. |
| S6 | **Downloading block** red and orange badges, `QueueInstanceNotice` when stale | `dashboard/downloading_block.dart` | queue | **Quiet**: show progress only; trouble entries say "Not moving" in `textMuted` with a link to Activity. |
| S7 | Sonarr Now and next state badges | `dashboard/now_and_next_block.dart` | episode state | **Keep** (content, words and icons). |
| S8 | qBittorrent **count grid**: stalled orange, paused orange, errored red (green check at 0); connection fact orange when firewalled or disconnected; "Low disk space: {size} free" orange `warning_amber` under 5 GiB; speed graph gap note | `dashboard/client_dashboard.dart`, `speed_graph.dart` | client summary | **Health** for errored, firewalled, disconnected and low space; **Quiet** for stalled and paused (plain numbers). |
| S9 | Prowlarr "Paused" count tile **orange even at 0** | `dashboard/indexer_dashboard.dart` | indexer status | **Quiet** (plain number); a bug in its own right. |
| S10 | Bazarr wanted counts red when > 0 (green at 0), "Sonarr/Radarr off" orange, providers block: none (orange), throttled (orange), failing (red), "read N ago" | `dashboard/subtitle_dashboard.dart`, `subtitle_providers_block.dart` | subtitle board | **Health** for providers; **Quiet** for counts. |
| S11 | Seerr "N requests are waiting for your approval" (orange `warning_amber`), waiting (orange), declined (red), failed (red), open issues (orange) | `dashboard/request_dashboard.dart` | request board | **Quiet**: plain counts that open the list (they already do). |
| S12 | qBittorrent module screens: torrent row and badge tones (stalled, **queued**, paused, stopped orange; error and missing files red), group chips, connection strip (firewalled orange, disconnected red), detail badges | `qbittorrent:torrent_look.dart`, `torrent_row.dart`, `torrents_screen.dart`, `speed_strip.dart`, `torrent_detail_screen.dart`, `torrent_detail_parts.dart` | torrent state | **Quiet**: queued, paused and stopped neutral grey; stalled `textMuted` "Not moving"; error keeps red with its word (it is the torrent's real state, on a screen the user chose to open). |
| S13 | Prowlarr: paused indexer orange, `_StatusUnread` orange with Retry, failed count and slow response orange figures, application problems red and orange, failed history red, "No seeders" red | `prowlarr:indexers_tab.dart`, `indexer_figures.dart`, `setup_tab.dart`, `history_tab.dart`, `swarm.dart`, `search_tab.dart` | indexer data | **Quiet** except application problems (**Health**). Seeders "No seeders" stays with its word (it decides a grab). |
| S14 | Bazarr: providers throttled and failing, wanted "missing" red, failed history red, match fair orange and weak red | `bazarr:providers_screen.dart`, `wanted_board.dart`, `browse_board.dart`, `subtitle_series_screen.dart`, `history_event_tile.dart`, `subtitle_match.dart`, `profile_line.dart` | subtitle data | **Quiet**; providers to **Health**. |
| S15 | Seerr: request look (declined and failed red, pending orange), standing look, filter bars, open issue orange, grey "unread" `sync_problem` badge on Discover grid, "counted differs" note, account | `seerr:request_look.dart`, `standing_look.dart`, `manage/request_filter_bar.dart`, `manage/issue_filter_bar.dart`, `manage/manage_parts.dart`, `discover_grid.dart`, `manage/requests_screen.dart`, `account_screen.dart` | request data | **Keep** request states with words (they are the answer to "did I get it?"), calmer tones; remove the Discover "unread" badge (leave the title out). |
| S16 | Status screen: `HealthBlock` filled red and orange cards, `DiskBlock` orange over 80% and red over 90%, roots not accessible red, failed task red, overdue tasks orange, "Update available" orange `system_update`, log fatal and error red, warn orange | `app/features/status/` (`health_block.dart`, `disk_block.dart`, `status_logic.dart`, `roots_block.dart`, `tasks_block.dart`, `tasks_screen.dart`, `updates_screen.dart`, `event_style.dart`) | system reports | **Health**: these pages become the detail of Service health, in the quiet style. Update available is information, never orange. |

## 5. Library, title pages and Activity

| # | Surface | Where | Trigger | Default | Recommendation |
|---|---|---|---|---|---|
| L1 | **Library tile accent bar and tint**: every monitored, released title with no file is red "Missing"; any title with a needs-attention queue entry is orange | `app/features/library/library_tiles.dart`; `packages/core/lib/src/models/item_state.dart`; module `*_record.dart` | item state | always; "Mark as seen" does not affect it | **Quiet**: keep the owner's colour key (red missing, purple downloading, green downloaded, asked for on 2026-12-05) as the small corner chip with word and icon; drop the tint. Needs attention shows as downloading (purple) on the library: the trouble is Activity's business. |
| L2 | `LibraryNotices`: `StaleNotice` "Saved data from N minutes ago" with a progress bar **every time** a source reloads with cached data; failed with cache: stale notice and Retry; failed without cache: red `error_outline` in `colorScheme.error` with Retry and `AutoRetry` | `app/features/library/library_notices.dart` | library reads | always | **Quiet**: reloading shows nothing but the stamp; old data the dot and stamp; no cache and failed keeps its words and Retry, icon in `textMuted`. |
| L3 | Title page state chips (`ItemStateLine`): orange "Needs attention", red "Missing" | `radarr:movie_detail_header.dart`, `sonarr:series_detail.dart`, `lidarr:artist_detail.dart`, `album_detail.dart`, `readarr:book_detail.dart`, `author_detail.dart` | item state | always | **Quiet**: the state becomes the primary action's state (discovery-first section 4): "Search for it", "Downloading, 43%". |
| L4 | `BelowCutoffChip` orange, `UpgradeLine` orange, Sonarr "No seasons" orange chip | `ui/widgets/below_cutoff_chip.dart`, `ui/widgets/upgrade_line.dart`, `sonarr:series_detail.dart` | quality cutoff | always | **Quiet**: neutral fact lines. |
| L5 | Sonarr episode rows: "Missing" red, queued and needs attention orange | `sonarr:episode_row_look.dart`, `episode_row.dart` | episode state | always | **Keep** missing red with its word (the owner's colour key); queued and needs attention become downloading purple. |
| L6 | File cards: red `error_outline` | `radarr:movie_file_card.dart`, `readarr:book_file_card.dart`, `lidarr:track_file_card.dart` | file problems | always | **Quiet**. |
| L7 | **Download slot** on title pages: card with 2 dp red (`colorScheme.error`) or orange border, `QueueEntrySummary`, notices | `app/app/slots/download_progress_slot.dart` | the title's queue entry | always | **Quiet**: a progress line; trouble as "Not moving" in `textMuted`, details one tap away. |
| L8 | Torrent slot accent and tint, Seerr slot orange "unread" chip with `cloud_off`, subtitles slot failure or `StaleNotice` | `app/app/slots/torrent_library_slot.dart`, `requested_in_seerr_slot.dart`, `subtitles_slot.dart` | reads | always | **Quiet** (leave the slot out when unread). |
| L9 | `StateScaffold`: full-screen `error_outline` message, Retry, `AutoRetry`; with stale data a `StaleNotice` up to half the height above the content | `ui/widgets/state_scaffold.dart` (about 44 screens) | detail reads | always | **Quiet**: failed keeps the words and Retry (the screen has nothing else to show), icon in `textMuted`; stale becomes the dot and stamp in the app bar. |
| L10 | Other `StaleNotice` uses | `radarr:movie_collection.dart`, `readarr:book_series.dart`, `app/features/wanted/wanted_view.dart` | reads | always | **Quiet**. |
| A1 | **Activity badge on the bottom bar and rail**, on every screen: count, red if any error, else orange | `app/app/navigation/shell.dart` (`FrameBadge`), `ui/layout/navigation_frame.dart`, count `queueAlertsProvider` in `app/features/activity/queue/queue_view_controller.dart` | queue entries needing attention, not seen | always when > 0 | **Remove**. The UI standard already says no badges on things that are not new or actionable; for the owner a stalled torrent is neither. |
| A2 | **Queue alerts bar**: filled orange or red box, `notification_important`, live region, "N queue entries need attention", "Mark as seen", "Show again" | `app/features/activity/queue/queue_tab.dart` (`_AlertsBar`), `seen_alerts_controller.dart` | same | always when > 0 | **Remove** the box; **add** a quiet "Needs a look" chip with a plain count above the list (none exists today; it applies the existing `QueueStatusFilter.warning` of the filter sheet in `queue_controls.dart`), and move "Mark as seen" and "Show again" to a quiet row shown while that filter is on (discovery-first section 7.1). |
| A3 | Queue rows: accent, tint, `StateBadge`, severity icon in `colorScheme.error` or tertiary, "Error · Failed" / "Warning · …", first server message (download client unavailable, stalled, import blocked…) | `queue_tab.dart`, `queue_leading.dart`, `queue_labels.dart`, `queue_entry_summary.dart`, rule `packages/core/lib/src/models/queue_effect.dart` | queue state | always | **Quiet**: progress first, the problem in `textMuted` words; full detail stays in the entry. |
| A4 | Queue entry detail: severity icon, "Reasons", "needs manual import" | `queue_details_screen.dart` | entry | when opened | **Keep** (the user asked for it by opening it); calmer icon colour. |
| A5 | History: failed red `error_outline`, "Import incomplete" orange, accents, `StaleNotice` | `app/features/activity/history/history_kinds.dart`, `history_event_tile.dart`, `feed_list.dart` | events | always | **Quiet**. |
| A6 | `QueueInstanceNotice`, `ClientProgressNotice` | `queue_instance_notice.dart`, `client_progress_notice.dart` | stale or failed queue, client unread | always | **Quiet**. |

## 6. Snackbars, dialogs and banners

| # | Surface | Where | Trigger | Recommendation |
|---|---|---|---|---|
| G1 | `runAction` outcome snackbars: success, and failures that persist with a close icon until closed; cleared on screen change | `ui/widgets/action_outcome.dart`, `ui/widgets/screen_messages.dart` | after a user action | **Keep**: they answer something the user did. Success snackbars for small actions may become silent once the screen shows the result. |
| G2 | About 60 other `showSnackBar` calls (queue actions, blocklist, mark failed, settings, module actions) and the lasting ones (export, import, instance form, delete) | e.g. `queue_actions.dart`, `blocklist_screen.dart`, `mark_failed.dart`, `movie_actions.dart`, `collections_screen.dart`, `grab_many.dart` | after a user action | **Keep**. |
| G3 | Persisting failure snackbar of server commands | `app/features/server_commands/server_commands_page.dart` | user action | **Keep**. |
| G4 | **Snackbars on open** (the only ones not after an action): Seerr requests opened focused on one request: "widened" (persistent, close icon), "unread" with Retry, "gone" | `seerr:manage/requests_screen.dart` | a notification or link that opens one request | **Quiet**: say it on the page as a line, not a snackbar. |
| G5 | Dialogs: 109 `showDialog` / `showConfirmDialog` / sheets, every one checked is user-started; no alert dialog on open; the lock prompt is authentication | | | **Keep**. |
| G6 | The only `MaterialBanner` | H2 | | see H2. |
| G7 | `StaleNotice`: grey strip, `history` icon, "Saved data from N min ago", failure and Retry or a progress bar, re-ticks every minute | `ui/widgets/stale_notice.dart` | old data | **Replace** by the dot and stamp (section 8). |
| G8 | `AutoRetry`: re-reads after unreachable, DNS and server errors on resume, on becoming current, on network change, every minute | `ui/widgets/auto_retry.dart` | failed reads | **Keep** (invisible and good). |
| G9 | `CountBadge` | `ui/widgets/count_badge.dart` | filter counts only | not an alert; keep. |

### 6.1 Other screens

| # | Surface | Where | Trigger | Recommendation |
|---|---|---|---|---|
| O1 | **Search failures**: a filled `surfaceContainerHigh` strip listing each service whose search failed, each with `error_outline` in `colorScheme.error`, the failure text in a live region, and Retry | `app/features/search/search_failures.dart`, shown by `search_screen.dart` | a service's search failed while others answered | **Quiet**: one `textMuted` line under the results, "Not searched: Sonarr (not reachable)", Retry kept as a text button, no fill, not a live region (the results themselves are announced). |
| O2 | **Calendar service notices**: `ServiceNotice` strip ("Saved data from N minutes ago" or the failure, with Retry) above the calendar | `app/features/calendar/calendar_page.dart` with `calendar_tiles.dart` (`ServiceNotice`) | a calendar read is old or failed | **Quiet**: `ReadStamp` in the app bar; a failed service is one `textMuted` line with Retry. |
| O3 | Calendar **live regions** in the week, month and day headers | `app/features/calendar/week_view.dart`, `month_view.dart`, `downloaded_view.dart` | the shown week, month or day changes | **Not an alert**: they announce the new date range after the user pages. Keep. |
| O4 | **Manual import status**: `notice` cards (`surfaceContainerHigh`, live region) for sending, sent, failed or unknown outcomes and failed reads with Retry; an `alert` card in `errorContainer` with `error_outline` when files were deleted but not imported (`manualImportLoss`) | `app/features/activity/manual_import/import_status.dart` | the outcome of a manual import the user started, and its reads | **Keep** the outcome notices (they answer the user's action) and the loss card (files were lost: the user must know, and may act). **Quiet** the read failures (`textMuted`, Retry kept). |
| O5 | **Connection test result** when adding or editing a service: a panel with `error_outline` in `colorScheme.error` and the reason, "Review certificate" for an untrusted or changed certificate; a live-region progress while testing | `app/features/onboarding/test_result.dart` | the user pressed Test or Save | **Keep**: it answers the user's action and the user must act to continue. |
| O6 | **Backup export and import notices**: `CertificateWarning` with `danger: true` in a live region for a refused file, an import that changes trust, or an export problem; the plain-export notice; a live-region progress | `app/features/settings/backup/export_screen.dart`, `import_screen.dart`, `backup_page.dart`, `trust_warnings.dart`, `app/features/onboarding/certificate/certificate_widgets.dart` | the user exports or imports a backup | **Keep**: security warnings about a step the user is taking. |
| O7 | Selection bar count and library search progress (live regions) | `app/features/library/manage/selection_bar.dart`, `search_progress.dart` | the user selects items or runs a search | **Not alerts**: progress and counts of the user's own action. Keep. |

## 7. Notifications (local, on the device)

All are local: no push server, no FCM. One periodic worker, `notification-check`, every 15 minutes
at most, with a network connection, registered by `apps/arr_client/lib/app/background/periodic_check.dart`
only while at least one subscription is on. **Every kind is off by default**
(`NotificationSubscriptions.enabled` defaults to `false`, `packages/core/lib/src/storage/database.dart`),
per instance and per kind, switched in Settings > Notifications
(`app/features/settings/notifications/`). The first check after turning one on only takes a baseline.
`createChannels` in `app/app/background/device_notifications.dart` sets no importance, so every
channel has the plugin's default, `Importance.defaultImportance`: Android plays the sound but does
not show a heads-up pop-up. Android never lowers the importance of a channel that already exists, so
making a kind quieter needs a new channel id (slice 2 of discovery-first). Wording is in
`app/app/background/notice_wording.dart` and `app/src/l10n/app_en.arb`.

| # | Kind (channel id, channel name) | Trigger | Title | Default | Recommendation |
|---|---|---|---|---|---|
| N1 | `imported`, "Imports" | an import in the history since the last check (any service with history) | "Imported", body the raw release or item title | off | **Keep**, reworded as content ("Ready to watch: {title}", the title from the item, never the release name). It answers "what can I watch tonight". |
| N2 | `downloadProblem`, "Download problems" | a queue entry that needs attention (stalled, warning, error, download client unavailable, import blocked) or a failed download in the history, new or rising from warning to error | "Download needs attention" | off | **Health**: listed under a "Service health" group below the content kinds, posted to the one channel `serviceHealth` created with `Importance.low` (no sound, no heads-up), shared with N3 and N6; the old `downloadProblem` channel is deleted, with any per-channel settings the owner gave it. The subscription itself is kept. If the owner turned it on, offer once to turn it off (open question 3 of discovery-first). |
| N3 | `healthIssue`, "Server health" | a server health check at warning or error that is new or gets worse | "Server warning" / "Server error", body the health wording | off | **Health**, as N2: the shared `serviceHealth` channel, old `healthIssue` deleted. |
| N4 | `pendingRequest`, "Requests to approve" | a new pending Seerr request, for an approver | "New request", "{title}, requested by {user}" | off | **Keep** (someone is waiting on the owner). Content wording. |
| N5 | `ownRequestUpdate`, "Your requests" | one of your requests approved, declined, available, completed, partly available | "Request approved", "Request declined", "Now available", "Request completed", "Partly available" | off | **Keep**; "Now available" is the best content notification the app has. |
| N6 | `failedRequest`, "Failed requests" | Seerr could not send a request to Radarr or Sonarr | "Request failed", "{title}: Seerr could not send it to {server}" | off | **Health**, as N2: the shared `serviceHealth` channel, old `failedRequest` deleted. |
| N7 | `summary`, "Several events" | more than 5 notices of one service in one check | "{count} new events", "Open the app to see them." | follows the others | **Keep**; open Home instead of history. |

The settings screen's own snackbars (`changeFailed`, `notificationsStillNotAllowed`,
`notificationsSettingsFailed`) follow user actions: **Keep**. The background checker drives no in-app
banner or snackbar.

## 8. Old, loading and failed data: honest, but quiet

The repo's rules still hold for data and are not relaxed:

- Constitution, principle VI (`.specify/memory/constitution.md`): "Every screen MUST have loading,
  empty, error and stale-data states. One unreachable service MUST NOT block others."
- `docs/standards/coding-standards.md`: "Every screen handles loading, empty, error and stale states."
- `docs/standards/ui.md`: state with an icon or text as well as colour; missing data left out, not
  made up; errors say what happened and what to do next; no badges on things that are not new or
  actionable.

None of that needs alert styling. The quiet pattern:

| Data state | Pattern |
|---|---|
| Old (served from the cache, or a refresh failed but there is data) | A single dim dot (6 dp, `textDim`) and "Read at 20:04" in `labelSmall` `textDim`, after the rail heading or in the app bar. Semantics: "Last read at 20:04". Not a live region, no icon, no colour, no strip. Retry is pull to refresh and `AutoRetry`. |
| Refreshing with data shown | Nothing beyond the stamp (no progress strip over content). |
| Loading, no data yet | Skeleton posters or rows (no shimmer with reduced motion). |
| Failed, no data | On Home: the rail is left out, and the failure is listed in Service health. On a screen the user opened: the existing words and Retry, icon in `textMuted`, not `colorScheme.error`. |
| One service unreachable | Others are unaffected (as now); its mark in the services strip has the dim dot and "Not reachable". |
| Signed out | The one visible exception (section 1, H1a). |

## 9. The trade

Removing the Activity badge (A1) and the queue alerts box (A2), and turning an unreachable or
untrusted service into a dim dot (H1b, H2), removes the only prompts the app gives today for a
download stuck as "Needs manual import" or "Import blocked", and for "why is Home empty". This is
deliberate. What remains, so the owner can always find why content is missing (discovery-first
section 7.1, slices 5 and 6):

- Activity adds a quiet "Needs a look" chip with a plain count above the queue list when above 0,
  built on the existing `QueueStatusFilter.warning` filter and counting what A2 counts today; "Mark
  as seen" and "Show again" move to a quiet row shown while that filter is on.
- A title whose download needs attention says so in words on its page ("Not moving: needs manual
  import").
- The Tonight feed shows one quiet line per unreachable or untrusted-certificate service with the
  reason ("Sonarr is not reachable, so its shows are missing here"), opening the service page or
  the certificate review.
- Service health lists everything the band listed.

## 10. Summary

| Recommendation | Surfaces |
|---|---|
| Remove | H1 (band, except signed out), H1f, H1g, H3, T1 to T9 (with the tiles), S3, A1, A2 |
| Service health (quiet, from Settings) | H1c, H1d, H1e, H4, H5, S2, S8 (errors, connection, space), S10 and S14 providers, S13 application problems, S16, N2, N3, N6 |
| Quiet (restyle in place) | H1b, H2, H6, H7, S4 to S6, S8 (stalled, paused), S9, S11 to S15, L1 to L4, L6 to L10, A3, A5, A6, G4, G7, O1, O2, O4 (read failures) |
| Keep | H1a and S1 signed out (must act), S7, L5 missing (owner's colour key, with words), A4, G1 to G3, G5, G8, G9, N1, N4, N5, N7, O4 (outcomes and lost files), O5, O6 |
| Not alerts | O3, O7 |
