"""Checks the F-Droid metadata in fastlane/metadata/android against the store's limits.

Title 30 characters, short description 80, full description 4000, a changelog 500 bytes. A changelog
is named after the version code of the release it describes, as check_version.py computes it from
the tag: a whole number up to Android's highest, whose last two digits (the beta, or 99 for a final
release) are not 00.
"""
import pathlib
import re

LIMITS = {"title.txt": 30, "short_description.txt": 80, "full_description.txt": 4000}
CHANGELOG_BYTES = 500
HIGHEST_VERSION_CODE = 2_100_000_000
CHANGELOG_NAME = re.compile(r"[1-9]\d*\.txt\Z")


def version_code_problem(name):
    """Why `name` is not the file name of a changelog, or None."""
    if not CHANGELOG_NAME.match(name):
        return "is not named <versionCode>.txt"
    code = int(name[:-4])
    if code > HIGHEST_VERSION_CODE:
        return f"is above Android's highest version code, {HIGHEST_VERSION_CODE}"
    if code % 100 == 0:
        return "does not end in a beta number or 99, so no release tag gives that version code"
    return None


def check(root):
    """The problems of the metadata under `root`, as lines."""
    errors = []
    for language in sorted(pathlib.Path(root, "fastlane/metadata/android").glob("*/")):
        if not language.is_dir():
            continue
        shown = language.relative_to(root)
        for name, limit in LIMITS.items():
            path = language / name
            if not path.is_file():
                errors.append(f"{shown}/{name}: missing")
                continue
            text = path.read_text(encoding="utf-8").removesuffix("\n")
            if not text.strip():
                errors.append(f"{shown}/{name}: empty")
            elif len(text) > limit:
                errors.append(f"{shown}/{name}: {len(text)} characters, the limit is {limit}")
        for path in sorted((language / "changelogs").glob("*")):
            problem = version_code_problem(path.name)
            if problem:
                errors.append(f"{shown}/changelogs/{path.name}: {problem}")
            elif len(path.read_bytes().removesuffix(b"\n")) > CHANGELOG_BYTES:
                errors.append(f"{shown}/changelogs/{path.name}: over {CHANGELOG_BYTES} bytes")
    return errors
