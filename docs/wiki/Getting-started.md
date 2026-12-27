# Getting started

These guides describe `main`, which is ahead of v0.9.0-beta.1 (see [Home](Home)). The app needs Android
8.0 or later. Library, Discover, Activity and the entries of More appear only when a service in the
active profile can fill them.

## Add a service

1. Open **More**, then **Services**, then **Add service** (Home shows the service logos to start from
   while there are no services).
2. Choose the service. Each one is a card with its coloured mark, its name, its kind, what it is for
   and what its form asks for, grouped as Library, Downloads, Requests, Subtitles and Indexers (Home
   shows the same marks while there are no services, and the Services list shows them beside each
   service). Then enter its address, its sign-in and a name.
3. Press **Test connection**, then **Add service**. If the test fails you can still use
   **Save anyway**.

Radarr, Sonarr, Lidarr, Readarr (and Bookshelf, added as Readarr), Prowlarr and Bazarr sign in with
an API key. Seerr, Overseerr and Jellyseerr take a local account, a media server account or an API
key; a Seerr 3 with Jellyfin also offers Jellyfin Quick Connect (a code you approve in a Jellyfin app). qBittorrent takes an API key or a user name and password and is only read: for download
progress and in its read-only Torrents screens, and its Status page. The app's requests were run against six qBittorrent versions, but no qBittorrent screen was run on a phone or an emulator. The [connections page](https://github.com/arr-client/arr-client/blob/main/docs/user/connections.md#sign-in)
has the table with usual ports, and
[supported versions](https://github.com/arr-client/arr-client/blob/main/docs/user/supported-versions.md)
the minimum versions. Only Sonarr is verified; Radarr, Lidarr, Readarr, Bookshelf, Prowlarr, Bazarr and qBittorrent are
partly verified and the others are unverified. Lidarr was run as 2.0.7.3849 and 3.1.6.5079, as requests and a first look on an emulator, never on a phone; Lidarr 2.0.7.3849 could not sign in to qBittorrent 5.3.1
(4.4.5 worked); the minimum is Lidarr 2.0.7. Readarr 0.4.18.2805 also could not sign in to qBittorrent 5.3.1 (4.4.5 worked), while
Sonarr 4.0.20, Sonarr 5.0.0, Radarr 7.0.3 and Lidarr 3.1.6 signed in to both. The app sends no change to a Lidarr artist or a Readarr author while the server refreshes it, and a manual import warns before it is sent and reports
after when files were lost, but Lidarr and Readarr can still lose them. Readarr is only partly verified, as requests. Uploading a subtitle file to Bazarr
was sent to Bazarr 1.6.2 and 1.5.0 with `curl`, with no real subtitle provider and no phone. The dialog that offers the app's settings when the local network
permission stays denied was not tested on a device.

## HTTP and HTTPS

An address typed without `http://` or `https://` is taken as `https://`, and the form shows the
address it uses. The app never falls back to HTTP, because that would send your key unencrypted. If
your server has no HTTPS, type `http://`. HTTP works and shows no warning: use it only on a network
you trust, or inside a VPN.

## Certificates

A self-signed certificate, or one from your own authority, is not trusted at first and the test says
so. You can review its fingerprint and trust that certificate, or import your authority's
certificate; **Advanced** in the service form has the settings. See
[certificates](https://github.com/arr-client/arr-client/blob/main/docs/user/certificates.md). For
sub-paths, basic authentication and login pages in front of a service, see
[reverse proxies](https://github.com/arr-client/arr-client/blob/main/docs/user/reverse-proxies.md).

## If the test fails

The message says what happened: no answer, key rejected, not that kind of server, and so on. The
[connections page](https://github.com/arr-client/arr-client/blob/main/docs/user/connections.md#when-a-test-or-connection-fails)
lists them. After a rejected key or login the app stops trying that service until you edit it or
press **Retry**. From Android 17 it also asks before connecting to local addresses, when you open the
app with such a service saved, when you add one, or when you test one; see
[the permission](https://github.com/arr-client/arr-client/blob/main/docs/user/connections.md#local-network-permission).
A server on the phone's own hotspot or USB tether is not covered: the app cannot tell whether
Android requires the permission there, so put the phone and the server on one Wi-Fi network.

When a screen shows "The server did not answer" or a server error, it reads again by itself: when you come
back to the app, when the phone's network changes or returns, and once a minute while the message is shown
(never twice within 15 seconds). **Retry** still works at once. Only reading is repeated; nothing you
asked the server to change is ever sent again by itself, and a rejected key or a missing item is not retried.

## Profiles

A service has one address. To use another address when away from home, make a second profile and
change the addresses there. Use the profile button on Home to switch, or **Manage profiles** there
or under **More**, **Services**. A new profile can start empty or as a copy of another, with its
services, sign-in details and notification choices. You switch yourself; the app never changes
profile on its own. Only the active profile is shown and checked for notifications.

Home is one screen: rows of posters for what airs tonight, what comes out soon and what was just
added, and under them **Your services**, one small item for each service of the active profile. A tap
on a service opens its page. There are no views to choose between.

The options of a service let you edit, rename, disable, move or remove it. Removing it deletes its
saved sign-in details and data on the phone and changes nothing on the server.

Next: [Finding and adding titles](Finding-and-adding-titles).
