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
