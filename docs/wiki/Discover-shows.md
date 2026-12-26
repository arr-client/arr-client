# Discover shows and movies

**Discover shows** is a button on the page of a Sonarr. It offers shows you do not have yet, on
three shelves:

- **Missed it?**: popular and trending shows that are not in your library.
- **New and upcoming**: shows that have just started or start soon.
- **Because you have these**: shows that resemble ones in your library, the most recommended first.
  Each card says which of your shows it follows ("Because you have ..."). The shelf is left out when your library has no show to base it on.

## It needs Seerr

The shelves come from a Seerr service (Overseerr and Jellyseerr work as Seerr) in the active
profile. Without one, the **Discover shows** shortcut is not on the Sonarr page. The Discover tab
still offers rails built from your own Sonarr library (Recently added, Returning soon, Ended
series, and By genre and By network tiles that open the series you have with them), each marked
as from your library, and a card inviting you to add Seerr for trending, popular and coming-soon
shows and requests. Nothing is suggested from outside your library and nothing is sent.

With Seerr linked, only the ids of shows are sent, and only to your own Seerr. The lists you
set up in Sonarr are on their own screen, **Import lists** on the Sonarr page (see
[The Sonarr page](The-Sonarr-page)). The genre and network tiles of the library rails above
open your own series; Seerr's genre and network shelves of shows you do not have are a separate
feature that needs Seerr ([#311](https://github.com/arr-client/arr-client/issues/311)).

## Using a card

Each shelf is a row of posters that scrolls sideways under its heading, with the buttons under each poster. A card shows the poster, the title and, under it, the year, or on the third shelf "Because you have" and the names of your shows it follows. A **Requested** chip is added when Seerr already has a request for it. A star and the vote average out of 10 sit in a corner of the poster where Seerr has one; a title nobody voted on shows none. Shows you already have are left out. A screen reader reads each card as its title, year or reason, whether it is requested, and its place in the row. While a shelf loads it shows grey placeholders under its heading. With third-party artwork off a poster is a tile with the title in type and no picture is asked for. Each shelf reads on its own: if one cannot be read it says so and offers **Retry**, and an empty shelf says "Nothing to show on this shelf right now" (or that everything on it is already in your library). If your library cannot be read, the screen says it cannot tell which shows you have. Pull down, or use the refresh button, to read again.

- Tap the card to open the title in Seerr.
- **Request** opens the request form of your Seerr for the show. It is left out when your Seerr
  cannot take requests, and for a show that is already requested.
- **Add** looks the show up in Sonarr and opens the add page, with the root folder, quality profile
  and options to choose, as when you search and add (see
  [Finding and adding titles](Finding-and-adding-titles)). If the name matches several shows it opens
  the search for you, and if Sonarr cannot find it the app says so.

## Discover movies

**Discover movies** is the same screen on the page of a Radarr. It has the same three shelves, for movies:

- **Missed it?**: popular and trending movies that are not in your library.
- **New and upcoming**: movies that have just come out or come out soon.
- **Because you have these**: movies that resemble ones in your library, the most recommended first, each card saying which of your movies it follows.

The **Browse** strip on Discover movies offers genres and a few well-known studios (Marvel, Disney, Pixar, Warner Bros., Universal, Paramount) in the same way.

It needs a Seerr in the active profile in the same way: without one the **Discover movies** shortcut is not on the Radarr page. Movies you already have, and movies Seerr lists as available, are left out. A **Requested** chip marks a movie Seerr already has a request for, including one being downloaded.

- Tap the card to open the movie in Seerr.
- **Request** opens the request form of your Seerr for the movie. A request is sent once, only when you press the button there, and is never retried by the app; if the outcome is not known the form says so and asks before it sends again.
- **Add** looks the movie up in Radarr by its TMDB id and opens the add page, with the root folder, quality profile and options to choose.

### From your import lists

Without a Seerr, **Discover movies** is still on the Radarr page: it shows **From your import lists**, the movies your Radarr import lists (TMDb popular, Trakt and so on) have suggested and that are not in your library, as posters with the title, the year and rating, and a chip with the release status (In cinemas, Released, Announced or To be announced). **Add** under a poster, or a tap on it, opens the add page. Without a Seerr, a Radarr with import lists also gives you the **Discover** tab, which shows this row; with a Lidarr as well, a **Movies** and **Music** choice sits above it. With a Seerr as well, this row comes first on the Radarr page and the tab shows the Seerr rows. If Radarr has no import list, or its lists have not brought in any movies yet, the row says so and **Open import lists** goes to the list of them. The app only reads the lists; it never creates, changes or syncs one.

Back to [Home](Home).
