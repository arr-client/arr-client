# The Radarr page

What the Radarr service page shows beyond the library. The service page of a Radarr server has a row
of shortcuts; this note covers the one for the server itself.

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

## Import existing movies

**Import existing movies** among the shortcuts of a Radarr lists the folders of a root folder that
Radarr has no movie for. It works like [Import existing series](The-Sonarr-page) on the Sonarr page,
with a movie in place of a series. Only folders the server itself reports are listed, and the app
never browses the file system or types a path. Choose the root folder in **Options for every movie
you add**, with the monitoring, minimum availability, quality profile and tags that every new movie
gets. **Search for it now** is off here whatever you chose when adding one title.

Each folder is looked up by its name, with its year if it has one, and shows the best match with its
poster and one state, always a word with an icon and a colour: **Matched**, **Check this match**,
**No match**, **Already in library**, **Could not look up**, then **Adding**, **Added** or **Not
added** with the reason. A folder is **Matched** only when the title is the folder name and no other
movie of that name competes: when two movies share the name and the folder has no year to tell them
apart, it is **Check this match**: its checkbox stays off until you choose a result with **Change
match**. **Change match** opens a search for
another name, or `tmdb:` and a number. A movie chosen for two folders is added once.

**Add 3 movies** asks first, names the count and the service, and says that nothing is moved, copied
or renamed: each movie is added pointing at the folder it was found in. Each result is listed. A
result that the server never confirmed is read again from its list of unmapped folders: a folder
that has left it is shown as **Not listed any more** (it may have been added, check the library),
counted apart from the added ones and never sent again. **Retry** adds again only those that were not added, and
nothing is ever sent again by itself.
