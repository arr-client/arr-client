# arr-client wiki

arr-client is a free, open-source Android client for the *arr services you host yourself.

## Installing

The latest pre-release,
[v0.9.0-beta.1](https://github.com/arr-client/arr-client/releases/tag/v0.9.0-beta.1), can be
installed from its release page; most phones need the `arm64-v8a` APK. It is not on any app store.
These guides describe `main`, which is ahead of the pre-release. The
[release notes](https://github.com/arr-client/arr-client/blob/main/docs/release-notes/v0.9.0-beta.1.md)
say what it holds and what was checked. You can also
[build the app from source](https://github.com/arr-client/arr-client#build-from-source).

## The Home screen

Home is the Tonight feed: one title to start with, then rows of posters, drawn from the services of the active profile, and nothing else. There are no views to choose between. From the top:

- **The title to start with**: a wide picture of one title that your services already know, with one line saying why and an **Open title** button. The pick is the first that applies: an episode that airs today and is downloaded; a film or episode that arrived today; one that arrived yesterday; one of today that is not downloaded yet (it says so and uses the right tense: "Airs tonight at 20:30, not downloaded yet", "Aired earlier today, not downloaded yet", "Out today, not downloaded yet", or "Still downloading"); films, series, episodes, albums and books can be picked, never artists or authors; an album is picked when it arrived today or yesterday, was added in the last 7 days, or comes out in the next 7 days with every track on disk ("Out this week, all tracks downloaded"), and an album that is not complete never is; a book is picked when it arrived today or yesterday, or comes out in the next 7 days with its file on disk ("Out this week, downloaded"), and a book that is not downloaded never is, and nothing says whether you have read it, because the app cannot know; one added in the last 14 days (7 for an album). An album leads with its square cover on a blurred, darkened copy of itself, the artist and album name, the reason and one **Open album** button, since the app does not play music. A book leads with its cover, tall and large, on a blurred, darkened copy of itself, the author and title, the reason and one **Open book** button. Within the same reason the pick changes once a day, so it does not jump on every visit; it never says you have or have not watched anything. With no fanart, or with third-party artwork off, the title stands on a plain dark block and no picture is asked for. When the last read failed, "Read at" and the time stay under it. When nothing is known there is no title, and Home says so as before.
- **What to watch tonight**: **More picks**, under the title, opens a sheet of up to six titles from the same data, each with its reason and Downloaded or Not downloaded yet in words. **Downloaded only** is on to begin with; **All**, **Movies**, **Series**, **Music** and **Books** narrow the list; **Something else** moves on to the next title. With nothing to list it says "Nothing new arrived this week" and offers **Show everything** and, where there is a Discover tab, **Look in Discover**. Length and mood are not offered, because no service knows them for a title.
- **Tonight**: what airs or comes out today, soonest first.
- **Coming soon**: shows, films and books for the next 30 days.
- **Recently added**: what was imported in the last 14 days, newest first.
- **New music**: albums imported in the last 7 days, as square covers.
- **Music coming soon**: albums out in the next 14 days.
- **Your services**: at the bottom, one small item for each service. A tap opens its page. A service that is not reachable or needs its sign-in says so in words under its name. **Manage services** and **Service health** are below the items.

A row appears only when there is something in it, holds at most 20 posters, and opens a title with a tap; **See all** opens the calendar or the library. Each poster says in words what it is (Downloaded, Downloading and so on) and when. A row that could not be read or was read some time ago says "Read at" with the time in a quiet line; the posters read before stay. While the first read runs, grey blocks stand in for posters. With third-party artwork switched off no picture is asked for and each poster is a plain tile with the title. On a quiet day Home suggests a few titles under "From your library", picked from the library saved on the phone (open the Library tab once for it to have one), or says "A quiet day" when there is nothing to suggest; it offers **Look in Discover** when Discover is available and **Open calendar**. When a service could not be read it says so calmly with **Retry**. With no service at all it welcomes you and shows the service logos; a tap on one opens the form to add it.

Home is quiet. It has no band of warnings, no banner, no badge on the Activity entry and no counts of problems, and nothing on it is red or orange. Requests are no longer on Home; they are in Discover, under Requests.

Two things are still said on Home, in plain words, because without them you could not tell why something is missing:

- a service that does not answer has one line with a cloud icon, "<service> is not reachable", and the reason below it (no answer, server name not found, certificate not trusted, certificate changed). A tap opens the service page; for a certificate the line has **Review certificate**. If you have other profiles, they are offered as **Switch to <profile>**. Its item in **Your services** says "Not reachable";
- a service that refuses its key or sign-in has the row **Sign in again to <service>**, which opens its settings, because nothing loads from it until you do.

Everything else that is wrong is one tap away: downloads that need a look are the **Needs a look** chip on Activity (see [The queue and downloads](Queue-and-downloads)), and health checks, disks and torrents in trouble are on the **Service health** page in Settings (see [Settings](Settings)). Home reads the calendar and the recently added list of each service, and changes nothing on any server.

## Guides

- [Getting started](Getting-started): add a service, profiles, HTTP and HTTPS, certificates
- [The Sonarr page](The-Sonarr-page): on air now and next, downloading, new, the week, a series,
  episode files, rename, server commands, import, statistics and status
- [The Radarr page](The-Radarr-page): the dashboard, the movie library and a movie, statistics, server commands, status, import, import lists, rename, health, disks, tasks, updates and events
- [The Lidarr page](The-Lidarr-page): the rows of new and coming albums, downloading, missing, and how old or failed data reads
- [Finding and adding titles](Finding-and-adding-titles)
- [Wanted](Wanted)
- [Discover shows and movies](Discover-shows) (Sonarr and Radarr, with Seerr)
- [The calendar](Calendar)
- [The queue and downloads](Queue-and-downloads), including manual import
- [History and blocklist](History-and-blocklist)
- [Requests](Requests) (Seerr)
- [Subtitles](Subtitles) (Bazarr)
- [Indexer search](Indexer-search) (Prowlarr)
- [Torrents](Torrents) (qBittorrent, read only)
- [Music and books](Music-and-books) (Lidarr, Readarr)
- [Notifications](Notifications)
- [Export and import](Export-and-import)
- [Tablets and wide screens](Tablets-and-wide-screens)
- [Settings](Settings)

The detailed pages are in the repository:
[connections](https://github.com/arr-client/arr-client/blob/main/docs/user/connections.md),
[reverse proxies](https://github.com/arr-client/arr-client/blob/main/docs/user/reverse-proxies.md),
[certificates](https://github.com/arr-client/arr-client/blob/main/docs/user/certificates.md),
[notifications](https://github.com/arr-client/arr-client/blob/main/docs/user/notifications.md) and
[supported versions](https://github.com/arr-client/arr-client/blob/main/docs/user/supported-versions.md).

## Project

- [Contributing](Contributing)
- [Roadmap](Roadmap)
- [Coding standards](https://github.com/arr-client/arr-client/blob/main/docs/standards/coding-standards.md)

Wiki pages are edited by pull request to `docs/wiki/` in the main repository. Direct edits here are
overwritten.
