---
date: 2026-12-27
title: "Recently added shows one poster per series with a count, so one busy show does not fill the rail"
---

Sonarr history gives one import record for each episode, and each record names the episode, not the series. The Recently added rail on Home took the newest 20 imports, so a season pack imported episode by episode could fill the rail with one show (#913).

- **Group by series, in the app.** An import now carries the series it belongs to (`ImportedItem.parentRef`, from the history record's `seriesId`) and the series title (`groupTitle`). Home groups the imports of the last 14 days by series reference (which includes the service it came from, so the same id on two services stays two posters), newest latest import first, and keeps the first 20 groups. No new request: the same history read is used.
- **Only episodes under a series are grouped.** A film, an album and a book stay one poster each, as before; an album is not gathered under its artist. An episode whose series is unknown stays on its own.
- **The caption says added.** The app does not know what was watched, so it never says new to you. A series with several episodes is titled by the series and shows "+3" under the title; a lone episode keeps its own title (series, number and episode) and a film its title, and both show the day, as before. A screen reader hears the full words: title, "3 episodes added" and the day.
- **Counts are exact within what was read.** Sonarr's recent imports are read in pages of 50, up to 5 pages, until a record older than 14 days. When the read stopped at that limit, or a later page failed, the caption is "3+" and a screen reader hears "At least 3 episodes added". A complete read is never marked. The mark is per service, so a cut off read of one service does not mark another.
- **The poster opens the series page,** also for a lone episode. The page does not yet put the new episodes first; that needs a change to the series page and is left for a later story.
- **Hero picks follow the grouping.** The Tonight pick and the More picks sheet take an import of an episode as its series, so one series is offered once. A calendar entry for an episode is not merged with it, because a calendar event does not carry its series.
- **Short on purpose.** The visible caption is only the number and a plus sign, because a word did not fit a 104 dp poster at the largest text size; the longer sentence is spoken.
- **Not done here.** The New music rail already shows one poster for each album (Lidarr's history is read one album at a time), and Radarr has one record per film, so neither needed a change. Books are not gathered under their author.
