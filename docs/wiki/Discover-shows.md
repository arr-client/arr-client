# Discover shows

**Discover shows** is a button on the page of a Sonarr. It offers shows you do not have yet, on
three shelves:

- **Missed it?**: popular and trending shows that are not in your library.
- **New and upcoming**: shows that have just started or start soon.
- **Because you have these**: shows that resemble ones in your library, the most recommended first.
  Each card says which of your shows it follows ("Because you have ..."). The shelf is left out when your library has no show to base it on.

## It needs Seerr

The shelves come from a Seerr service (Overseerr and Jellyseerr work as Seerr) in the active
profile. Without one, the **Discover shows** shortcut is not on the Sonarr page; an address that is
still opened says that it needs a Seerr service and what to do. Nothing is shown and nothing is
sent. With Seerr linked, only the ids of shows are sent, and only to your own Seerr. The lists you
set up in Sonarr are on their own screen, **Import lists** on the Sonarr page (see
[The Sonarr page](The-Sonarr-page)). Genre and network shelves are not built yet
([#311](https://github.com/arr-client/arr-client/issues/311)).

## Using a card

A card shows the poster, the title and, under it, the year, or on the third shelf "Because you have" and the names of your shows it follows. A **Requested** chip is added when Seerr already has a request for it. Shows you already have are left out. A screen reader reads each card as its title, year or reason, whether it is requested, and that it is not in your library. Each shelf reads on its own: if one cannot be read it says so and offers **Retry**, and an empty shelf says "Nothing to show on this shelf right now" (or that everything on it is already in your library). If your library cannot be read, the screen says it cannot tell which shows you have. Pull down, or use the refresh button, to read again.

- Tap the card to open the title in Seerr.
- **Request** opens the request form of your Seerr for the show. It is left out when your Seerr
  cannot take requests, and for a show that is already requested.
- **Add** looks the show up in Sonarr and opens the add page, with the root folder, quality profile
  and options to choose, as when you search and add (see
  [Finding and adding titles](Finding-and-adding-titles)). If the name matches several shows it opens
  the search for you, and if Sonarr cannot find it the app says so.

Back to [Home](Home).
