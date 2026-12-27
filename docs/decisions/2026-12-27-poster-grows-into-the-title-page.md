---
date: 2026-12-27
title: "A tapped Discover poster flies into the title page header, and only the tapped poster is a Hero"
---

The title headers already registered a Hero tag (`title_header.dart`), but no poster supplied the other end, so the transition never played (#927). On origin/main the claim held: `Hero(` appeared once in all library code, and `PosterCard` had no tag. This change gives `PosterCard` an optional `heroTag` and uses it on the Discover shelves.

- **Only the tapped poster is a Hero.** A Hero tag must be unique on a route, and the same title can sit in two shelves of one screen. So a `PosterCard` is a plain poster until it is tapped. On a tap it arms itself, becomes the Hero, and then runs the tap. At most one card is armed at a time: arming a card lets go of the one armed before. The card lets go again when the page above it is fully gone (the secondary animation of its route is dismissed), so the flight back still has its end.
- **Same record as the header.** The Discover shelf passes `('title-poster', mediaType, tmdbId)`, the tag the Seerr title page already uses. A test on each side holds the shape.
- **Off when there is nothing to fly or motion is off.** No tag, a typographic tile (no loader, no image, or artwork off so the loader gives none) and the system Remove animations setting all keep the card plain. The header end was already off under Remove animations. No new request is made: the poster that flies is the one already loaded, and `image()` only builds a provider.
- **No new colour or state.** The flight shows the card poster as it is, with its state chip and rating.
- **A flight needs the header to exist.** The Seerr page shows its skeleton while its read runs, with no poster, so a title not read before opens without a flight. A title already read (kept page) flies.
- **Not done in this slice.** The Home rails, More like this, person credits, the search start rail and the library wall are plain posters still. The shared rail view and the title rails can list the title of the page they sit on, which would put the same tag twice on the title page route (the header and the armed card), so they stay out until that case is solved. The library wall needs the same arming on `LibraryGridTile`, and the Radarr, Sonarr and Readarr headers keep their tags until it lands. The story's Low-end phone step is a device check.
