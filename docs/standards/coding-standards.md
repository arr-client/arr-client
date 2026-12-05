# Coding standards

These apply to every pull request. "CI" marks what is checked automatically; the rest is checked in
review. To change a standard, open a pull request that edits this file.

## Language and style

- Follow [Effective Dart](https://dart.dev/effective-dart).
- `dart format` with default settings (CI).
- `flutter analyze` is clean, with the rules in `analysis_options.yaml` (CI). An `// ignore:` is justified
  in the pull request description.
- No `dynamic` outside JSON decoding. No `!` where a null check or pattern match will do.
- Sound null safety; prefer `final`; models are immutable.

## No comments in code

Code has no comments. Names and tests carry the meaning: if a line needs explaining, rename it,
extract it or pin it down with a test. The reason for a change goes in the pull request description;
a decision that is costly to reverse goes in [decisions](../decisions.md).

- This covers Dart, Kotlin and Gradle, Python (including docstrings), shell, YAML (including the
  scripts in `run:` and `script:` blocks), `.properties`, nginx `.conf`, Nix and ignore files. It
  does not cover Markdown, JSON, ARB (the `@key` entries are data), XML, or the vendored `.specify/`,
  `.claude/` and `third_party/`.
- Directives that tools read are allowed, with no prose after them: Dart `// ignore:`,
  `// ignore_for_file:`, `// dart format off` and `on`, `// coverage:ignore-*` and `// @dart=`;
  Python `# noqa`, `# type:`, `# pragma:` and a coding line; `#!` lines; `# shellcheck`;
  `# yaml-language-server` and `# yamllint`; and the version after a pinned action
  (`uses: owner/repo@<sha> # v7`), which Dependabot reads to update the pin.
- A Python module docstring that the script prints as its usage (`__doc__`) stays.
- TODO and FIXME are not comments to leave behind: open an issue.
- CI runs `python3 .github/scripts/check_comments.py` and names each file and line. To remove them,
  run `python3 tool/strip_comments.py PATH...` (or `--all`): it is safe to run again after a rebase.

## Naming and layout

- Files `snake_case.dart`, one main public type per file.
- Packages expose one entry point; everything else is under `lib/src/`, except test support that
  `core` offers to modules under `lib/testing/`.
- Each package's `l10n.yaml` sets `output-dir: lib/src/l10n/generated`, which is not committed.
- Name by role: `RadarrApi`, `MovieDto`, `RadarrLibraryAdapter`, `MovieDetailController`,
  `MovieDetailScreen`.
- Tests end in `_test.dart` and are grouped as the plan shows: `test/contract/` and `test/widget/`
  in modules, otherwise by source area.

## Errors and async

- Operations that cross a module boundary return `Result<T, ServiceFailure>`; they do not throw.
- Never catch and discard. Map to a failure or let it surface.
- Cancel work when its screen or profile goes away. Never retry a write.

## Security

- Never log, print or put in an exception message: tokens, passwords, headers, cookies, full URLs
  with queries.
- Only the core network layer creates HTTP clients.
- Fixtures are sanitized before commit.

## User interface

See also the [UI standard](ui.md).

- All visible text is localized; no string literals in widgets.
- Every screen handles loading, empty, error and stale states.
- Semantics labels on icon-only controls; touch targets at least 48 dp; test at 200% text.
- Colours and spacing come from the theme.

## Tests

- Adapters are test-first against recorded responses.
- Prefer hand-written fakes to mocks.
- A bug fix comes with a test that failed before it.
- Tests do not touch the network or real servers.

## Dependencies

- A new dependency states why it is needed, and is GPL-3.0 compatible with no proprietary SDKs (CI
  once `tool/check_licenses.dart` exists).

## Documentation and commits

- Public APIs of `core`, `ui` and `servarr` are named so that they need no doc comments.
- Pull request titles follow [Conventional Commits](https://www.conventionalcommits.org/).
- A decision that is costly to reverse is recorded in `docs/decisions.md`.
