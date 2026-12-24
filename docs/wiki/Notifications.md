# Notifications

The phone makes the notifications itself: there is no push service and no server of the project.
1. Open **More**, **Settings**, **Notifications**.
2. Switch on what you want for each service. All are off at first. From Android 13, Android asks for
   the notification permission when you turn on the first one.

You can be told about imports, failed downloads, health problems (Sonarr, Radarr, Lidarr, Readarr,
Prowlarr), new requests waiting for approval, and your own requests being approved, declined or
available (Seerr), and requests that Seerr could not send to Radarr or Sonarr. Bazarr and qBittorrent give none. Bazarr's health problems show on its page and the Service health page, but the app does not offer to notify you of them. Bazarr had no health reading before, so no one had that notification switched on; a health notification that is already on for a service keeps working and can still be turned off. Turning one on starts from what the server
shows now. A Radarr import or download problem names the movie when Radarr knows it, and the release name
when it does not; tapping a download problem opens its queue entry. Imports read "{title} is ready to watch" ("{title} was imported" for an album or a book). Download problems, health problems and failed requests are listed under **Service health** and share one quiet Android channel: no sound, no vibration and no pop-up. The first start after the update that made them quiet switches off, once, any of these three that were on; turn one back on and it stays on. A restored backup file never turns them on. Android's settings have a channel for the content kinds and that quiet one. Tapping one opens the related screen.

Delivery is not immediate and not guaranteed: the app checks at most every 15 minutes, Android
decides when, battery saving can delay or stop checks, and only the active profile is checked.
Delivery has not yet been verified on a physical device. Read the details, and what to do about
battery saving, in
[the notifications page](https://github.com/arr-client/arr-client/blob/main/docs/user/notifications.md).

Back to [Home](Home).
