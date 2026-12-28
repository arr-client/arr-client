---
date: 2026-12-28
title: "Settings is grouped under five plain headings"
---

Issue #946 replaces the one flat list in Settings with five headings: Look, What the app tells you, Privacy and security, Data and storage, This app. Each is a screen reader header in the title style of the rails on Home. The two dividers are gone, since the headings now do the grouping.

- **What sits where.** Look holds Theme, Dates and times and Artwork from public sites. What the app tells you holds Notifications and Service health. Privacy and security holds App lock and, while the lock is on, Lock after leaving. Data and storage holds Clear cached data, Export and import and Diagnostic log. This app holds About. No row was removed, renamed or given a new route, and each keeps its summary and its 48 dp height.
- **Relaxed: two heading names.** The issue named the headings Notifications and About. A heading and a row of the same name would both match one text, and a screen reader would read "Notifications, heading" straight over "Notifications, button", so those two headings are What the app tells you and This app.
- **Relaxed: Service health stays in Settings.** The issue let it move to the Services screen or the top of a Services group. The More menu has no Services group, and Home already links to the page from its services strip, so moving it would only hide a row. It sits next to Notifications, both being what the app tells you about your services.
- **Inner headings stay.** Theme and Dates and times keep their smaller sub headings inside Look, so the two heading sizes tell the levels apart.
- **Not done.** No search over Settings, no collapsing groups and no new setting.
