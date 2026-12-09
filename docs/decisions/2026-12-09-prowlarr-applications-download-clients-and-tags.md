---
date: 2026-12-09
title: "Prowlarr applications, download clients and tags, read only (#520)"
---

A Setup tab on the Prowlarr screen lists the applications Prowlarr syncs to, its download clients and its
tags. It reads `GET applications`, `GET downloadclient`, `GET tag/detail` and `GET health` of Prowlarr
3.1.0.5799 and nothing else, with no query and no body. The tag names also show under each indexer on the
Indexers tab.

The path is `applications`, plural. The story and the audit wrote `application`, which Prowlarr 3.1.0.5799
answers with 404; `downloadclient` is singular, as written. `tag` is not read: `tag/detail` carries the
label and the ids of what uses the tag, so one read serves both the Tags section and the Indexers tab.

Recorded on throwaway containers of Prowlarr 3.1.0.5799 and Sonarr 4.0.20 on one podman network (both
removed with their network): a Sonarr application added with the sync level add and remove only and a tag, a
SABnzbd client answered by a stub (priority 5, turned on) and a Torrent Blackhole (priority 25, turned off),
and two tags. The answers were sanitised with `tool/sanitize_fixture.dart`. The closed list of
`tool/fixture_allow_list.dart` grew by three fields only: `syncLevel` (`disabled`, `addOnly`, `fullSync`),
`implementation` and `implementationName` (the kinds of application and download client Prowlarr has). The
names, tag labels and every `value` of a setting stay redacted, and a contract test checks that no recorded
value of a setting is anything but `redacted`, a number, a boolean or a list of zeros and that every address
in the recordings is `redacted.invalid`.

Prowlarr 3.1.0.5799 does not keep tags on a download client: a client saved with a tag answers with none. So
the tags of a client are neither read nor shown, and `tag/detail` has no client ids. A tag is used by
applications, indexers, indexer proxies and notifications; applications and indexers are named, the rest
counted.

Secrets. The `fields` of an application and of a download client hold API keys, passwords, user names and
addresses (`baseUrl`, `host`, `prowlarrUrl`), and `infoLink` and `configContract` sit beside them. The
readers in `models/setup_records.dart` read only `id`, `name`, `implementationName` (else `implementation`),
`syncLevel`, `enable`, `tags`, `protocol`, `priority` and, for a tag, `label` and the id lists; nothing
reads `fields`, and the models have no place to keep another text. As with the indexers, the whole answer is
decoded in memory and the rest is dropped before anything is stored, logged or shown. The test in
`secrets_test.dart` seeds a key, a password, a user name and an address into every field, every setting and
every other key of every answer, including health messages and failures, then checks the models, the log,
the cache and the requests; it fails when a reader is changed to take `infoLink`, or `fields`, into a name.
A widget test does the same for what the screen and its semantics say.

Problems. Prowlarr's health items of source `ApplicationStatusCheck` and `ApplicationLongTermStatusCheck`
are kept (message and level only). An application whose name is in the message shows the problem on its row,
in red for an error and orange for a warning; a message that names none in the list shows as its own row
above the list. The wording of these two messages was not recorded, since the stack had no indexer to sync
and so no failing application; the match by name follows Prowlarr's source, which lists the names.

Colours with icon and word: an application is green for full sync, amber for add and remove only, grey for
sync off or turned off, orange or red for a problem; a download client is green when on and grey when off;
a tag is blue-grey when something uses it and grey when nothing does.

Nothing is written. The allow-list gained only the three reads; the tests refuse `POST command` with
`ApplicationIndexerSync` (with and without application ids), every write to `applications`,
`downloadclient` and `tag`, and the schema, test and `forceSave` forms.

Not run: no screen was tried against a real server or a device; a failing application, an indexer carrying a
tag and the other implementations (Radarr, Lidarr, Readarr, LazyLibrarian, Mylar, Whisparr) were not
recorded, so those rows are checked against edited recordings only. The throwaway Prowlarr had no network, so
it had no real indexer.
