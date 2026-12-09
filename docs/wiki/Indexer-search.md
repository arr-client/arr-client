# Indexer search

Needs a Prowlarr service. **More**, **Indexer search** has two tabs.

## Search

Type a search term. **Filters** limits the search to chosen indexers and categories; where nothing
is chosen, everything is searched. A search can take up to two minutes and the results are not kept
if you leave the screen. An indexer that fails a search is left out without a warning.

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

Back to [Home](Home).
