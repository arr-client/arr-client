---
date: 2026-12-09
title: "Prowlarr refused grab is worded from what the server said (#513)"
---

## Decision

A grab that Prowlarr answers with 409 shows the server's own first message, shortened and cleaned of addresses and keys by the network layer, by exact rules. A message that starts "Download client rejected release" is shown as "The download client rejected it: " followed by what comes after that start, or as "The download client rejected it." when nothing follows. A message that is exactly "Getting release from indexer failed", ignoring case and a trailing full stop, is worded as Prowlarr not getting the download from the indexer, with nothing sent to a download client. Any other message, including one that only mentions the indexer or the download client, is shown after "Prowlarr refused the grab: ". With no message, the text says that Prowlarr refused the grab and gave no reason.

A grab answered with 500 says that Prowlarr failed to hand the result to a download client, that there may be no client, the client may not be reachable or Prowlarr may have failed otherwise, and to look at the download client and Prowlarr. It does not say the result was not sent.

No refusal text says to try another result or to search again, because a repeat could download twice. The grab is still sent once and never retried; an unknown outcome keeps its confirmation before a second grab.

## Evidence

The wording was recorded in the real-server round of #523 on throwaway containers of Prowlarr 3.1.0.5799 (and the same answers on 1.17.2.4511, 1.19.0.4568, 1.29.2.4915 and 2.7.0.5723). A grab of a torrent that qBittorrent 5.3.1 already held answered 409 "Download client rejected release: QBittorrent rejected the torrent file due to a conflict"; an indexer link that fails (500 or 404 from the indexer) answered 409 "Getting release from indexer failed"; a stub client that answers "Fails." answered 500 "Download client failed to add torrent"; a stub client that answers 500 and one that is stopped answered 500 "Failed to connect to qBittorrent" (two spellings, "check" and "please check"); no download client answered 500 "Torrent Download client isn't configured yet"; a result no longer in Prowlarr's cache answered 404 "Couldn't find requested release in cache, try searching again"; a client id that does not exist answered 500 "Sequence contains no matching element".

They are the fixtures `grab_client_rejected`, `grab_indexer_failed`, `grab_client_refused`, `grab_client_unreachable`, `grab_no_client`, `grab_expired` and `grab_client_missing` of `packages/modules/prowlarr/test/fixtures/3.1.0.5799`, sanitised with `tool/sanitize_fixture.dart`. Only those fixed server messages were added to the closed `message` list of `tool/fixture_allow_list.dart`; every `description` (a stack trace with paths and addresses) stays redacted. `packages/modules/prowlarr/test/contract/grab_wire_test.dart` sends them through the real network client and no longer holds constants taken from source.
