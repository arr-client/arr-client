# The calendar

The calendar shows what airs and what is released across your services. Its tabs are Agenda, Month,
Week and Downloaded. The two buttons at the top, Legend and Calendar options, are described below.

## The four views

- **Agenda**: a list of days from today, each with its releases. **Show later days** reads further
  ahead.
- **Month**: a grid of the month. Each day shows small markers, an icon and a colour for each status with how many, and a screen reader reads the counts as words. Tap a day to list its releases below the grid, use the arrows to change month and **Go to today** to come back. Above the grid a summary counts what is in view, and a chart shows the releases
  of each day with the downloaded part filled.
- **Week**: a TV guide for seven days. Each row is a show with its poster and each column a day, so you see at a glance
  which days a show airs on. Use the arrows for the previous and next week, and **Go to today** to come back. Tap a cell to open the
  episode; a cell that holds several episodes of one show (with Collapse episodes of one show on)
  opens the series.
- **Downloaded**: what was imported on a day, today first, with arrows to step through days.

In the agenda and under Downloaded a movie shows its poster with the round status icon on it; a movie the service has no image of keeps a plain film icon. In the week view each row starts with a small poster of the show, movie, artist or book (initials of the title when there is no picture, or when third-party artwork is off); the title stays as text beside it.

The week and the month start on the day you chose in **Settings**, **Dates and times** (see
[Settings](Settings)). The app remembers the view you last used, for each profile. The filter button
chooses which services are shown.

## What an episode says

Every Sonarr episode shows one of six statuses, each with an icon, a word and a colour. The colour is
never the only sign. A row has the picture with a round status icon on it and the tinted row says the
rest; the word is written under the title only for On air now, Not yet aired and Unmonitored, and a
screen reader reads it for every status together with the full date. They are tested in this order, and the first that fits wins:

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

- Show unmonitored: off by default, as Sonarr's Monitored only. Turning it on asks Sonarr, Radarr,
  Lidarr and Readarr for unmonitored episodes, movies, albums and books too.
- Collapse episodes of one show: one entry a day for each show, with the number of episodes and how many
  have each status. Tap it to see the episodes.
- Show episode information: off shows only the show's name.
- Premieres only: only the first episode of a series or of a season.
- Tags: show only the shows and movies with one of the chosen tags.

Show unmonitored and Tags apply to Sonarr's episodes and to Radarr's movies; a movie with an in cinemas,
a digital and a physical date is on three days. Show unmonitored applies to Lidarr's albums too: off
leaves out an album that is not monitored and every album of an artist that is not monitored, and with it
on such an album without files reads Unmonitored. It does the same for Readarr's books and their authors.
Tags do not change albums or books. The other options apply to Sonarr's episodes.

## Daily shows in the week

In the Week view a daily show with episodes on several days is one wide cell, "Daily, 5 episodes", with
a bar of the statuses. Tap the cell or the name of the show to open it into a cell for each day, and tap
the name again to close it.

## Server commands

The sync button in the top bar of the calendar opens **Server commands** for each service the calendar shows: Update all, RSS sync and Search all missing. Each asks first, says how many it covers when the server tells it, and is refused while the same command is already running on that server. With several services, each has its own heading. The button is missing when no service in the profile can run them. See the Sonarr and Radarr pages for what each command does.
