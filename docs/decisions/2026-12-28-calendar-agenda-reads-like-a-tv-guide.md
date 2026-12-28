---
date: 2026-12-28
title: "The Calendar agenda reads like a TV guide: time rail, Now line, All day group, Tonight chip, scroll to what is next (#955)"
---

Today in the agenda gets a time rail, a Now line and an All day group, and a Tonight chip sits beside the service filters. The agenda opens on what is next. Issue #955.

What was built, and where the issue's criteria were relaxed because the data does not allow more:

- Only an episode has a time of day (Sonarr's air date is an instant). A film, an album or a book carries a date and nothing else, so the app never invents a time for it. On today those items sit under an All day heading. The heading is shown only when today also has timed items; a day of only films stays as it was, because a heading over the whole day says nothing.
- The time rail is for today. Other days keep their rows unchanged, with the time in the subtitle, so nothing that read well before moves. The rail repeats the time visually and is left out of the screen reader's order, because the row already says it. The rail takes the state tone of the tile (downloaded, downloading, missing, on air, not yet aired). Items that have aired are dimmed lightly and the rail loses its accent border; they are never hidden. The dimming is 12 percent, not stronger, because a stronger dim pushed the subtitle under the 4.5 contrast of the guideline in the light theme.
- At large text (above 1.3 times) the rail stacks above the tile so the time keeps its own line and the tile keeps its width at 320 dp.
- The Now line sits between what has aired and what is next. An episode at exactly the minute of now is next. The line moves with the minute clock the app already has, so it changes at most once a minute.
- Tonight is 17:00 to midnight of the local day, compared as instants, so it does not depend on the time zone and the days of a clock change still end at local midnight. Only items with a time can be on tonight. With nothing there it says "Nothing on tonight" and offers a button for the next day that has something; the button leaves Tonight and scrolls to that day. Tonight is a choice chip, not a filter chip, so the existing rule that one service shows no filter chips holds.
- On open, on a change of the service filter and on a tap of Tonight the list scrolls so the Now line, with the next item under it, is on screen. It does not scroll again when the clock moves or the list is read again, and it never takes over once the person has scrolled: if data arrives late, a list the person already moved stays where they left it. A filter change or a tap on Tonight is an explicit act and scrolls again.
- The filter row is pinned above the list in the agenda up to 1.3 times text, so Tonight stays reachable after the list has scrolled to what is next. At larger text it scrolls with the list, because pinned chips would take half of a 320 dp screen.

- The "Show <day>" button uses the short date ("Fri, Nov 27") and reads the full date to a screen reader. With the full date the button was 360 dp tall at 3.0 text on a 320 by 640 screen and, with the 240 dp message above it, did not fit the 536 dp of list under the app bar. After a Tonight tap with nothing on, the message is scrolled to the top of the list, and at every text size from 1.0 to 3.0 the message and the button are in view without scrolling.

Relaxed or not done:

- The TalkBack wording "Next, 22:00, ..." is not built. Prefixing the label of a list tile would mean replacing its merged semantics. The reader hears the aired items, "Now, 9:05 PM", then the next items in that order.
- The week view has no hour axis. The issue asked for one in its Problem section but not in its acceptance criteria; it stays a separate story.
- No artwork is added, so there is no image request to detect.
