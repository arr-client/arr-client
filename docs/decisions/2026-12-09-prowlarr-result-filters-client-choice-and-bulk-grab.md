---
date: 2026-12-09
title: "Prowlarr result filters, the choice of a download client and a grab of several results (#522)"
---

## Decision

Filters. Above the found results sit a words box and the chips All protocols, Torrent and Usenet. A result
stays when its title or indexer name holds every word (case ignored, any spacing) and it is of the chosen
protocol. They only hide what is in memory: nothing is requested, a new search keeps them, and the count reads
"N of M results shown". When they hide everything the screen says the results are hidden, not lost, and offers
Show all results.

One grab is always confirmed. This is a change: until now a first grab of a result was sent on the tap, and only a repeat after an unknown outcome asked. Sonarr, Radarr, Lidarr and Readarr release grabs still have no confirmation. Prowlarr's now has one because the dialog is where the download client is chosen, and a tap that sends before a choice could be made would make the choice impossible. The dialog re-reads the grab state when it is confirmed: if the result was sent or is sending it sends nothing, and if its outcome became unknown meanwhile it asks again with the repeat wording; a second dialog for the same result cannot open while one is open. The selection of a batch never holds more than 10: a tick drops what the filters hide, and the Grab button is off for more. The confirmation says the result is sent once and lists the choice of a download
client: Prowlarr's own choice first and default, then each client that is turned on and of the result's
protocol, with its priority. Nothing else is offered: not a turned-off client, not a client of another
protocol, and nothing at all for a result of unknown protocol. The body is `guid`, `indexerId` and, only when
a client was chosen, `downloadClientId`. The answer and a refusal name the chosen client. The clients are read
with the safe models of the Setup tab (`downloadClientRecords`: id, name, protocol, enable, priority; never
`fields`), so no key reaches the dialog; if the read fails, or no client takes the protocol, the dialog says so
and Prowlarr chooses.

Several results. A select mode (at most 10 results, a number of this app, not of Prowlarr) adds a checkbox to
each shown result and a footer with the count and the Grab button. A result cannot be chosen when an earlier
grab of it is of unknown outcome (it can only be grabbed alone, with its own confirmation), when its protocol
is unknown, or when the client list was read and no client of its protocol is turned on. What is chosen is only
what the filters show. One confirmation names the count, the titles and, per protocol, the clients Prowlarr
chooses among. One `POST search/bulk` is sent once, with a list of `{guid, indexerId}` and nothing else. A
new search, or the filters hiding a chosen result, never sends a result that is not in the confirmation.

Prowlarr's bulk takes no client. `GrabReleases` in `SearchController.cs` passes `null` to
`SendReportToClient`, so one client cannot be chosen for several; the confirmation says so.

The answer of a batch is a list, one line per result. Accepted: Prowlarr named it in the answer.
Not reported as grabbed: the answer was 200 and did not name it. Prowlarr skips a result whose cache entry
expired, one whose indexer fails and one whose client fails, all without a word, so the app says it was not
reported and that the reason is not given, and marks it of unknown outcome. Outcome unknown: the request
got no answer, or one that cannot be read, or 404, 409 or 5xx, which Prowlarr can answer after it already
handed some results over (the loop has no rollback). Not sent: the request was not made or was refused before
any grab (400 with "Failed to grab any release", a rejected key, an unreachable server where the connection
failed). Left out: a result that was pending, accepted or of unknown outcome, which is not in the request.
Unknown and not-reported results are marked so that a second batch never contains them and a single grab asks
again first. A failed batch is never retried by the app.

The allow-list adds `POST api/v1/search/bulk` with a JSON list of closed objects of `guid` and `indexerId`,
and `downloadClientId` to the body of `POST api/v1/search`. The tests refuse any other field, the field in
other letter cases, a query, an empty or non-list body, and every other method on `search/bulk`.

## Evidence

Read from the public source of Prowlarr (`SearchController.cs`, `DownloadService.cs`,
`DownloadClientProvider.cs`, `ReleaseResource.cs`; untrusted, never run) and checked on a throwaway Prowlarr
3.1.0.5799 on a podman network, with a stub indexer for Newznab and Torznab, a stub SABnzbd that accepted,
one that refused the file, and a Torrent Blackhole; the containers and the network were removed afterwards.
The answers were sanitised with `tool/sanitize_fixture.dart` and its closed list, which needed no new field.
The recordings are `search_mixed`, `grab_client`, `grab_client_mismatch`, `grab_client_missing`,
`grab_client_refused`, `bulk_two`, `bulk_partial`, `bulk_refused`, `bulk_indexer_missing` and
`downloadclient_four`.

What the real server did:

- `downloadClientId` is honoured and echoed in the answer of a single grab.
- A client of another protocol is accepted: a Usenet result sent with the id of the torrent client answered
  200. Prowlarr does not check the protocol, so the app must not offer it, and the tests do not.
- A turned-off client, and an id that does not exist, answer 500 "Sequence contains no matching element"
  (`Single` over the turned-on clients). That is why a turned-off client is not offered.
- A client that refuses the file answers 500 with the client's own message, not 409. The 409 "Download client
  rejected release" is only for a release a client rejects as such; it was not reproduced and the wording of
  #513 is still from the source.
- Bulk with one grabbable and one unknown result answered 200 with the grabbed one only. Bulk with none
  grabbable, and an empty list, answered 400 "Failed to grab any release". A bulk where a client failed for
  one result and worked for another answered 200 with the other. A bulk with an indexer that does not exist
  answered 404 with nothing grabbed.
- With one client turned off and the other refusing, a bulk of two Usenet results answered 400 although each
  was tried: a 400 can follow real attempts that failed, and so it is "none grabbed", not proof that nothing
  reached a client.

Not run: no device, no emulator and no TalkBack pass; the screens were tested with fake servers and recorded
answers. The 409 wording of a duplicate, the answer of a stalled download of a real indexer and the bulk
timeout (30 seconds for a write, with 10 results at most) were not provoked.
