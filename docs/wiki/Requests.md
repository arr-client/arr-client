# Requests

Requests need a Seerr service in the active profile. Overseerr and Jellyseerr are supported on a
best-effort basis; add them as Seerr (see
[supported versions](https://github.com/arr-client/arr-client/blob/main/docs/user/supported-versions.md)).

## Ask for a title

- **Discover** is one of the places at the bottom of the screen whenever the active profile has a Seerr.
  **Browse** opens on a search field and rows of posters: Trending, Popular movies, Popular series, Upcoming movies
  and Upcoming series, up to 20 titles each. A row is read only when you scroll near it. Each poster says in words,
  with an icon, **Available**, **Partly available** or **Requested** where Seerr says so, and under the title
  its kind and year (on the upcoming rows, the day it comes out). Tap a poster for its title page, where the
  **Request** button is; **See all** opens the full list of that row. A poster shows a star and the vote average
  out of 10 in a corner (and a screen reader says "Rated 7.2 out of 10") only where people have voted; a title
  nobody voted on shows nothing, and the title page says the same number under the name. Above these rows, when you
  have asked Seerr for anything, **Ready to watch** shows your own requests that Seerr says are available, and **Your
  requests** the others (the newest 20 in all, never other people's), each poster saying **Ready**, **Waiting for
  approval**, **Being added**, **Declined** or another state in words and an icon. A tap opens the title page and
  **See all** the Requests screen; with no request of yours neither row is there. When your profile has
  a Radarr or a Sonarr, the second row is **Because you have these movies** (or **series**): titles Seerr
  recommends from the titles in your library, the most recommended first, each saying which of yours it follows;
  what you already have is left out, and the row is left out when your library has nothing to base it on. With a
  Radarr, the row after it is **Finish the collection**: one poster for each film collection of which your Radarr
  holds some films but not all (the fullest collection first, at most 20), showing the earliest film you lack
  with "Part of Alien collection, 2 of 5 held"; a film not out yet says **Not released yet** and its year, and
  a tap opens its Seerr page. The row is left out when no collection is part held. Below the rows are tiles for movie genres,
  series genres, studios and networks; a tile opens the list of that genre, studio or network. While a row is
  read for the first time grey blocks stand in for the posters and the row says it is loading; a row that cannot
  be read says so with **Retry** and the other rows stay; a row that was read before and fails again keeps its
  posters with "Read at" and the time. With third-party artwork off no picture is asked for and each poster is a
  plain tile with the title. If your account may not request titles, you still browse, and there is no Requests
  tab and no button. If your account approves requests and some wait, a quiet line at the top of Browse says
  how many are waiting for your approval and opens them, and the same number is under the service on the
  **Requests** tab. If that cannot be read, the line says "Could not check for requests waiting for approval"
  with **Retry** instead of staying silent.
- The full Seerr list behind **See all** has the five categories and a search.
- The **Genres** chip under the lists opens two rows of genre chips, Movie genres and Series genres, read from the
  server once when you open them. Choose one to list its titles in the same rows or grid, with the same state
  chips and **Show more**; a selected chip such as "Genre: Drama" takes you back to the usual lists. On a title page
  the genres, the studios of a movie and the networks of a series are buttons that open the same list. A genre
  list that cannot be read says so with **Retry** and the usual lists keep working; a server that does not have a
  list says it does not offer it. The hide switch below applies to these lists too, and not to a search.
- Each row shows the release date (the first air date of a series) with a calendar icon, up to two lines of
  the synopsis and the first two genres. On Upcoming the date also says "today", "tomorrow" or "in 12 days".
  A title that has no date or synopsis shows no empty line, and a row is still shown when the genres could
  not be read. The state of the request is shown as before, with a word and an icon.
- The grid button in the top bar shows Discover as a grid of posters instead of a list, and the list button
  brings the list back. The list is what you get until you choose, and the choice is kept. Each poster has
  the request state on it as a coloured badge with an icon and a word (and a second badge for 4K), the
  name and the year under it; at large text the badges may sit under the poster and there are fewer columns.
  With artwork turned off a poster shows the initials of the title. Tap a poster for the title page.
- If the server's own settings hide available, requested or blocklisted titles, Discover has a switch
  **Hide what is available or requested**. It starts on, says what the server hides and how many titles
  of the list it leaves out, and turns off to show everything with its state. It does not change a search.
- The app-wide search also shows Seerr results, with their status (waiting for approval, processing,
  partly available, available, and so on).
- A title page names the director (or the creators of a series) and the cast. A name opens a person page
  with what that person did, marked by state. Each name has the person's round photo beside it, and the
  person page a larger portrait; a person without a picture, a picture that does not load, or third-party
  artwork turned off in Settings shows a person icon and asks for no picture. A movie in a collection links
  to the collection, with each part marked by state. **Similar titles** and **Recommended titles** open on
  the page and read the server only when you open them. A server that is too old to have one of these says
  so; the rest of the page stays.
- A title page opens with the backdrop across the width, darkened at the bottom, with the name over it, where the server lists one and third-party artwork is on; without it the name stands in large letters on a plain panel and no picture is asked for. Right under it one main button, **Request**, where you can request it, then the poster with the type and year; the request state stays in its own section below. Seerr sends no logo or rating, so none is shown. Under the name it shows the tagline, the genres, the running time and when the title is or was released: **Released**, **Releases** with the days left, **In production**, **Airing**, **Ended** or **Cancelled**. The synopsis follows in full; a long one folds to a few lines with **Show more**. Where the server lists a YouTube trailer or teaser, a button asks first and then opens it in YouTube or your browser, outside the app. A title that lacks one of these shows no line for it.
- Open a title and press **Request** (or **Request in 4K**). For a series you choose seasons; some
  servers take only all remaining seasons together. The app checks what your account may do, and says
  when it may not request, or when the title is already available or requested.
- Before you send, the request screen says what your account's request will do: be approved at once
  and passed on to Radarr or Sonarr if one is set up in Seerr, or wait for a manager to approve it.
  After you send, the message
  says what the server answered: waiting, approved, or approved and processing. It never says
  approved unless the server did.
- An account that may choose where a request goes (the "request advanced" right in Seerr, or a
  manager) also sees **Where it goes** on the request screen: the Radarr or Sonarr server, if Seerr has
  more than one of the right kind (the 4K servers for a 4K request), and the quality profile, each by
  the name Seerr gives it. Nothing is chosen at first: the server marked default and "The server's
  default" profile apply, and the request is sent without a choice. The folder is always the server's
  own, and no address, key or folder is shown. If the servers cannot be read the screen says so and the
  request goes to Seerr's defaults. Other accounts see no such choice: the app hides it from them on every Seerr, although only Seerr 3.5.2 is known to ignore the fields from an account without the right (Overseerr and Jellyseerr may accept them).
- A series page lists its seasons with the episode count and a state in words, an icon and a colour:
  available (green), partly available (amber), processing (purple), waiting (orange), request failed
  (red), not requested (grey), and who requested it. Where 4K is on, the standard and the 4K version
  each have their own state. Seerr tracks availability by season, so the app shows no state for an
  episode; touch a season to read its episodes (name, air date, overview) from the title database.
- A movie or series page also lists its requests: who asked, when, which version, the seasons and what
  became of it. An account that manages requests or may see every request sees them all; any other
  account sees its own. A waiting request of yours has **Open in Requests**, which opens the Requests
  screen at that request; nothing is changed from the title page. If the screen's choices would hide
  that request (the Waiting filter a manager starts with, another state, Movies or Series, or Mine),
  they are switched to All, Movies and Series, and Everyone's, and a notice that stays until you close
  it says so. The choices are not put back afterwards; choose again if you want them.
- Home's **Requests to approve** and **Your requests** rows show the title's poster (its initials, or an icon for a movie, when there is none or third-party artwork is off), and each request's standing as a chip with the same colour, icon and word as the Requests list: waiting (orange), approved or being fetched (purple), available (green), declined and failed (red).
- A request quota screen shows how much of your account's limit is used, where the server has one.
- An Account screen (the person icon on Discover) says who is signed in, what kind of account it is
  (local, Jellyfin, Emby or Plex), how the app signed in (email and password, media server account,
  Jellyfin Quick Connect or API key), what the account may do in words with an icon each (request
  movies and series, in 4K where Seerr has a 4K server, approve, decline and delete requests, see
  everyone's requests, whether your requests are approved at once or wait for a manager, report issues,
  see your own or everyone's issues, resolve issues) and your quota. A kind of request you may not make
  says the approval does not apply. It shows no email address, key, cookie or media server id; a
  name that is an email address is left out. An
  API key signs in as the first administrator of Seerr, so for a key the screen says: "This key signs in
  as the first administrator of Seerr. It may approve, decline and delete requests." That is a notice,
  not a refusal. If the account cannot be read, the screen says so and offers Retry. It lists no users
  and changes no rights.

If the connection breaks while a request is sent, the app says it does not know whether it arrived
and does not send it again by itself. The app reads the title again: if a request that was not there before now shows and is yours, the screen
says it arrived and what the server says about it (waiting, approved, declined, failed or completed), with a check
icon. If the server does not say whose it is, the screen says only that a request now shows. A request of someone
else, or one that already existed, is never called yours, and the warning stays with a confirm before sending
again.

## Manage requests and issues

When your account may, **Discover** also has **Requests** and **Issues** tabs. A request that was made with a chosen quality profile shows it as "Quality profile: ..." in the list and in the question before it is approved or tried again; a request made with the server's defaults, or on Overseerr, shows none. Requests can be
approved (asks first; it is sent to Radarr or Sonarr at once), declined (asks first), retried (asks first) or deleted (asks first; files and downloads stay). The app says what the server answered. Issues can
be commented on, resolved or reopened, and you can report one from a title. Home shows requests
waiting for approval and your own requests.

On the Seerr service page the counts open the list. **Waiting for approval**, **Approved or processing**, **Available** and **Failed**, and the line "N requests are waiting for your approval", are buttons with an arrow: each opens **Requests** already on that state, for the same requests the count counted (your own, or everyone's). A count of nothing is not a button. **Declined** is not a button either, because Seerr's list has no filter for declined requests, so the page never opens a list that would show something else; open **Requests** and read the declined ones by the chip **All**. The count on the page is from the last read: if the list ends with another number of requests, a line above the filters says how many the page counted and how many the list shows, and when you come back the page reads its counts again. The line "N issues are open" opens **Issues** on **Open**.

The **Issues** list has chips for **Open** (orange, with an alert icon), **Resolved** (green, with a check
icon) and **All**, each with how many issues it holds, and a sort by when the issue was added or last
changed. It opens on Open. An account that may see every issue gets the server's counts; an account that
sees only the issues it reported gets a line saying so and counts of its own issues, never the server's
total. A report on a series can name a season and an episode of it (choose **Season**, then **Episode**;
leave them on **Whole series** or **Whole season** to report on all of it). The list and the issue show
"Season 2, episode 5" when the report named one. A report on a film has no season or episode. Seasons
numbered 0 (specials) are not offered, because Seerr reads 0 as no season.

Each issue in the list shows the poster of its title, the status (colour, icon and word), the title with
its year, the kind of problem as a chip with an icon, the season and episode, who reported it and the day.
The app reads a title only for the rows you have scrolled to, a few at a time, and reads a title that
several issues share once. While a title is being read the row says "Reading the title"; if it cannot be
read the row says "Title not read" with the type and the TMDB number, shows a placeholder and still opens.
With third-party artwork off every row shows a placeholder and no image is fetched. **Show title** under a
row opens the title; a tap on the rest of the row opens the issue, whose header shows the poster too.

Each request in the list is a coloured card with a word and an icon, so colour is never the only sign:
**Waiting for approval** (orange), **Approved** (purple; **Approved, being fetched** once the server lists a download), **Available** and **Completed**
(green), **Partly available** (amber), **Declined** and **Failed** (red), and grey for **Removed**,
**Blocklisted** or a status the app does not know. A card says when the request was made. For an approved request whose title is not there yet it says
**Approved. Not available yet.** until the server reports a download, then the percent, the time left and the
status of the first download, with a bar. Discover and the title page use the same states for the standard and
the 4K version; a title that is there says so even if its newest request was declined or failed, and adds a line
about that request.

The Requests list and the Issues list read the server again by themselves about every 30 seconds while they are on screen and the app is open, so a request someone else approved or declined changes its word, icon and colour and loses its buttons without a pull. They read nothing while another screen or a question covers them or while the app is in the background, and they read again when you come back. When a list is more than a minute old it says so, for example "Read 5 minutes ago"; after a failed read the rows stay with how old they are and a Retry button, and the buttons that change a request are off until a read succeeds. Approve, Decline and Retry still ask first and check the request again before sending.

## Filter and sort the Requests list

The chips at the top of **Requests** choose which requests are listed, each with an icon and its words:
**All**, **Waiting for approval** (orange), **Approved, not yet available** (purple), **Available** (green)
and **Failed** (red). **Movies** and **Series** narrow the list to one type; tap the chosen one again to
clear it. **Sort** lists them by when they were added or last changed, newest or oldest first. An
account that approves requests opens on Waiting for approval; any other account opens on All. Your
choices are kept while the app runs, per Seerr service.

An account that may see every request also gets **Everyone's** and **Mine**. Any other account sees its
own requests only, and the screen says so. When nothing matches, the list says which filter found
nothing ("There are no failed requests."). Declined requests have no chip, because Seerr cannot filter
on them: they are in **All**, with their status. Overseerr cannot narrow by type or list oldest first, Jellyseerr
older than 2.6 cannot narrow by type, and Jellyseerr older than 2.2 cannot list oldest first, so those
controls are not offered there. If a server rejects a choice, the screen says so and offers **Show all
requests**.

## The Seerr page

The Seerr page counts the requests in words with icons: waiting for approval (orange),
approved or processing (purple), available (green), declined and failed (red). An account that may see
every request gets the numbers of the whole server; any other account gets the numbers of its own
requests, and the page says which. An account that approves requests is warned while some wait. An
account that may view issues also sees how many issues are open (orange, with an alert icon): for an
account that sees every issue that is the number on the whole server, and for an account that sees only the
issues it reported the page says "your issues" and count only those. An account that may not
see issues sees no such count, and if the count cannot be read the rest of the page stays as it is. The page
also shows your request quota and opens Requests, Issues and Discover. If Seerr cannot reach one of its
Radarr or Sonarr servers, the page shows a warning with the server's name (only Seerr
reports this, and only when its own list of quality profiles has just been emptied, for example right after Seerr restarts; Overseerr and Jellyseerr never do). No notification is offered for it.

Seerr can also notify you; see [Notifications](Notifications).

Back to [Home](Home).
