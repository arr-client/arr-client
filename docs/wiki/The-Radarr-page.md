# The Radarr page

What the Radarr service page shows beyond the library. The service page of a Radarr server has a row
of shortcuts; this note covers the ones for the server itself and for the movie library as a whole.

## Statistics

The **Statistics** row opens totals and charts for this Radarr. It reads the movie list once, and the
quality profile and tag names, and nothing else; pull down or use the refresh button to read again.

- **Totals**: movies (and how many are monitored), on disk (and the share of all movies), missing
  (monitored movies that are out and have no file, and how complete the wanted ones are), not out yet
  (monitored, no file, not available yet), unmonitored (no file, not watched for) and the size on disk
  with the average size of a file.
- **Movies by state** (On disk, Missing, Not out yet, Unmonitored) and **by release status**
  (Announced, To be announced, In cinemas, Released, Deleted).
- The number of movies and the space they take by **quality profile**, by **decade** (oldest first),
  by **genre** and by **studio** (the eight biggest, the rest as Other), and by **tag**. **File
  quality** counts the movie files and their size by the quality Radarr reports for each file.

Every chart has a sentence that says what it shows and a **Show as table** button that swaps it for a
table of the same numbers. State is always a word and an icon as well as a colour. Size by root
folder is not drawn: the movie list gives each movie its folder, but the app does not read it.

## Server commands

The **Server commands** row lists three commands that run on the server, not on the phone, and go on
if you close the screen. Each asks first and says what it costs.

- **Update all** refreshes every movie from its metadata source and scans each movie folder. It can
  take minutes or longer on a large library.
- **RSS sync** asks every indexer for its newest releases and grabs any that match a wanted movie.
- **Search all missing** searches the indexers for every missing monitored movie. The question says how
  many movies that is, and that this can queue hundreds of searches, take hours and use up the daily
  search and grab limits of your indexers. With no missing monitored movie it asks nothing and says so.

A command the server already runs cannot be started again, whoever started it: the row says Queued or
Running until the server is done, then Done or Failed with the server's message. A command is sent
once and never repeated; if the answer is lost the row says the outcome is not known and what the server
runs is read again. A refresh of a single movie, started from the movie page, also holds Update all
while it runs.

## Status

The **Status** row opens what Radarr shows under System > Status, read only. Nothing here changes the
server: there is no Test, Restart, Shut down, Update, Backup or Run now.

- **Health**: every problem Radarr reports, worst first (Error, Warning, Notice), each with its icon,
  its level as a word, the sentence and the check it came from. The open button leads to the Servarr
  wiki page for that check, and only when the link is a web page.
- **Disk space**: each disk with what is free of the total and a bar. More than 80% used is a warning
  and more than 90% used is a danger.
- **Root folders**: each folder Radarr stores movies in, whether it is accessible, its free space and
  how many unmapped folders it holds.
- **Running now**: what the server is working on or has queued.
- **About**: version, branch, build time, package, runtime, operating system, database, app data and
  startup folders, URL base, mode, when it started and for how long it has been running.

Each block reads on its own: if one cannot be read it says so and offers **Retry**, and the others
stay. Pull down, or use the refresh button, to read all five again.

Under **More about this server** are three more read-only pages, the same as for Sonarr, see
[The Sonarr page](The-Sonarr-page): **Scheduled tasks**, **Updates** (Update available only when the
latest version is one Radarr can install) and **Events** (warnings and errors by default, 50 at a
time, up to 500).

The Radarr page has no dashboard yet, so these pages are reached from the Status row among its
shortcuts.
