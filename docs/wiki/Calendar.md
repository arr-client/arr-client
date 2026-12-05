# The calendar

The calendar shows what airs and what is released across your services. Its tabs are Agenda, Month,
Week and Downloaded. The two buttons at the top, Legend and Calendar options, are described below.

## What an episode says

Every Sonarr episode shows one of six statuses, each with an icon, a word and a colour. The colour is
never the only sign. They are tested in this order, and the first that fits wins:

1. Downloaded: the episode has a file.
2. Downloading: the episode is in the queue, or Sonarr has grabbed it.
3. Unmonitored: Sonarr is not looking for it (the episode or its series is not monitored).
4. On air now: the time is between the air time and the end of the runtime.
5. Missing: it has aired, its runtime is over, and there is no file.
6. Not yet aired: everything else.

The Legend button explains these in the app.

## Markers

Under an episode the calendar can show markers, each with an icon and a word: Series premiere, Season
premiere, Midseason finale, Season finale, Series finale, Special, Cutoff not met, Missing absolute
number and Scene numbering not verified. They come from what Sonarr reports about the episode. The
first episode of a season is a season premiere, and of season 1 the series premiere. Cutoff not met is
only shown when Sonarr sends the file of the episode with the calendar; some older versions do not.

## Options

The Calendar options button opens a sheet. The choices are kept for each profile.

- Show unmonitored episodes: off by default, as Sonarr's Monitored only. Turning it on asks Sonarr for
  unmonitored episodes too.
- Collapse episodes of one show: one entry a day for each show, with the number of episodes and how many
  have each status. Tap it to see the episodes.
- Show episode information: off shows only the show's name.
- Premieres only: only the first episode of a series or of a season.
- Tags: show only the shows with one of the chosen tags.

The options apply to Sonarr's episodes. Movies, albums and books are not changed by them.

## Daily shows in the week

In the Week view a daily show with episodes on several days is one wide cell, "Daily, 5 episodes", with
a bar of the statuses. Tap the cell or the name of the show to open it into a cell for each day, and tap
the name again to close it.
