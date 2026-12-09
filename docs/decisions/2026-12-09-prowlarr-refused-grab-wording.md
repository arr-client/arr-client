---
date: 2026-12-09
title: "Prowlarr refused grab is worded from what the server said (#513)"
---

## Decision

A grab that Prowlarr answers with 409 shows the server's own message, shortened and cleaned of addresses and keys by the network layer, in one of three ways. A message that names the download client is shown as the client's refusal. A message that names the indexer is worded as the indexer not giving Prowlarr the download, and says nothing was sent to a download client. Any other message is shown after "Prowlarr refused the grab", and no message says only that Prowlarr refused the grab and gave no reason.

A grab answered with 500 says that Prowlarr failed to hand the result to a download client, that there may be no client, the client may not be reachable or Prowlarr may have failed otherwise, and to look at the download client and Prowlarr. It does not say the result was not sent.

No refusal text says to try another result or to search again, because a repeat could download twice. The grab is still sent once and never retried; an unknown outcome keeps its confirmation before a second grab.

## Evidence

The wording of the two 409 messages ("Download client rejected release: ..." and "Getting release from indexer failed") is taken from Prowlarr's source as described in #513. They are not recordings: no throwaway Prowlarr was started for this change, so they are not in the versioned fixtures. They are constants in `packages/modules/prowlarr/test/contract/grab_wire_test.dart`, named as not recorded, and are sent through the real network client to test the path from body to wording. The indexer wording is used only for exactly "Getting release from indexer failed"; the client wording only for a message that starts "Download client rejected release", and then shows what follows. The real wording is still to be confirmed by the real-server round.
