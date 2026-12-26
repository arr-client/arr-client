---
date: 2026-12-25
title: "The shared title header puts the name below the picture from 200% text (#857)"
---

At 200% text and above the shared `TitleHeader` kept the title over the picture on its scrim, and the picture grew with the text. The Readarr author page (#838) and the Lidarr artist page (#831) asked for the name below the picture at large text.

- **The rule.** When the text scale is 2.0 or more and the header has a backdrop, the picture is drawn alone at 16:9 of the width (at most 420 dp), with no scrim and no fade, and does not grow with the text. The title, in the hero style and the theme's own text colour (light, dark and true black), is the first thing below the picture, then the primary action, then the poster and facts as before. Below 2.0 nothing changes.
- **No logo at large text.** The clearlogo is a picture of the name; from 200% text the name is plain text below the picture, so the logo is not drawn. The modules still ask for it only when the backdrop exists.
- **Screen reader.** The title is one heading, read once, before the action. The picture is excluded from semantics as before.
- **Artwork off.** The typographic panel is unchanged and asks for no picture.
- **Applies to** Sonarr, Radarr, Seerr, Lidarr artist and album and Readarr author and book pages, all of which use `TitleHeader`, and the Home hero.
- **Tests.** `title_header_test.dart` checks at 2.0, 2.5 and 3.0 that the title starts at or below the picture's bottom edge, that it is a heading found once, that it uses the theme's text colour and that the action follows it; that at 1.75 the title is still over the picture; that the picture height is the same at 2.0 and 3.0; that a short title and the action fit a 320 x 640 dp first screen at 3.0; and that artwork off draws no image. Changing the threshold to 2.5 or to 1.5 fails these tests.
- **Not run.** Nothing on a device or with TalkBack; the Sonarr step of the shared title header device check mentions it.
