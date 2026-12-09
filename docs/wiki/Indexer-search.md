# Indexer search

Needs a Prowlarr service. **More**, **Indexer search** has two tabs.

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

A result shows its indexer, size, age and peers, and, where the indexer sent them, its categories,
number of files, how often it was grabbed, the day it was published and its flags (for example
Freeleech). A fact the indexer did not send is left out.

A result can be grabbed: Prowlarr sends it to its download client. If it cannot, for example because
it has no download client for that kind of result, the app says so. If the app cannot tell whether
a grab arrived, it does not send it again by itself; check the download client first.

## Indexers

Lists the indexers, whether they are turned on, and when one is paused after failures. Prowlarr
reports failures only for indexers it has paused, so an indexer with no failure shown may still have
failed. Prowlarr health problems also show on Home, and can be notified (see
[Notifications](Notifications)).

Back to [Home](Home).
