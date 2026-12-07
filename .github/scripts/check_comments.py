import pathlib
import subprocess
import sys

root = pathlib.Path(__file__).resolve().parents[2]
sys.path.insert(0, str(root / "tool"))

import strip_comments


def check(files, read):
    errors = []
    for path in files:
        if not strip_comments.in_scope(path):
            continue
        text = read(path)
        for comment in strip_comments.find_comments(path, text):
            line = strip_comments.line_of(text, comment.start)
            first = text[comment.start : comment.end].splitlines()[0]
            what = "docstring" if comment.docstring else "comment"
            errors.append(
                f"{path}:{line}: {what} not allowed: {first[:60]!r}. Remove it: names and tests carry meaning, "
                "and the reason goes in the pull request description or a file in docs/decisions/. "
                "To strip a whole file: python3 tool/strip_comments.py PATH"
            )
    return errors


def main():
    listed = subprocess.run(
        ["git", "ls-files", "-z"], cwd=root, check=True, capture_output=True, text=True
    ).stdout.split("\0")
    files = [p for p in listed if p and (root / p).is_file()]
    errors = check(files, lambda p: (root / p).read_text(encoding="utf-8"))
    print("\n".join(errors) or "No comments in code.")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
