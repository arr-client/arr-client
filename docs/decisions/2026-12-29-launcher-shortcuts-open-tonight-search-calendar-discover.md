---
date: 2026-12-29
title: "Long press the launcher icon for Tonight, Search, Calendar, Discover and Activity"
---

Issue #993 adds five static Android launcher shortcuts. Nothing runs in the background and no permission is asked for.

- **How a shortcut reaches the app.** Each entry in `res/xml/shortcuts.xml` starts MainActivity with the action `io.github.arrclient.app.SHORTCUT` and an extra named `shortcut` holding its id. `flutter_deeplinking_enabled` stays off and `getInitialRoute` stays null, so the app still takes no link from outside. A started activity gives the id to Dart over the channel `io.github.arrclient.app/shortcuts`: a closed app asks once with `initial`, and a running app is told with `opened` from `onNewIntent`. The first id is read only when the activity is not being restored, so the system bringing the app back after it was killed does not replay an old shortcut.
- **Where each one goes.** Search and Calendar go to Home first and are pushed over it, so back returns to Home whether the app was closed or running. Discover and Activity switch to their tab. Tonight goes to Home with `?tonight=1&at=N`, where `at` is a counter, the same way the Activity location carries one, so a second tap while running is a new visit.
- **Tonight sheet.** Home shows the tonight sheet when the visit is new and the services have answered. The visit is remembered in a provider for the life of the app, so closing the sheet, rotating, or rebuilding Home does not show it again. With a pick it opens the fresh picks; with nothing new and a library it opens the library suggestions, the same as the "Pick something from my library" button; with nothing to pick from it leaves Home as it is. Back closes the sheet and stays on Home.
- **Lock.** A shortcut waits for the unlock like a notification tap does.
- **Labels.** Short labels are Tonight, Search, Calendar, Discover and Activity, with long labels in `strings.xml`. The app has only an English ARB, so there is no other language file to fill. A test keeps short labels at 10 characters and long ones at 25.
- **Relaxed: Activity is the fifth, and the launcher decides.** The five are declared; a launcher that shows four drops the last, Activity.
- **Relaxed: Discover without Seerr.** The shortcut goes to the Discover tab, and the tab exists only when something offers it (Seerr, or Sonarr, Radarr import lists, Lidarr or Readarr as in #898). With none of them the shortcut leaves the app on Home, because the tab does not exist.
- **Relaxed: a shortcut with no service.** Search opens the search page and Calendar the calendar as the app shows them with no service added. Activity, like Discover, stays on Home when no service offers the tab. The shortcut does not add a service first.
- **Relaxed: the checklist.** A launcher is a device, so the long press, the order and the number shown are in the device checklist and not in a test. The tests read `shortcuts.xml`, the manifest, the strings, the drawables and the Kotlin text, and drive the Dart side with a fake of the channel.
