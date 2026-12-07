# Notifications

The phone makes the notifications itself: there is no push service and no server of the project.
This is not in v0.1.0-beta.1.

1. Open **More**, **Settings**, **Notifications**.
2. Switch on what you want for each service. All are off at first. From Android 13, Android asks for
   the notification permission when you turn on the first one.

You can be told about imports, failed downloads, health problems (Sonarr, Radarr, Lidarr, Readarr,
Prowlarr), new requests waiting for approval, and your own requests being approved, declined or
available (Seerr). Bazarr and qBittorrent give none. Turning one on starts from what the server
shows now. A Radarr import or download problem names the movie when Radarr knows it, and the release name
when it does not; tapping a download problem opens its queue entry. Android's settings have a channel for each kind. Tapping one opens the related screen.

Delivery is not immediate and not guaranteed: the app checks at most every 15 minutes, Android
decides when, battery saving can delay or stop checks, and only the active profile is checked.
Delivery has not yet been verified on a physical device. Read the details, and what to do about
battery saving, in
[the notifications page](https://github.com/arr-client/arr-client/blob/main/docs/user/notifications.md).

Back to [Home](Home).
