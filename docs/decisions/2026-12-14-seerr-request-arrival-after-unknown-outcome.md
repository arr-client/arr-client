---
date: 2026-12-14
title: "A movie request of unknown outcome says it arrived once the title is read again and shows a request, with the status the server gives; nothing new is written (#649)"
---

The row "Unknown outcome: not sent again by itself" of `docs/product/seerr-parity.md` was Partial because the screen only said "check its status".

- **Read, not write.** After an answer lost on the way the title is already read again (`RequestSends` asks the title changes provider to reload; the test `asks before sending again after an unknown outcome` pins it). The request screen now uses that read. No request is sent and the closed write allow-list is unchanged, so its refusal test is unchanged too.
- **When it speaks.** With the send mark of unknown outcome, when the block of the title is "requested" and the request status of the variant (standard or 4K) is known: "The request for {title} arrived. The server now says: {status}.", with the status in the app's existing words and a check icon, in a live region, and no send button. The movie form is offered only when no request existed, so a request that shows afterwards is the one that arrived (or one made at the same moment by another account; the words say what the server says).
- **Series are left as they are.** The request block never applies to a series (a partial request may already exist, so the form stays offered), so a series keeps the warning and the confirm before sending again.
- **A title that still shows no request** keeps the warning and the confirm.
- **Look.** No new colour: the default text colour with the check icon and words.
- **Tests.** Widget tests on the recorded `movie_requested` fixture: arrival said and no send offered; warning kept without a request; series untouched; nothing said without a lost request; 320 dp at 200% and 300% text in the light, dark and true black themes. Two mutations (the lost-send condition made always true, and the arrival branch made unreachable) were each caught by a test. No fixture was recorded and nothing ran against a server or a device.
