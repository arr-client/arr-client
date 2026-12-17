---
date: 2026-12-17
title: "The Prowlarr seeder bands sentence sits behind a button, closed to start with (#737)"
---

At 300% text the sentence saying what the seeder badges mean was about as tall as the rest of the result header and pushed the first result down.

- Choice: the sentence is behind a button, "What the seeder badges mean", with an expand icon and the open state read by TalkBack. It is closed to start with and stays open or closed while the results of the search are shown. The other option, showing it once per search, would still cost the height every search and would need a place to remember that it was seen.
- Kept: the sentence and its figures, built from the constants of `swarm.dart`, are unchanged and are only shown when the results hold a torrent with a figure; the button is shown on the same condition. The thresholds are still on the screen, one tap away.
- The row badges, Hide dead and the grab warnings are unchanged. No new read or write.
- Tests: the sentence is absent until the button is tapped and gone again after a second tap; the button is a button with an expanded state; at 320 dp and 100% to 300% text the first result is built without scrolling and the open sentence pushes it down. The scroll helper of `grab_tools_test.dart` is no longer needed.
- Not run: a device, TalkBack on a device.
