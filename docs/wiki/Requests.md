# Requests

Requests need a Seerr service in the active profile. Overseerr and Jellyseerr are supported on a
best-effort basis; add them as Seerr (see
[supported versions](https://github.com/arr-client/arr-client/blob/main/docs/user/supported-versions.md)).

## Ask for a title

- **Discover**, **Browse** lists Trending, Popular and Upcoming titles and has a search.
- The app-wide search also shows Seerr results, with their status (waiting for approval, processing,
  partly available, available, and so on).
- Open a title and press **Request** (or **Request in 4K**). For a series you choose seasons; some
  servers take only all remaining seasons together. The app checks what your account may do, and says
  when it may not request, or when the title is already available or requested.
- A request quota screen shows how much of your account's limit is used, where the server has one.

If the connection breaks while a request is sent, the app says it does not know whether it arrived
and does not send it again by itself. Check the status first.

## Manage requests and issues

The Requests and Issues tabs, and the request lists on Home, are on `main` and not in
v0.1.0-beta.1, which has no request or issue management.

When your account may, **Discover** also has **Requests** and **Issues** tabs. Requests can be
approved, declined (asks first), retried or deleted (asks first; files and downloads stay). Issues can
be commented on, resolved or reopened, and you can report one from a title. Home shows requests
waiting for approval and your own requests.

Seerr can also notify you; see [Notifications](Notifications).

Back to [Home](Home).
