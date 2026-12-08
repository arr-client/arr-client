# Contributing

Everyone taking part follows the [Code of Conduct](CODE_OF_CONDUCT.md). Thank you for helping. Code, testing against your own servers, documentation, translations and bug
reports are all useful.

## Ground rules

Read the [constitution](.specify/memory/constitution.md). The two that decide most questions:

- **Usage, not configuration.** Features that edit server configuration are not accepted.
- **Modules stay independent.** A service module never imports another module, and the core never
  imports a module.

**No comments in code.** Names and tests carry the meaning; the reason for a change goes in the pull
request description. CI rejects comments in source, except the directives that tools read (see the
[coding standards](docs/standards/coding-standards.md#no-comments-in-code)).

Code follows the [coding standards](docs/standards/coding-standards.md) and
[patterns](docs/standards/patterns.md), and UI changes the [UI standard](docs/standards/ui.md).

## Development environment

With [Nix](https://nixos.org), `shell.nix` provides the pinned Flutter, JDK, Android SDK and tools.
It needs you to accept the Android SDK licences listed in that file, so read it first:

```sh
NIXPKGS_ACCEPT_ANDROID_SDK_LICENSE=1 nix-shell   # accepts the licences
```

With direnv, `direnv allow` does the same through `.envrc`. Add `--arg withEmulator true` for an
emulator.

Without Nix, install Flutter 3.50.1, JDK 17 and the Android SDK. SQLite is compiled from the source
in `third_party/`, so tests on Linux also need Clang and `llvm-ar` on the `PATH`.

## Build, run and check

These were tested in the Nix shell on x86_64 Linux. Start at the repository root:

```sh
flutter pub get                    # the whole workspace
bash .github/scripts/codegen.sh    # generated files, which are not committed
```

Run the checks before opening a pull request:

```sh
dart format --output=none --set-exit-if-changed .
flutter analyze
dart run tool/check_dependencies.dart
dart run tool/check_licenses.dart
dart run tool/check_sqlite_source.dart
python3 .github/scripts/check_repo.py
python3 .github/scripts/check_comments.py
dart test tool/test
for dir in apps/* packages/* packages/modules/*; do
  if [ -d "$dir/test" ]; then (cd "$dir" && flutter test) || echo "FAILED: $dir"; fi
done
```

Package tests run per package, from its directory, which is what the loop does.

Build and run from the app directory:

```sh
cd apps/arr_client
flutter build apk --debug      # build/app/outputs/flutter-apk/app-debug.apk
flutter build apk --release    # build/app/outputs/flutter-apk/app-release.apk
flutter run                    # needs a device or emulator; check with `flutter devices`
```

The app needs Android 8.0 (API 26) or later, and so far shows only an empty screen.

A release build is **unsigned** unless you give it a key, and Android does not install an unsigned
APK, so use a debug build. To sign release builds with a key of your own, create
`apps/arr_client/android/key.properties`:

```properties
storeFile=/absolute/path/to/your.p12
storePassword=...
keyAlias=...
keyPassword=...
```

All four are needed; the build fails if one is missing. A PKCS12 keystore, which `keytool` makes by
default, has one password: give it for both. In this file, write a backslash as `\\`. Git ignores the
file and `*.jks` and `*.keystore` files; keep keys outside the repository all the same.

### Emulator

In a shell started with `--arg withEmulator true`, create a virtual device once (answer `no` to the
custom hardware profile). `flutter emulators --create` does not find the system images in the Nix
shell, so use `avdmanager`:

```sh
avdmanager create avd --name arr --package "system-images;android-36;google_apis;x86_64"
```

Then start it, and run `flutter run` from a second shell:

```sh
emulator -avd arr -no-window -gpu swiftshader_indirect -feature -Vulkan
```

This headless form is the one that has been tested. `-no-window` hides the screen; leave it out to
see it. The two graphics options avoid an emulator crash seen with software rendering.

### Integration tests

The tests in `apps/arr_client/integration_test/` run the app on a device or emulator, against fake
servers that the tests start on the device itself; they need no server and keep their data apart from
what an installed app has saved. CI divides the `*_test.dart` files among several emulators by
itself, so a new file needs no change to the workflow. Run one file at a time, as CI does:

```sh
cd apps/arr_client
flutter test integration_test/connect_test.dart -d <device id from `flutter devices`>
```

A run ends by uninstalling the app, so use an emulator rather than a phone whose app data you want
to keep. What the tests share is in `integration_test/support/`.

`notifications_test.dart` also needs Android's own screens driven (the permission question, the
notification settings and the notification shade), which `.github/scripts/integration_host.py` does
with `adb` while it runs the test; CI runs every file through it. Plain `flutter test` stops at the
first of them. Run that file from the repository root, on an emulator without the app installed:

```sh
python3 .github/scripts/integration_host.py integration_test/notifications_test.dart
```

With several devices connected, `ANDROID_SERIAL=<device id>` before the command names the one to use.

## Optional tools

None of these is required.

- [Agent skills](.claude/skills/README.md) for Spec Kit, Flutter and Dart are in the repository.
- Dart's MCP server (`dart mcp-server`, part of the Dart SDK) lets an agent analyze and test the
  project.
- [deslop](https://github.com/agent-sh/deslop) checks a change for stale docs, broken paths,
  duplicated code and leaked secrets. Install it yourself if you want it; it can send flagged lines
  to a language model, so read its documentation first.

## How work flows

This project is spec-driven, using [GitHub Spec Kit](https://github.com/github/spec-kit).

| Change | What to do |
|---|---|
| Bug fix, docs, translation | Open an issue, then a pull request |
| Task already in `tasks.md` | Say so on its issue (or open one), then a pull request |
| New feature or new service | Open an issue first. Once a maintainer accepts it, send the spec as its own pull request (`specify` → `clarify` → `plan` → `tasks` → `analyze`), then implement |

Spec Kit commands are included for Claude Code (`/speckit-specify` and friends). You do not need
an AI tool: the templates in `.specify/templates/` can be filled in by hand.

Each new feature gets its own `specs/NNN-short-name/` directory.

Spec Kit remembers the current feature in an uncommitted file. To work on tasks of the **existing**
feature from a fresh clone, point it there:

```sh
export SPECIFY_FEATURE_DIRECTORY=specs/001-arr-companion-app
```

Before specifying a **new** feature, `unset SPECIFY_FEATURE_DIRECTORY`; otherwise
`/speckit-specify` would overwrite the existing spec.

## Pull requests

- Branch from `main`; keep one topic per pull request.
- Title in [Conventional Commits](https://www.conventionalcommits.org/) style, for example
  `feat(radarr): add interactive search`.
- Add or update tests. Service adapters are test-first, using recorded responses.
- The title's `feat`, `fix` or `docs` prefix also labels the pull request for the release notes.
- Generated Dart files are not committed.
- CI must pass. A maintainer then adds the pull request to the merge queue, which runs CI again on
  it together with the latest `main` and merges it only if that passes. CI does not run on `main`.

## Adding a service

Follow the [module contract](specs/001-arr-companion-app/contracts/module-contract.md). A module
lives in `packages/modules/<service>/` and is registered in one place in the app. It should need no
change to core or to other modules. Also:

1. List every request it makes in your spec's contract and in
   `packages/modules/<service>/test/allow_list.dart`; tests fail on anything else.
2. Add a `service: <name>` label to `.github/labels.json` and a path rule to `.github/labeler.yml`.
3. Add the service to the Service dropdown in `.github/ISSUE_TEMPLATE/bug.yml` and `feature.yml`,
   and to the table in `.github/workflows/issue-triage.yml`.

## Test data and secrets

Never commit API keys, passwords, host names or personal library data. Recorded responses must be
sanitized first. If you paste logs into an issue, check them for keys.

## Releases

Maintainers push a tag on `main`: `vX.Y.Z`, or `vX.Y.Z-beta.N` for a pre-release (the `-` is what
marks the GitHub release as one). Nothing has to be committed first: the release workflow takes the
version name and the Android version code from the tag, and refuses a tag that is not higher than
every earlier one. The `version` in `apps/arr_client/pubspec.yaml` is only for local builds.

F-Droid reads `fastlane/metadata/android/` at the tagged commit. Before tagging, add a changelog
there for the release, `changelogs/<versionCode>.txt` (500 bytes at most), named for the version
code the tag gives (`python3 .github/scripts/check_version.py vX.Y.Z` prints it as the build
number), in the commit that gets tagged. The release workflow refuses a tag without one.

The workflow signs the APKs with the key in the secrets of the `release` environment:
`ANDROID_KEYSTORE_BASE64` (the keystore file in base64), `ANDROID_STORE_PASSWORD`,
`ANDROID_KEY_ALIAS` and `ANDROID_KEY_PASSWORD`. It refuses to publish an APK that is unsigned or
signed with a debug key.

The release has one APK for each ABI, named `arr-client-<tag>-<sha>-<abi>.apk`, where `<sha>` is the
first 7 characters of the tagged commit (for example `arr-client-v1.0.0-0a1b2c3-arm64-v8a.apk`), and
`SHA256SUMS`, which lists them by those names. Releases up to v0.5.0-beta.1 keep the names
`app-<abi>-release.apk`. In the release notes, tell the reader to check a download like this:

```sh
sha256sum --check --ignore-missing SHA256SUMS
apksigner verify --print-certs arr-client-<tag>-<sha>-arm64-v8a.apk
```

## License

Contributions are accepted under GPL-3.0, the project's license.
