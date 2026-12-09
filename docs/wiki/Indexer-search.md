# Indexer search

Needs a Prowlarr service. **More**, **Indexer search** has three tabs.

## Search

Type a search term. **Filters** limits the search to chosen indexers and categories; where nothing
is chosen, everything is searched. A search can take up to two minutes and the results are not kept
if you leave the screen. An indexer that fails a search is left out without a warning.

A result can be grabbed: Prowlarr sends it to its download client. If it cannot, for example because
it has no download client for that kind of result, the app says so. If the app cannot tell whether
a grab arrived, it does not send it again by itself; check the download client first.

## Indexers

Lists the indexers, whether they are turned on, and when one is paused after failures. Prowlarr
reports failures only for indexers it has paused, so an indexer with no failure shown may still have
failed. Prowlarr health problems also show on Home, and can be notified (see
[Notifications](Notifications)).

**History of this indexer** under an indexer opens the History tab for that one.

## History

What Prowlarr recorded, newest first: searches an indexer answered, releases grabbed, RSS reads,
sign-ins and information reads. Each row says what happened, which indexer, the text that was
searched (as typed), the release that was grabbed, how many results came back, the download client,
when, and whether it succeeded. A row is green for a search that worked, purple for a grab, grey for
the other events that worked and red for anything that failed; the word Succeeded or Failed is
always written too. A kind of event the app does not know shows the name the server gives it.

The chips choose one kind of event; **Failures only** keeps what failed; **Indexers** chooses one or
more indexers, and where none is chosen all are shown. Older events load on request with **Show
older**. If a read fails, the events already read stay with how old they are, and a retry button.

Reading only: nothing is marked as failed or removed, and the addresses Prowlarr records for each
request are not shown, because they can hold an indexer's key.

Back to [Home](Home).
