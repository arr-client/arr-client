# Release checks

Checks run on a release build before it is published. Each says what was verified and what was not.
The commands to repeat them are under [How to run them](#how-to-run-them).

## Pre-release gate (T081), v0.1.0-beta.1

Verdict: **no blocking finding**. Two defects found and fixed; the smaller findings and the gaps are
listed below.

### What was tested

Release builds with R8, signed with a throwaway key, on an emulator (Android 17, API 37,
`google_apis` x86_64, TalkBack 17.0), against throwaway Radarr 7.0.3, Sonarr 4.0.20 and qBittorrent
5.3.1 from `tool/devstack/`.

| Run | Commit | Date | What |
|---|---|---|---|
| A | 4801e13 | 2026-11-26 to 30 | The full pass, much of it driven by hand: connection, stories 2 to 4, secrets, backups, traffic, 200% text, TalkBack |
| A | ed8d16c with this change's fixes, as each was made | 2026-11-30 | Only: update over the 4801e13 build, secret, backup and traffic audit, TalkBack on the queue and a movie, three-button navigation, changed certificate, revoked permission, one double tap |
| B | 42ff457 with both fixes | 2026-11-30 | Build and tests, the scripted checks (connection, 200% text, TalkBack, secrets, backups, traffic), and by hand an address typed without a scheme, artwork turned off and the diagnostic log |

"A" in the tables below stands for either commit of run A.

The commit that gets tagged is the one that counts. **Re-run run B on it** if anything under
`apps/`, `packages/` or the Android build differs from 42ff457 with this change's two fixes. The
APK of the release workflow is signed with the release key and split by ABI; what was run here is
neither that key nor the arm64 APK.

### Results

The letters say which run checked it.

| Check | Result |
|---|---|
| Release build starts, R8 on, SQLite compiled from source | Pass (A, B) |
| Radarr over cleartext HTTP; qBittorrent over HTTP with user name and password | Pass (A, B) |
| Sonarr over HTTPS under a sub-path, self-signed: refused, then accepted | Pass (A, B) |
| The fingerprint shown is the server's own | Pass (A) |
| The accepted certificate is replaced: refused, shown old and new, accepted, connects | Pass (A) |
| Local network permission: explained, asked, granted | Pass (A, B) |
| Local network permission revoked: each service says so | Pass (A); the message took about a minute to appear |
| Saved sign-ins and the accepted certificate survive a restart and an update over the same key | Pass (A) |
| Story 2: libraries, movie and series details, saved data with its age while Radarr is stopped | Pass (A) |
| Story 3: search both services, add a movie, the server has it with the chosen options | Pass (A); adding a series is not verified |
| Story 4: queue with qBittorrent's progress, details, history, mark failed, blocklist and its removal, remove from queue with blocklist | Pass (A) |
| Secrets: logcat (all buffers) | Pass (A, B): none, apart from adbd logging what the test typed |
| Secrets: every file of the app (plain, base64, hex, UTF-16) | Pass (A, B): none |
| Secrets: diagnostic log and what its share button hands on | Pass (A, B): no key or address; that no password shows was checked in A only |
| Backups: cloud backup and device transfer through the local test transport | Pass (A, B): nothing of the app is stored |
| Traffic: only configured hosts and public artwork hosts | Pass (A, B) |
| Traffic: each secret only to its own instance | Pass (A, B) for cleartext; see the limits below |
| Traffic: with third-party artwork off, no public host | Pass (A, B) |
| 200% text, the screens of stories 1 to 4 that were walked | Pass (A, B): everything reachable by scrolling; findings below. Not every screen, see "Not verified" |
| TalkBack, the same screens: names, roles, states, reading order | Pass after the first fix below (A, B); findings below. Not every screen |

Run B results are in [the table of run B](#run-b).

Traffic, from the app's own packets: the three configured addresses (`10.0.2.2` on their ports),
public artwork hosts over TLS (`image.tmdb.org` in both runs, `artworks.thetvdb.com` in run A), and
IPv6 connection attempts to the former's CDN. No UDP.

The manifest of run A's first APK has `INTERNET`, `ACCESS_LOCAL_NETWORK`, `ACCESS_NETWORK_STATE` and
AndroidX's permission of the app's own for its receivers. `allowBackup` is left on, and both rule
files exclude every domain.

The transport reports "rejected" for the app. This is taken to mean that there was nothing to send,
as every domain is excluded; other packages on the same emulator backed up successfully (tried once,
in run A).

The recorded runs of `audit.py` printed megabytes of logcat, the app's files and the backup
manager's result, so they did look at something. The scripts have since been made to fail where they
cannot look (an adb error, no root, nothing to read, a backup that did not run). Those versions were
tried against a stand-in `adb` only, **not on a device**.

### Fixed here

1. A queue row, and the queue block on a movie, were announced by TalkBack as a "Progress bar"
   starting with "0%", not as a button, on Home, Activity and the movie page. Heard fixed on the
   queue and the movie page in run A, and on Home as well in run B.
2. On the page of a search result that every service already has, the last line lay behind the
   three-button navigation bar and could not be scrolled into view. Seen fixed on the emulator in
   run A; run B did not repeat it.

### Found and not fixed (none blocks a beta)

- The queue block on a movie reads its heading "In the queue" as part of the row ("button,
  heading").
- Some section titles are announced with "Heading" and others, such as those of Home and "Details",
  are not. Moving by headings was not tried.
- The choices of the add sheet announce their value only ("Radarr, button"); the label is the item
  before.
- On the add form after a refused certificate, a swipe through with TalkBack read three items up
  to three times in run B while the page scrolled. All items were reached. The cause was not found.
- At 200% the labels of the bottom bar and the text of the search field grow less than the rest, and
  the hint "Filter by title" is cut off.
- At 200% the confirmation dialogs scroll in a small area; the buttons stay visible.
- After the local network permission is revoked, services show "Testing the connection" for about a
  minute before they say why they fail.

### Not verified

- A physical phone, the arm64 and armeabi-v7a APKs, and the release build on any Android version
  but 17 (the minimum is 8.0).
- HTTPS with a publicly trusted certificate to a configured service (public artwork hosts do work),
  and an imported private certificate authority.
- On the release build: basic authentication, custom headers, redirects, the HTML login page and
  most other failure messages, several profiles, disabling and removing services.
  `integration_test/connect_test.dart` and the unit tests cover them. CI runs the integration test
  on a debug build on Android 15, not on the release build.
- **Adding a series**, in either run. Its add page and add sheet (series type, season folders,
  monitoring) were never opened, at any text size or with TalkBack, and no series was added through
  the app: the test series was put there through Sonarr's API. `walk.py` (`search_add`) opens a
  movie only.
- Screens of stories 1 to 4 that were not opened at 200% or with TalkBack, besides those: season and
  episodes, the series tab of the search results, profiles, the unfolded "Advanced" part of the
  service form, the changed certificate, licences. Season and episodes were not opened at all.
- Applying a filter, a sort or the text filter to a library: their controls were only opened.
- Story 4: manual import, "grab now" and bulk removal, as the dev stack produces no stuck, delayed
  or several downloads. `integration_test/activity_test.dart` covers them against fake servers, in a
  debug build; they have not been run on the release build or against a real Radarr or Sonarr.
- TLS traffic was not decrypted. That no credential goes to a public artwork host, or through a
  redirect, rests on the automated tests (`packages/core/test/artwork/`,
  `packages/core/test/network/redirect_test.dart`).
- DNS lookups, which Android's resolver makes, are not attributed to the app.
- A real cloud backup or device-to-device transfer; setup export (no screen yet).
- TalkBack: controls were activated by direct taps; double-tap activation was tried once.
  Announcements of changes (live regions) were not checked, nor Switch Access or a keyboard.
- Screens outside stories 1 to 4 (calendar, wanted, releases, editing, Prowlarr, Bazarr, Seerr).

### Run B

| Check on 42ff457 with the two fixes | Result |
|---|---|
| `flutter analyze`, the app's 599 tests, signed split release build, SQLite from source | Pass |
| `connect.py`: HTTP, self-signed accept, qBittorrent, local network prompt | Pass |
| An address typed without a scheme is tried as `https://`, and the failure says so | Pass |
| `walk.py` at 200%: all flows | Pass; the audit's "small" lines are controls cut off by scrolling |
| `walk.py --talkback`: all flows; queue rows are buttons | Pass |
| `audit.py device`: logcat, app files, both backup kinds | Pass |
| `audit.py traffic`: configured addresses and `image.tmdb.org` only; none public with artwork off | Pass |
| Diagnostic log shared after a failed test: no key or address | Pass |

Changes merged during the gate that run B did **not** exercise: following artwork redirects to other
hosts (no host redirected), accepting a publicly valid certificate despite a pin (needs such a
certificate), and the Bazarr, Seerr and Readarr work (outside stories 1 to 4).

Nor did run B repeat these from run A: the actions of stories 2 to 4 (adding, marking failed,
removing, saved data), the changed certificate, the revoked permission, the update and the
three-button check.

## How to run them

On NixOS or x86_64 Linux, from the repository root, in
`NIXPKGS_ACCEPT_ANDROID_SDK_LICENSE=1 nix-shell --arg withEmulator true`. Everything written goes
under `build/`, which git ignores. The scripts are in `tool/release_gate/`.

1. **Build** and sign with a throwaway key: create one with `keytool` under `build/`, name it in
   `apps/arr_client/android/key.properties` (see [CONTRIBUTING.md](../CONTRIBUTING.md)), build with
   `flutter build apk --release --split-per-abi`, then delete `key.properties`.
2. **Servers**: a stack of its own, so nothing shared is touched.

   ```sh
   export RADARR_PORT=27878 SONARR_PORT=28989 QBITTORRENT_PORT=28080 HTTPS_PORT=28443
   docker compose -p arrgate -f tool/devstack/compose.yaml up -d \
     radarr sonarr qbittorrent https-proxy media-init
   tool/release_gate/seed.py --project arrgate --out build/keys.json \
     --radarr-port $RADARR_PORT --sonarr-port $SONARR_PORT --qbittorrent-port $QBITTORRENT_PORT
   ```

   Container names are as podman-compose makes them (`arrgate_radarr_1`).
3. **Emulator**: a `google_apis` x86_64 image (root `adb`, TalkBack), headless, on a free port.

   ```sh
   adb -s $SERIAL root
   adb -s $SERIAL install apps/arr_client/build/app/outputs/flutter-apk/app-x86_64-release.apk
   tool/release_gate/capture.sh $SERIAL start
   ```

4. **Connection check**, which leaves the app set up for what follows:

   ```sh
   tool/release_gate/connect.py $SERIAL build/keys.json --radarr-port $RADARR_PORT \
     --https-port $HTTPS_PORT --qbittorrent-port $QBITTORRENT_PORT
   ```

   For a changed certificate, remove `/certs/server.crt` and `server.key` in the proxy container and
   restart it; the app must refuse it until it is accepted in the app.
5. **200% text**: `adb -s $SERIAL shell settings put system font_scale 2.0`, then
   `tool/release_gate/walk.py $SERIAL build/walk200`. Read the screenshots. Set the scale back to
   1.0.
6. **TalkBack**: `talkback.py $SERIAL on` (on a new emulator the first one exits with 1 and says
   to run it again; before it,
   `adb shell pm grant com.google.android.marvin.talkback android.permission.POST_NOTIFICATIONS`),
   `talkback.py $SERIAL off`, then `walk.py --talkback $SERIAL build/speech`. Read the
   `*.speech.txt` files. The touchscreen it swipes on is that of the Pixel 6 emulator.
7. **Secrets and traffic**, after the above:

   ```sh
   tool/release_gate/audit.py device $SERIAL build/keys.json build/audit
   tool/release_gate/capture.sh $SERIAL pull build/app.pcap
   tool/release_gate/audit.py traffic build/app.pcap build/keys.json
   ```

   `traffic --since $(adb shell date +%s)` limits it to what follows, for example after turning
   third-party artwork off.

   A script that exits with a status other than 0 has not passed; `audit.py` says `NOT CHECKED`
   where it could not look. `walk.py` does not fail on its findings: read them.
8. **By hand**: add a movie and a series from the search, the series at 200% and with TalkBack too
   (`walk.py` does not); mark a grab failed, remove it from the blocklist
   (`seed.py --push-only` refills the queue); remove a queue entry; read the diagnostic log and share
   it.
9. **Clean up**: `adb -s $SERIAL emu kill`, `docker compose -p arrgate -f tool/devstack/compose.yaml
   down -v`, and delete `build/keys.json` and the throwaway key. podman-compose may leave the
   `media-init` container, volumes and network behind.
