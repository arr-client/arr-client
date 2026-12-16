---
date: 2026-12-16
title: "Add a service, the empty Home and the Services list show the coloured ServiceMark of each service (#681); the picker is grouped and says what each service is for and what its form asks for"
---

The owner wants a graphic, colourful first run. The picker, the empty Home and the Services list used the plain Material icon of a module, while the Home tiles and the service page used `ServiceMark`.

- One source of truth: `ServiceMark` is the only mark, with the accent and icon of the module's descriptor; no new colour, no logo or brand asset. A service type that this build lacks keeps the neutral mark.
- The picker groups the cards as Library (movies, series, music, books), Downloads, Requests, Subtitles and Indexers. A card has the mark, the name, the category word, one line of what the category is for and one of what the form asks for (address and API key, address and sign-in, either, or the address alone), derived from the descriptor's `authKinds`. All wording is in the ARB.
- The mark never stands alone: every card carries the name and the category in words, and is one button for a screen reader, read as name, category, what it is for and what it asks for. The mark is excluded from the reading.
- Layout: cards in up to three columns by width, one column from 150% text, the mark above the text from 200% so that 300% on 320 dp wraps and cuts nothing off; a card is at least 72 dp high.
- The empty Home keeps its sentence and the **Add service** button (now first, so that it stays in reach at large text) and adds the compact cards (mark, name, category), each opening the form of that service.
- No new read or write and no request before a service is chosen: the cards come from the registered modules.
- Not done: provider logos, a search box in the picker, and a card for a service the build lacks.
