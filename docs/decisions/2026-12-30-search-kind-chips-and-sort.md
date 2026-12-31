---
date: 2026-12-30
title: "Search gets kind chips and a sort; kinds jump between the existing tabs, only the sort is remembered"
---

Issue #1020 asks for Movies, Shows and People chips and a Newest or Highest rated sort on the Search results.

- **Tabs stay.** Search already splits its results into one tab per kind (Movies, Series, Albums and so on), so a mixed wall of movies and shows does not exist on main. The chips are therefore a second way to reach those tabs, plus the one thing the tabs cannot show: People. A kind chip moves to that kind's tab; the People chip shows only the People row, and any kind chip or tab leaves it again. There is no "All" chip, because no view mixes kinds.
- **Offered from the hits already read.** A chip is offered only for a kind that has hits, and People only when the People row has faces. No request is made. A chip counts what its view shows: the hits of that kind after the library filter (the same number as its tab), and People counts at most the ten faces the row shows. With only one choice the row is not shown.
- **Combine.** The kind and the library filter (All, Not in your library, In your library) combine: the library filter stays when the kind changes and the counts follow it.
- **Sort.** Best match is the order the services gave (the default). Newest orders by release date, then by the year when only a year is known. Highest rated orders by the rating of the requests service, then by the rating the library service gave, put on a scale of ten from its own scale. A title with no date or no rating (a rating of zero counts as none) goes last, and ties, equal dates or ratings or two titles with nothing, keep the order the services gave. The People row stays on top whatever the sort.
- **What is remembered.** The sort is saved for the profile (the `search-sort` row of the view preferences, like the search layout) and is kept when the query changes. The kind and the library filter live with the Search screen: they survive opening a title and going back, and are reset by a new query, as the issue asks. They are not saved, so Search opens on its first tab.
- **Layout.** The kind row sits under the People row, at the page margin like it, and above the library filter row, which now starts with the Sort button. Both rows scroll sideways and use a scroll controller that does not save its offset, because the saved offset of a page is shared by every scrollable under it and a scrolled chip row moved the list below it.
- **Not done.** Music and Books chips exist only as the tabs they already are; year range and genre filters and voice search stay out, as the issue says.
