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

Lists the indexers, whether they are turned on, and when one is paused after failures. Prowlarr
reports failures only for indexers it has paused, so an indexer with no failure shown may still have
failed. Prowlarr health problems also show on Home, and can be notified (see
[Notifications](Notifications)).

## Statistics

The Prowlarr page has a **Statistics** entry. Choose 7, 30 or 90 days; the app asks Prowlarr for that
period and shows it read only.

- Totals: queries, grabs, failures and the average response time of all indexers.
- Worth a look: the indexer with the highest failure rate, the slowest one and the one most grabbed
  from. A failure rate of one in ten or more is called "Failing often" and an average response of two
  seconds or more is called "Slow", each with a colour, an icon and those words. Below that the same
  indexers are still named, without the warning.
- Charts: queries and grabs by indexer, failure rate by indexer, and average response time. A chart
  names the ten biggest; **Show as table** lists every indexer with the same numbers, for a screen
  reader too.
- A failed query counts beside the answered ones: an indexer with 4 answered and 1 failed query was
  asked 5 times.
- Tap a figure to open the indexers list with only that indexer; **Show all indexers** lifts the choice.
- If Prowlarr cannot be read, the last numbers stay with their age. If it has no figures for the period
  (no indexer was searched), the screen says so.

## The Prowlarr page and its Home tile

Open Prowlarr from Home. The page counts your indexers in words, with an icon and a colour each:

- **Turned on** (green): on and not paused.
- **Paused after failures** (orange): on, but Prowlarr has paused it until a time that has not passed.
- **Turned off** (grey): turned off in Prowlarr.

Under **The last day** it shows how many queries were sent to the indexers and how many grabs were made. Health
messages, and shortcuts to Indexer search (with its Search and Indexers tabs) and Statistics, follow.

The Home tile shows the same counts. Nothing is sent when you open the page or Home: the app only reads the
indexers, their status and their figures, once for the page and the tile together. If a read fails, the last
counts stay with their age, and a count that was never read is not shown.

Back to [Home](Home).
