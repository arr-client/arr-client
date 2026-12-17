---
date: 2026-12-17
title: "Home opens on the view the user last used, per profile (#730)"
---

Home has two views, Services and Overview. The choice was held in memory and reset to Services at every start. It is now kept per profile and restored at the next start.

- **Storage.** The choice is a row of `view_preferences` under the library key `home-view`, with the view name in the sort field, as `books-section` and `albums-layout` are kept. There is no schema change and no migration. `PreferencesRepository.homeView` and `saveHomeView` read and write it; `HomeView` moved to `core` with `HomeView.decode`, which turns an unknown name into Services. A row whose stored text cannot be read falls back to Services in the same way as the other keys. `copyViews` already copies every row, so a profile made as a copy starts on the view of the original; deleting a profile deletes its row.
- **No flash.** `homeViewProvider` is an `AsyncNotifier` that watches the active profile and reads the saved view in its `build`. `HomeBody` draws nothing until that local read is done, so the first frame with content is the saved view, never Services first. A profile switch rebuilds the notifier and shows that profile's choice. A read that throws is logged and opens on Services; a failed save is logged and the choice still applies for the session.
- **No new request, no setting.** It is one local database read and one local write; no server is asked. The last choice is the whole feature, so Settings is unchanged. The segmented control keeps its words, icons, 48 dp height and selected state.
- **Tests.** Core: default, per profile, after the repository is made again on the same database, copy, delete, unknown and corrupt stored values. App: Overview restored on every frame after the app scope is recreated, per-profile choice on a switch, corrupt stored value, selected state in the semantics, tap target guidelines, and 320 dp at text 1.0 to 3.0 in light, dark and true black. Mutations that failed the tests: the read replaced by Services, the save replaced by Services.
