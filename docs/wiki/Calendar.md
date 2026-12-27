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

In the agenda and under Downloaded a movie shows its poster with the round status icon on it; a movie the service has no image of keeps a plain film icon. In the week view each row starts with a small poster of the show, movie, artist or book (initials of the title when there is no picture, or when third-party artwork is off); the title stays as text under it.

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
- Show releases not in my library: offered only when the profile has a Seerr, off by default and kept for
  each profile. When on, the coming movies and new series that Seerr lists, and that you neither have nor
  have asked for, appear in the agenda, the month and the week as outlined entries with a plus mark and the
  words "Not in library". Dates come from Seerr, which does not say whether a movie date is in cinemas or
  digital, so the app does not either. The app reads the first three pages of each of Seerr's two upcoming
  lists once when the option is on for the profile, then when you pull to refresh or press the refresh
  button, whenever the app returns to the front (anywhere in the app, while the option is on), and when you
  come back from a title or the request form, never on a timer, so a title far ahead may be missing. A
  title is matched with your library by its name, which is a guess, so a differently named title may show
  twice. Tap an entry to open its Seerr title page, where Request is; press and hold (or
  swipe in the agenda) for the quick request sheet. If Seerr cannot be read, the options say so once with
  Retry and the rest of the calendar stays.

Show unmonitored and Tags apply to Sonarr's episodes and to Radarr's movies; a movie with an in cinemas,
a digital and a physical date is on three days. Show unmonitored applies to Lidarr's albums too: off
leaves out an album that is not monitored and every album of an artist that is not monitored, and with it
on such an album without files reads Unmonitored. It does the same for Readarr's books and their authors.
Tags do not change albums or books. The other options apply to Sonarr's episodes.

## Daily shows in the week

In the Week view a daily show with episodes on several days is one wide cell, "Daily, 5 episodes", with
a bar of the statuses. Tap the cell or the name of the show to open it into a cell for each day, and tap
the name again to close it.

## Search from a row

Press and hold a missing episode, in the agenda, the month list, the week guide or Upcoming on Home, to open a menu with **Search** and **Interactive search**. **Search** is the automatic search of the series page: it starts at once, without asking, and a message says that the service accepted it or why it did not; after an accepted search the calendar is read again. **Interactive search** opens the release page of the episode. While a search is being sent to a service, its rows offer neither. Only an episode that has aired, is monitored and has no file offers the menu; a downloaded, downloading, unaired or not monitored episode does not, and a press and hold on it opens it as a tap does. A movie, album or book that reads Missing offers the same when its service can search. A screen reader lists both as actions of the row, named with the title, and says that the row has a menu. In the agenda you can also swipe such a row towards the end of the line (right, in a left to right language) to start the same search at once; the row names it as **Search** with an icon behind it, says the same result, and stays in place. A swipe towards the start does nothing. The month and week views have no swipe on a row, because swiping changes the view; use the press and hold menu or the screen reader actions there.

## Server commands

The sync button in the top bar of the calendar opens **Server commands** for each service the calendar shows: Update all, RSS sync and Search all missing. Each asks first, says how many it covers when the server tells it, and is refused while the same command is already running on that server. With several services, each has its own heading. The button is missing when no service in the profile can run them. See the Sonarr and Radarr pages for what each command does.
