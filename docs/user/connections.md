# Connecting your services

How to add a service, what the app sends where, and what the test results mean.

These pages describe the app as it is on `main`, which is ahead of the latest pre-release,
[v0.5.0-beta.1](https://github.com/arr-client/arr-client/releases/tag/v0.5.0-beta.1).

See also [reverse proxies](reverse-proxies.md), [certificates](certificates.md),
[notifications](notifications.md) and [supported versions](supported-versions.md).

## Add a service

You choose the service, enter its address and sign-in, press **Test connection**, then save. If the
test fails you can still use **Save anyway**, for example to set up an address that only works from
somewhere else.

### Address

- Enter the address of the server, with its port if it is not the standard one for HTTP (80) or
  HTTPS (443). The app does not add the service's port for you.
- An address typed without `http://` or `https://` is taken as `https://`. The form then shows the
  address it uses.
- The app does not fall back to HTTP when HTTPS fails, because that would send your key or password
  unencrypted. If your server has no HTTPS, type `http://`.
- A sub-path is allowed, such as `https://media.example.net/radarr`.
- The address may not hold a user name, a password, a `?` or a `#`.

### Sign-in

| Service | Sign in with | Usual port |
|---|---|---|
| Radarr | API key | 7878 |
| Sonarr | API key | 8989 |
| Lidarr | API key | 8686 |
| Readarr, Bookshelf (add it as Readarr) | API key | 8787 |
| Prowlarr | API key | 9696 |
| Bazarr | API key | 6767 |
| Seerr, Overseerr, Jellyseerr | Local account, media server account or API key | 5055 |
| qBittorrent | API key (5.2 and later), or user name and password | 8080 |

- With a Seerr local account, enter its email address in the **User name** field.
- The media server account of Seerr is for Jellyfin and Emby accounts. Overseerr does not offer it,
  and signing in with a Plex account is not supported.
- Jellyfin Quick Connect is offered for a Seerr 3 that is set up with Jellyfin and where Quick Connect
  is turned on in Jellyfin. The app shows a code; you enter it in a Jellyfin app where you are signed
  in (profile, Quick Connect). No password is typed or stored: the app keeps only the session Seerr
  gives it, and asks for a new code when Seerr ends that session. The app asks every few seconds for
  five minutes and then stops; it stops at once when you cancel, close the form or leave the app.
  Jellyseerr 2 and Overseerr have no Quick Connect, and the app says so.
- A Seerr API key is an administrator's key. With an account, the app offers what that account is
  permitted to do. The Account screen of the Seerr page (the person icon) says who is signed in, how
  the app signed in and what the account may do; for a key it says that the key signs in as the first
  administrator of Seerr and may approve, decline and delete requests.

Under **Advanced** you can add HTTP basic authentication, custom headers and certificate settings.

## HTTP and HTTPS

Both work. The app allows unencrypted HTTP and shows no warning about it. Over HTTP, your API keys,
passwords and everything the app reads can be seen by anyone who can watch the network in between,
so use it only on a network you trust, or inside a VPN.

For HTTPS with your own certificate or certificate authority, see
[certificates](certificates.md).

## Local network permission

From Android 17, an app needs your permission to connect to devices on your local network. The app
asks only when a server needs it:

- the phone is on Wi-Fi or Ethernet, and
- either the server's name ends in `.local` (also when a VPN carries all traffic), or its address is
  a local one (such as a private or link-local address) and the traffic to that address does not go
  through a VPN.

The app explains why and then Android asks, at the first of these:

- when you open the app and a saved service needs the permission (for example after you imported
  your setup on another phone),
- when a service that needs it is added or imported while the app is open,
- when you test a connection that needs it.

The app asks once each time it is started, and never in the background. If you choose **Cancel**,
it does not ask again until the app is started again; the services then report **Local network
access not allowed**, and testing one asks again. If you deny it, or revoke it later, the service
reports the same, and after a revoke that message can take about a minute to appear. If Android no
longer shows the question, allow it in the system settings.

### A server on this phone's hotspot or USB tether

The app counts only the Wi-Fi and Ethernet networks the phone is connected to. A server on the
phone's own hotspot or USB tether is reached over an interface the app does not see, so the app
cannot tell whether Android requires the permission there and does not ask. This has not been tried
on a phone. If a local address gets no answer and the phone is on no Wi-Fi or Ethernet network, the
message says so and adds that for a hotspot or tether the app cannot tell whether Android allows the
connection. The way round it is to put the phone and the server on the same Wi-Fi network.

## When a test or connection fails

The test says which of these happened:

| Message | What to check |
|---|---|
| No answer | The server is running, the phone can reach it, the port, `http` or `https` |
| Server name not found | The spelling, and that the phone's network or VPN resolves the name |
| Certificate not trusted, Certificate changed | [Certificates](certificates.md) |
| API key rejected, Sign-in rejected | The key or login; a proxy that wants its own sign-in |
| Access refused | What the account is permitted to do on the server |
| Not a … server | The port, and the sub-path |
| Got a web page instead | A [proxy login page](reverse-proxies.md#login-pages-and-single-sign-on), or a wrong path |
| Redirected elsewhere | [Redirects](reverse-proxies.md#redirects) |
| Host name refused | The server's allowed host names |
| Server version not supported | [Supported versions](supported-versions.md) |
| Local network access not allowed | [The permission](#local-network-permission) |

After a rejected key or login, the app stops trying that service until you edit it or press
**Retry**. This avoids getting your phone or proxy banned by repeated attempts.

An action that changes something on a server is never sent a second time by itself. If the
connection breaks while it is under way, the app says the outcome is unknown; check before you try
again.

## Several addresses: profiles

A service has one address. To use another one when away from home, make a second profile (it can be
a copy, including sign-in details) and change the addresses there. You switch profiles yourself; the
app never changes profile or address on its own.

A disabled service gets no traffic and keeps its settings.

## What the app connects to

The app has no server of its own, no analytics and no ads. It connects to the services you add. It
also loads some artwork from public sites that your services name, such as `image.tmdb.org`, without
any key or password. Those sites see your IP address and what you load. You can turn this off with
**Artwork from public sites** in Settings.

## Keeping your setup

Sign-in details are stored encrypted on the phone, with a key held by Android's Keystore. Nothing of
the app is included in Android's cloud backup or in a transfer to a new phone.

To keep a copy or move to another phone, use **Export and import** in Settings. The export holds your
profiles, service names and addresses, accepted certificates, certificate authorities, settings and
notification choices.

- **With sign-in details** (API keys, passwords, custom headers), the file is encrypted with a
  passphrase of at least 10 characters. The passphrase cannot be recovered.
- **Without them**, the file is not encrypted. Anyone who gets it can read your addresses, and could
  change it before you import it.

An import shows what will be added or replaced, including address and certificate trust changes, and
changes nothing until you confirm. Profiles and services that the file does not name are kept.

## Reporting a problem

The **Diagnostic log** in Settings is kept only while the app runs. Passwords, tokens, keys and
address queries are removed from it, and it is shared only if you share it. Read it before you do.
