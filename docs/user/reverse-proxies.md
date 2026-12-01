# Reverse proxies

Reaching your services from outside your network (VPN, reverse proxy or port forwarding) is up to
you. This page says what the app does behind a reverse proxy. Back to
[connecting your services](connections.md).

## Sub-paths

Put the whole address in the **Address** field, sub-path included:
`https://media.example.net/sonarr`. The service usually has to be told about the sub-path too
(called "URL Base" in Sonarr, Radarr and others).

## Basic authentication and custom headers

If the proxy asks for HTTP basic authentication, or expects a header of its own, fill it in under
**Advanced**. The app sends these with its requests to that service only, never to another host.

- A basic authentication user name cannot contain a colon.
- Header names and values must be plain ASCII. `Host` and `Content-Length` cannot be set.
- A header the app sets itself, such as the API key or the basic authentication, replaces a custom
  header of the same name.
- Over `http://`, all of these are sent unencrypted.

### qBittorrent behind basic authentication

- An API key cannot be combined with basic authentication: both use the `Authorization` header.
- With a user name and password, qBittorrent 5.2 and later also reads basic authentication as its own
  sign-in. It works only if the proxy removes the header before passing the request on, or if both
  user names and both passwords are identical. Repeated failures can get the proxy's address banned,
  and the app does not retry a rejected sign-in by itself.

## Login pages and single sign-on

The app cannot sign in through a web page. A proxy that puts a browser login in front of a service
(single sign-on, an authentication portal) does not work as it is. The app then reports **Got a web
page instead**, **Redirected elsewhere**, or a rejected sign-in, depending on how the proxy answers.

What works instead: let the proxy accept basic authentication or a secret header from the app, or
let the service's API paths through without the web login, so that the service's own key or login
protects them. Letting paths through removes a layer of protection; decide that knowingly.

The paths the app uses, below any sub-path:

| Service | Paths |
|---|---|
| Sonarr, Radarr | `/api/v3/` |
| Lidarr, Readarr, Prowlarr | `/api/v1/` |
| Bazarr | `/api/` |
| Seerr, Overseerr, Jellyseerr | `/api/v1/`, and `/imageproxy/` for posters |
| qBittorrent | `/api/v2/` |

## Redirects

The app follows a redirect only when it is reading, and only to the same scheme, host and port. It
does not follow a redirect to another address, so your sign-in details and headers are not sent
there, and it does not send a change a second time. This includes a redirect from `http` to
`https`: enter the `https` address.

## Host names

Some servers refuse requests that use a host name they do not know, which the app reports as **Host
name refused**. Add the name to the server's allowed host names, or have the proxy send one it
accepts. qBittorrent answers such a request like a wrong password, so after **Sign-in rejected**
check its Web UI host name settings as well.

## Timeouts

The app waits up to 2 minutes for a release search of a title, an indexer search and a manual
subtitle search. A proxy with a shorter read timeout cuts them off. When a proxy answers 502 or 504 to an action that changes something, the app reports the
outcome as unknown and does not send it again.

## Not supported

- Client certificates (mutual TLS).
- An outbound HTTP proxy between the phone and your services. The app connects directly and does not
  use proxy settings for them.
- Browser-based sign-in in front of a service, as described above.
