import collections
import json
import pathlib
import re
import subprocess
import sys

import check_fdroid

root = pathlib.Path(__file__).resolve().parents[2]
errors = []

docs = [*root.glob("*.md"), *root.glob("docs/**/*.md"), *root.glob("specs/**/*.md")]
for doc in docs:
    for target in re.findall(r"\]\(([^)\s]+)\)", doc.read_text(encoding="utf-8")):
        if re.match(r"[a-z]+:|#", target):
            continue
        if doc.parent == root / "docs" / "wiki":
            continue
        if not (doc.parent / target.split("#")[0]).exists():
            errors.append(f"{doc.relative_to(root)}: broken link {target}")

for tasks in root.glob("specs/*/tasks.md"):
    ids = re.findall(r"^- \[[ xX]\] (T\d+)", tasks.read_text(encoding="utf-8"), re.M)
    if len(ids) != len(set(ids)):
        errors.append(f"{tasks.relative_to(root)}: duplicate task ids")

for record in sorted((root / "docs" / "decisions").glob("*.md")):
    if record.name == "README.md":
        continue
    name = record.relative_to(root).as_posix()
    parts = re.match(r"---\n(.*?)\n---\n(.*)\Z", record.read_text(encoding="utf-8"), re.S)
    if not parts:
        errors.append(f"{name}: no front matter (date and title between --- lines)")
        continue
    fields = dict(re.findall(r"^(\w+): ?(.*)$", parts.group(1), re.M))
    if not re.fullmatch(r"\d{4}-\d{2}-\d{2}", fields.get("date", "")):
        errors.append(f"{name}: date must be YYYY-MM-DD")
    elif not record.name.startswith(fields["date"] + "-"):
        errors.append(f"{name}: the file name must start with its date {fields['date']}-")
    if not fields.get("title", "").strip().strip('"'):
        errors.append(f"{name}: title is empty")
    if not parts.group(2).strip():
        errors.append(f"{name}: the decision text is empty")

index = root / "docs" / "release-checks.md"
if "](release-checks/)" not in index.read_text(encoding="utf-8"):
    errors.append("docs/release-checks.md: link the folder with [docs/release-checks/](release-checks/)")
for check in sorted((root / "docs" / "release-checks").glob("*")):
    name = check.relative_to(root).as_posix()
    if check.suffix != ".md" or not check.is_file():
        errors.append(f"{name}: only .md files belong in docs/release-checks")
        continue
    text = check.read_text(encoding="utf-8")
    if not text.startswith("## "):
        errors.append(f"{name}: must start with a ## heading")
    unticked = len(re.findall(r"^- \[ \]", text, re.M))
    for claimed in re.findall(r"All (\d+) steps below are unchecked", text):
        if int(claimed) != unticked:
            errors.append(f"{name}: says All {claimed} steps below are unchecked but has {unticked} unticked boxes; write {unticked}")

STATUSES = ("Done", "Partial", "Missing", "Out of scope")
for parity in sorted((root / "docs" / "product").glob("*-parity.md")):
    name = parity.relative_to(root).as_posix()
    text = parity.read_text(encoding="utf-8")
    stated = {key: int(value) for key, value in re.findall(r"^\| (Done|Partial|Missing|Out of scope|Total) \| (\d+) \|$", text, re.M)}
    if "Total" not in stated:
        continue
    counted = collections.Counter()
    for line in text.split("\n"):
        cells = [cell.strip() for cell in re.split(r"(?<!\\)\|", line)][1:-1]
        if len(cells) >= 4 and cells[2] in STATUSES:
            counted[cells[2]] += 1
    counted["Total"] = sum(counted[status] for status in STATUSES)
    for status in (*STATUSES, "Total"):
        if stated.get(status, 0) != counted[status]:
            errors.append(f"{name}: the summary says {status} {stated.get(status, 0)} but the table has {counted[status]}; write {counted[status]}")

labels = {item["name"] for item in json.loads((root / ".github/labels.json").read_text())}
used = set()
for form in root.glob(".github/ISSUE_TEMPLATE/*.yml"):
    for line in re.findall(r"^labels: (\[.*\])$", form.read_text(), re.M):
        used.update(json.loads(line))
used.update(re.findall(r'^"([^"]+)":$', (root / ".github/labeler.yml").read_text(), re.M))
errors.extend(f"label not defined in labels.json: {name}" for name in sorted(used - labels))

errors.extend(check_fdroid.check(root))

weights = json.loads((root / ".github/scripts/integration_weights.json").read_text())
tests = {p.relative_to(root / "apps/arr_client").as_posix() for p in (root / "apps/arr_client").glob("integration_test/**/*_test.dart")}
errors.extend(f"integration_weights.json: add a weight (seconds in CI) for {name}" for name in sorted(tests - set(weights)))
errors.extend(f"integration_weights.json: no such test file {name}" for name in sorted(set(weights) - tests))
errors.extend(
    f"integration_weights.json: the weight of {name} must be a positive number, not {weight!r}"
    for name, weight in weights.items()
    if isinstance(weight, bool) or not isinstance(weight, (int, float)) or not weight > 0
)


def repeated_keys(text):
    repeated = []

    def collect(pairs):
        counts = collections.Counter(key for key, _ in pairs)
        repeated.extend(key for key, count in counts.items() if count > 1)

    try:
        json.loads(text, object_pairs_hook=collect)
    except json.JSONDecodeError:
        return []
    return repeated


listed = subprocess.run(
    ["git", "-C", str(root), "ls-files", "-z", "--", "*.arb", "*.json"], capture_output=True, text=True, check=True
)
for name in filter(None, listed.stdout.split("\0")):
    if (root / name).is_file():
        text = (root / name).read_text(encoding="utf-8-sig")
        errors.extend(f"{name}: duplicate key {key}" for key in repeated_keys(text))

print("\n".join(errors) or "Repository checks passed.")
sys.exit(1 if errors else 0)
