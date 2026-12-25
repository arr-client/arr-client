# Release checks

Checks run on a release build before it is published. Each says what was verified and what was not.
The commands to repeat them are under [How to run them](#how-to-run-them).

## Where the checks are

Every check is one file in [docs/release-checks/](release-checks/), named after its heading: the
real-server rounds of a service, its contract fixtures, and the device checklist of each screen or
feature. Open the folder to see them all; this page does not list them, so that a pull request that
adds one never edits a line another pull request edits.

To add a check, add one file to `docs/release-checks/` and change nothing else. Name it with
lowercase words and hyphens (`seerr-person-photos-808-device-checklist.md`), start it with a `##`
heading, and put the issue or pull request number in the name and the heading. A file that says "All N
steps below are unchecked" must be right: `python3 .github/scripts/check_repo.py` fails when N is not
the number of unticked boxes (`- [ ]` at the start of a line) in that file, and when a file in the folder
is not a `.md` file with a `##` heading. Link to another check by its file, for example
`other-check.md#a-heading`, and to the commands below as `../release-checks.md#how-to-run-them`.

Never tick a box in a pull request: a box is ticked by the person who ran the step on a device.

## How to run them

On NixOS or x86_64 Linux, from the repository root, in
`NIXPKGS_ACCEPT_ANDROID_SDK_LICENSE=1 nix-shell --arg withEmulator true`. Everything written goes
under `build/`, which git ignores. The scripts are in `tool/release_gate/`. A local build keeps
Flutter's file names (`app-<abi>-release.apk`); the files of a release after v0.5.0-beta.1 are named
`arr-client-<tag>-<sha>-<abi>.apk` (see [CONTRIBUTING.md](../CONTRIBUTING.md#releases)).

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
