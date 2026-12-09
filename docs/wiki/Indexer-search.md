# Indexer search

Needs a Prowlarr service. **More**, **Indexer search** has three tabs.

## Search

Type a search term and press search. Nothing is searched until you ask: a search asks every chosen
indexer, and some indexers count each search against a daily limit. A search can take up to two
minutes and the results are not kept if you leave the screen. An indexer that fails a search is left
out without a warning.

**Filters** limits the search to chosen indexers and categories; where nothing is chosen, every
indexer and every category is searched. It also holds the kind of search: Text, Movie, TV, Audio or
Book. A search by kind may find fewer results than a text search, because an indexer answers it only
when it supports that kind. Changing the filters does not search. A notice over the results says
that they are from the earlier search, and **Search again** repeats the search with the new filters.

A search asks each chosen indexer for up to 100 results. If an indexer sent all 100, the list says so
and that it may be cut off. Where Prowlarr says that indexer can send more, **Show the next 100**
asks only the cut-off indexers for the next 100, once per press, and adds what they send to the
list. It may count against their limits, and nothing is asked until you press it. Where the indexer
cannot send more, or the app could not read whether it can, the app says so and shows no button;
narrow the search with a more exact term, a category or a kind instead.

A result shows its indexer, size, age and peers, and, where the indexer sent them, its categories,
number of files, how often it was grabbed, the day it was published and its flags (for example
Freeleech). A fact the indexer did not send is left out.

A result can be grabbed: Prowlarr sends it to its download client. If it cannot, for example because
it has no download client for that kind of result, the app says so. If the app cannot tell whether
a grab arrived, it does not send it again by itself; check the download client first.

## Indexers

Lists the indexers, whether they are turned on, and when one is paused after failures. A paused
indexer reads as paused (orange) and not as turned on, because Prowlarr does not search it until
the time passes; one that is turned off reads as turned off (grey). If Prowlarr's failure status
cannot be read, the indexers are still listed with a note and a button to read it again, and the
search filters still offer them. Prowlarr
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
