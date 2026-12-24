# Notifications

The phone makes the notifications itself: there is no push service and no server in between. From
time to time the app asks your services what is new. Back to
[connecting your services](connections.md).

This page describes the app as it is on `main`, which is ahead of the latest pre-release,
[v0.5.0-beta.1](https://github.com/arr-client/arr-client/releases/tag/v0.5.0-beta.1).

## Turn them on

All are off at first. Open **More**, **Settings**, then **Notifications**, and switch on what you want for each
service. From Android 13, Android asks for the notification permission when you turn the first one
on. A new service appears in the list once the app has reached it.

| Notification | From |
|---|---|
| Item imported: "{title} is ready to watch" (for an album or a book, "{title} was imported") | Sonarr, Radarr, Lidarr, Readarr |
| Download failed or needs attention | Sonarr, Radarr, Lidarr, Readarr |
| Health problem: a new one, or a warning that becomes an error | Sonarr, Radarr, Lidarr, Readarr, Prowlarr |
| New request waiting for approval | Seerr, Overseerr, Jellyseerr |
| My request approved, declined or available (also partly available, or completed) | Seerr, Overseerr, Jellyseerr |
| Request that could not be sent to Radarr or Sonarr | Seerr, Overseerr, Jellyseerr |

The failed request notification names the title and says Seerr could not send it to Radarr (a movie) or Sonarr (a series); it does not say why, because the server does not say. An account that manages requests is told of every failed request, any other account only of its own. You are told once for each try: a request that you retry and that fails again tells you again, and one that stays failed does not. Tapping it opens the Requests screen. A request that had already failed when you turned the switch on is not reported.

Bazarr and qBittorrent give no notifications.

Download problems, health problems and failed requests are listed under **Service health** on the settings screen. They are quiet: one Android channel named "Service health", with no sound, no vibration and no pop-up, so a stalled download does not interrupt you. When more than five notices of one service arrive in one check and all are of these kinds, the single summary is quiet too. Everything is off until you turn it on. The first time you open the app after the update that made them quiet, any of these three you had turned on is switched off, once, so the app stops alerting you; turn one back on and it stays on. Restoring a backup file brings back the content switches as they were but never turns these three on. Turning one on starts from what the server shows now: older events are not reported. Android's
settings list a channel for each kind of content (imports, requests to approve, your requests, several events) and the one quiet channel, where you can change sound and importance. Tapping a
notification opens the related screen.

## Delivery limits

Notifications are not immediate and not guaranteed.

- The app checks at most every 15 minutes, and only while the phone has a network connection.
- Android decides when a check actually runs. Battery saving, especially on some devices, can delay
  checks for much longer or stop them. Allowing the app unrestricted battery use helps.
- A check only reaches what the phone can reach at that moment. A service that is only on your home
  network is not checked while you are away without a VPN.
- If a service cannot be reached, nothing is notified for it. What is new is reported at the next
  successful check, as far as the server still shows it. A warning that came and went in between is
  not seen.
- More than 5 events of one service in one check become a single summary.
- Only the active profile is checked. After a switch of profile, or when you enable a disabled
  service, it starts from its current state: what happened meanwhile is not notified.
- While notifications are not allowed for the app, no check is made.
- A background check never asks for the
  [local network permission](connections.md#local-network-permission), and a service whose sign-in
  was rejected is not tried again until you edit it or press **Retry**.

If Android has dropped the scheduled check, opening the app schedules it again.

Delivery has not yet been verified on a physical device.
