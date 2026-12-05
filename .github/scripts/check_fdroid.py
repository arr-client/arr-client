import pathlib
import re

LIMITS = {"title.txt": 30, "short_description.txt": 80, "full_description.txt": 4000}
CHANGELOG_BYTES = 500
HIGHEST_VERSION_CODE = 2_100_000_000
CHANGELOG_NAME = re.compile(r"[1-9]\d*\.txt\Z")


def version_code_problem(name):
    if not CHANGELOG_NAME.match(name):
        return "is not named <versionCode>.txt"
    code = int(name[:-4])
    if code > HIGHEST_VERSION_CODE:
        return f"is above Android's highest version code, {HIGHEST_VERSION_CODE}"
    if code % 100 == 0:
        return "does not end in a beta number or 99, so no release tag gives that version code"
    return None


def check(root):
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
            else:
                body = path.read_bytes().removesuffix(b"\n")
                if not body.strip():
                    errors.append(f"{shown}/changelogs/{path.name}: empty")
                elif len(body) > CHANGELOG_BYTES:
                    errors.append(f"{shown}/changelogs/{path.name}: over {CHANGELOG_BYTES} bytes")
    return errors


def missing_changelogs(root, version_code):
    languages = [p for p in pathlib.Path(root, "fastlane/metadata/android").glob("*/") if p.is_dir()]
    return [f"{p.relative_to(root)}/changelogs/{version_code}.txt: missing, add it before tagging"
            for p in sorted(languages) if not (p / "changelogs" / f"{version_code}.txt").is_file()]


if __name__ == "__main__":
    import sys

    root = pathlib.Path(__file__).resolve().parents[2]
    problems = check(root) + (missing_changelogs(root, sys.argv[1]) if len(sys.argv) > 1 else [])
    print("\n".join(problems) or "F-Droid metadata passed.")
    sys.exit(1 if problems else 0)
