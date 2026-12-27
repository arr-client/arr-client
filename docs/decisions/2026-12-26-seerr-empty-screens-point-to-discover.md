---
date: 2026-12-26
title: "An empty Seerr Requests, Issues or search screen points to Discover, and is honest about old or failed reads"
---

An empty list is an invitation or good news, never a dead end (#890).

- **Where the invitation shows.** Requests with no filter (your own, or everyone's) says "Nothing requested yet. See what is popular." or "No requests yet. See what is popular." with an Open Discover button. Issues with every state chosen and none says "There are no issues. See what is popular." with the same button. Discover is opened on the same Seerr instance by its route, pushed, so Back returns to the list.
- **A filter keeps its plain wording.** A state or type that finds nothing ("There are no failed requests.", "There are no resolved issues.") keeps its sentence and offers Show all requests or Show all issues, which resets the choices. It never offers Discover: the list is not empty, only narrowed.
- **Good news is words and an icon.** Failed requests and open issues with none add "Nothing needs your attention." and a check icon. The sentence carries the meaning; the icon and colour never do alone. Other filters use a neutral filter-off icon.
- **Old or failed reads are never good news.** An empty state is built only from a read that answered. When the read is stale (a refresh failed after an empty answer) the screen keeps the plain sentence, drops the good news line and every invitation (Open Discover on Requests and Issues, Browse trending in Discover; a stale read cannot say the list is empty), and the old-data notice above stays. Plain-state buttons that only reset a choice (Show all requests, Show all issues, Clear search) stay. A failed first read shows the error with Retry, a loading read shows the spinner. A Requests list opened on one request (focus) is also plain, since an empty answer there means that request is gone, not that nothing was requested.
- **A search that finds nothing says what was searched.** "No movie or series matches “term”." with Clear search (empties the field and shows the list that was open) and Browse trending. An empty list without a search offers Browse trending unless it already is that list; the hide switch's "every title is hidden" line has no button.
- **Layout.** One shared EmptyState widget: icon, words, then buttons of at least 48 dp that wrap. Above 1.0 text scale the buttons come before the words in reading order (and on screen), so on 320 x 640 the first button is on the first screen without scrolling; at 1.0 the order is words then buttons. StateScaffold gains an optional emptyBuilder; its default empty state is unchanged for every other screen.
- **Not done.** Other empty lists (collection, season, a shelf on a title page) are unchanged.
