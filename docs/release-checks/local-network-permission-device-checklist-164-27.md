## Local network permission: device checklist (#164, #27)

**Nobody has run this list.** The asking and the wording were tested at Dart level with the platform
channel faked; no phone with Android 17 or later was available. Every box is unchecked. Write the
date, device, Android version and commit beside a box when you tick it.

- [ ] **Asked when the app opens (#164).** On Android 17 or later, import a setup with a Sonarr at a
  private address (for example `http://192.168.x.x:8989`) on a phone that has not been given the
  permission, then open the app on Wi-Fi without testing anything. Expect: the dialog **Allow local
  network access** appears once, **Continue** shows Android's own question, and after **Allow** the
  service connects. **Cancel** does not show Android's question and the dialog does not return until the
  app is started again. Light, dark and true black: [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Asked when a service appears.** With the app open and the permission not given, add a
  service at a private address (or import one). Expect: the same dialog, once.
- [ ] **Denied twice, then settings (#164).** On Android 17 or later, answer Android's question with
  **Don't allow** (twice if it asks again), then reopen the app. Expect: after **Continue** the dialog
  **Local network access is off** appears; **Open settings** opens this app's page in Android's settings
  and the permission can be allowed there; **Not now** closes it. Record whether Android showed its own
  question at all on the second and later tries (the app does not assume it does). Light, dark and true
  black: [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Allowed in settings, back in the app.** After allowing in the settings, return to the app and
  open a local service. Expect: it connects with no further dialog.
- [ ] **Not asked when not needed.** With the permission given, or with only public addresses saved,
  open the app. Expect: no dialog.
- [ ] **Hotspot (#27).** Turn on the phone's own Wi-Fi hotspot, join it with a laptop or another
  phone that runs a service, and add it by its address on the hotspot subnet (usually
  `192.168.43.x` or `10.x.x.x`). Record: does Android show the permission question, is the service
  reachable with the permission denied and with it allowed. Expect if the connection fails: the test
  says **No answer** and the paragraph about the hotspot or USB tether.
- [ ] **USB tether (#27).** As above with USB tethering and the service on the computer.
- [ ] **Record what `ConnectivityManager` reports.** During both hotspot and tether runs, note
  whether the network that carries the server is listed with the Wi-Fi or Ethernet transport. If the
  permission is required there and the app does not ask, treat the tethered interface's subnet as
  local in `LocalNetworkPlugin.snapshot()` (the one change that would close #27).
- [ ] **Wi-Fi off, address local.** Turn Wi-Fi off, keep mobile data, test a service at a private
  address. Expect: **No answer** with the paragraph about the hotspot or USB tether.
