import json
import pathlib
import re
import sys

root = pathlib.Path(__file__).resolve().parents[1]
index = root / "docs" / "decisions.md"
directory = root / "docs" / "decisions"

ROW = re.compile(r"^\| (\d{4}-\d{2}-\d{2}) \| (.*) \|$")


def slug(text, taken):
    words = re.findall(r"[a-z0-9]+", text.lower())
    base = "-".join(words[:7])[:60].strip("-") or "decision"
    name, count = base, 1
    while name in taken:
        count += 1
        name = f"{base}-{count}"
    taken.add(name)
    return name


def title(text):
    first = re.split(r"(?<=[.;:])\s", text, maxsplit=1)[0]
    first = re.sub(r"\s+", " ", first).strip().rstrip(".;:")
    return first if len(first) <= 100 else first[:97].rstrip() + "..."


def main():
    lines = index.read_text(encoding="utf-8").split("\n")
    rows = [(m.group(1), m.group(2)) for m in map(ROW.match, lines) if m]
    if not rows:
        sys.exit("no table rows in docs/decisions.md")
    directory.mkdir(exist_ok=True)
    taken = {}
    for date, text in rows:
        names = taken.setdefault(date, set())
        name = slug(text, names)
        body = f"---\ndate: {date}\ntitle: {json.dumps(title(text), ensure_ascii=False)}\n---\n\n{text}\n"
        (directory / f"{date}-{name}.md").write_text(body, encoding="utf-8")
    written = sorted(p for p in directory.glob("*.md") if p.name != "README.md")
    texts = [p.read_text(encoding="utf-8").split("\n---\n\n", 1)[1].rstrip("\n") for p in written]
    if len(written) != len(rows) or sorted(texts) != sorted(text for _, text in rows):
        sys.exit("the files do not match the rows")
    print(f"{len(rows)} rows, {len(written)} files")


main()
