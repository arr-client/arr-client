import argparse
import ast
import io
import pathlib
import re
import subprocess
import sys
import tempfile
import tokenize

ROOT = pathlib.Path(__file__).resolve().parents[1]

EXCLUDED_PREFIXES = (".specify/", ".claude/", "third_party/", "docs/", "specs/")

DART_KEEP = re.compile(
    r"^//\s*(ignore:|ignore_for_file\b|dart format (off|on)\b|coverage:ignore-(line|start|end|file)\b|@dart\s*=)"
)
KOTLIN_KEEP = re.compile(r"^//\s*(noinspection\b|ktlint-disable\b|ktlint-enable\b)")
PYTHON_KEEP = re.compile(
    r"^#\s*(noqa\b|type:|pragma:|pylint:|fmt:|isort:|mypy:|pyright:|ruff:|nosec\b)"
)
PYTHON_CODING = re.compile(r"^#.*?coding[:=]\s*[-\w.]+")
SHELL_KEEP = re.compile(r"^#\s*(shellcheck\b|shfmt\b)")
YAML_KEEP = re.compile(r"^#\s*(yaml-language-server\b|yamllint\b)")
YAML_SHA_PIN = re.compile(r"\buses:\s*\S+@[0-9a-f]{40}\s*$")

HASH_LINE_NAMES = {".gitignore", ".gitattributes", ".editorconfig", ".envrc"}

LANGUAGES = {
    ".dart": "dart",
    ".kt": "kotlin",
    ".kts": "kotlin",
    ".py": "python",
    ".sh": "shell",
    ".yml": "yaml",
    ".yaml": "yaml",
    ".properties": "hash",
    ".conf": "shell",
    ".template": "shell",
    ".nix": "nix",
}

IDENT = re.compile(r"[A-Za-z0-9_$]")


class Comment:
    def __init__(self, start, end, replacement="", docstring=False):
        self.start = start
        self.end = end
        self.replacement = replacement
        self.docstring = docstring


def language_of(path):
    path = pathlib.PurePosixPath(path)
    if path.name in HASH_LINE_NAMES:
        return "hash"
    return LANGUAGES.get(path.suffix)


def in_scope(path):
    return language_of(path) is not None and not str(path).startswith(EXCLUDED_PREFIXES)


def scan_c_like(text, lang):
    comments = []
    n = len(text)
    dart = lang == "dart"

    def block_comment(i):
        depth = 1
        j = i + 2
        while j < n and depth:
            if text.startswith("/*", j):
                depth += 1
                j += 2
            elif text.startswith("*/", j):
                depth -= 1
                j += 2
            else:
                j += 1
        return j

    def string(i, quote, triple, raw, interpolate):
        while i < n:
            c = text[i]
            if c == "\\" and not raw:
                i += 2
                continue
            if interpolate and c == "$" and text.startswith("{", i + 1):
                i = code(i + 2, True) + 1
                continue
            if c == quote:
                if not triple:
                    return i + 1
                if text.startswith(quote * 3, i):
                    j = i + 3
                    while not dart and j < n and text[j] == quote:
                        j += 1
                    return j
            if c == "\n" and not triple:
                return i
            i += 1
        return n

    def code(i, nested):
        depth = 0
        while i < n:
            c = text[i]
            if text.startswith("//", i):
                j = text.find("\n", i)
                j = n if j < 0 else j
                comments.append(Comment(i, j))
                i = j
            elif text.startswith("/*", i):
                j = block_comment(i)
                comments.append(Comment(i, j))
                i = j
            elif c in "\"'":
                if not dart and c == "'":
                    j = i + 1
                    while j < n and text[j] != "'" and text[j] != "\n":
                        j += 2 if text[j] == "\\" else 1
                    i = j + 1
                    continue
                raw = dart and i > 0 and text[i - 1] == "r" and (i < 2 or not IDENT.match(text[i - 2]))
                triple = text.startswith(c * 3, i)
                if triple:
                    i = string(i + 3, c, True, raw or (not dart), not raw)
                else:
                    i = string(i + 1, c, False, raw, not raw)
            elif c == "{":
                depth += 1
                i += 1
            elif c == "}":
                if nested and depth == 0:
                    return i
                depth -= 1
                i += 1
            else:
                i += 1
        return n

    start = 0
    if dart and text.startswith("#!"):
        start = text.find("\n") if "\n" in text else n
    code(start, False)
    return comments


def scan_nix(text):
    comments = []
    n = len(text)

    def dq(i):
        while i < n:
            c = text[i]
            if c == "\\":
                i += 2
            elif text.startswith("${", i):
                i = code(i + 2, True) + 1
            elif c == '"':
                return i + 1
            else:
                i += 1
        return n

    def indented(i):
        while i < n:
            if text.startswith("'''", i) or text.startswith("''$", i) or text.startswith("''\\", i):
                i += 3
            elif text.startswith("${", i):
                i = code(i + 2, True) + 1
            elif text.startswith("''", i):
                return i + 2
            else:
                i += 1
        return n

    def code(i, nested):
        depth = 0
        while i < n:
            c = text[i]
            if c == "#":
                j = text.find("\n", i)
                j = n if j < 0 else j
                comments.append(Comment(i, j))
                i = j
            elif text.startswith("/*", i):
                j = text.find("*/", i + 2)
                j = n if j < 0 else j + 2
                comments.append(Comment(i, j))
                i = j
            elif c == '"':
                i = dq(i + 1)
            elif text.startswith("''", i):
                i = indented(i + 2)
            elif c == "{":
                depth += 1
                i += 1
            elif c == "}":
                if nested and depth == 0:
                    return i
                depth -= 1
                i += 1
            else:
                i += 1
        return n

    code(0, False)
    return comments


def scan_shell(text, heredocs=True):
    comments = []
    n = len(text)
    pending = []
    heredoc_start = re.compile(r"<<(-?)\s*(?:\\?(\w+)|'([^']+)'|\"([^\"]+)\")")

    def double_quoted(i):
        while i < n and text[i] != '"':
            if text[i] == "\\":
                i += 2
            elif text.startswith("$(", i):
                i = code(i + 2, True) + 1
            else:
                i += 1
        return i + 1

    def code(i, nested):
        depth = 0
        while i < n:
            c = text[i]
            if c == "\n":
                i += 1
                while pending:
                    delimiter, strip_tabs = pending.pop(0)
                    while i < n:
                        j = text.find("\n", i)
                        j = n if j < 0 else j
                        line = text[i:j]
                        i = min(j + 1, n)
                        if (line.lstrip("\t") if strip_tabs else line) == delimiter:
                            break
                continue
            if c == "\\":
                i += 2
            elif c == "'":
                j = text.find("'", i + 1)
                i = n if j < 0 else j + 1
            elif c == '"':
                i = double_quoted(i + 1)
            elif c == "$" and text.startswith("$'", i):
                i += 2
                while i < n and text[i] != "'":
                    i += 2 if text[i] == "\\" else 1
                i += 1
            elif c == "#" and (i == 0 or text[i - 1] in " \t\n;&|" or (text[i - 1] == "(" and (i < 2 or text[i - 2] != "$"))):
                j = text.find("\n", i)
                j = n if j < 0 else j
                comments.append(Comment(i, j))
                i = j
            elif c == "(":
                depth += 1
                i += 1
            elif c == ")":
                if nested and depth == 0:
                    return i
                depth -= 1
                i += 1
            elif text.startswith("<<<", i):
                i += 3
            elif heredocs and text.startswith("<<", i):
                m = heredoc_start.match(text, i)
                if m:
                    pending.append((m.group(2) or m.group(3) or m.group(4), m.group(1) == "-"))
                    i = m.end()
                else:
                    i += 2
            else:
                i += 1
        return n

    code(0, False)
    return comments


def scan_hash_lines(text):
    comments = []
    offset = 0
    for line in text.split("\n"):
        if line.lstrip().startswith(("#", ";")):
            comments.append(Comment(offset + len(line) - len(line.lstrip()), offset + len(line)))
        offset += len(line) + 1
    return comments


BLOCK_HEADER = re.compile(r"(?:^|\s)[|>][-+0-9]*$")


def scan_yaml(text):
    comments = []
    lines = text.split("\n")
    offsets = []
    off = 0
    for line in lines:
        offsets.append(off)
        off += len(line) + 1
    quote = None
    block = None
    index = 0

    def finish(block):
        start_line, end_line, key, parent = block
        if end_line <= start_line:
            return
        body_start = offsets[start_line]
        body_end = offsets[end_line - 1] + len(lines[end_line - 1])
        body = text[body_start:body_end]
        if key == "run":
            for c in scan_shell(body):
                comments.append(Comment(c.start + body_start, c.end + body_start))
        elif key == "script":
            pos = 0
            for line in body.split("\n"):
                if line.lstrip().startswith("//"):
                    comments.append(Comment(body_start + pos + len(line) - len(line.lstrip()), body_start + pos + len(line)))
                pos += len(line) + 1

    while index < len(lines):
        line = lines[index]
        if block is not None:
            indent = len(line) - len(line.lstrip(" "))
            if line.strip() == "" or indent > block[3]:
                index += 1
                continue
            finish((block[0], index, block[2], block[3]))
            block = None
        i = 0
        comment_at = None
        while i < len(line):
            c = line[i]
            if quote:
                if quote == '"' and c == "\\":
                    i += 2
                    continue
                if c == quote:
                    if quote == "'" and line.startswith("''", i):
                        i += 2
                        continue
                    quote = None
                i += 1
                continue
            before = line[i - 1] if i else " "
            if c == "#" and before in " \t":
                comment_at = i
                break
            if c in "\"'" and before in " \t[{,:?":
                quote = c
            i += 1
        code_part = line if comment_at is None else line[:comment_at]
        if comment_at is not None:
            comment = line[comment_at:]
            if not (YAML_KEEP.match(comment) or YAML_SHA_PIN.search(code_part.rstrip())):
                comments.append(Comment(offsets[index] + comment_at, offsets[index] + len(line)))
        if quote is None:
            stripped = code_part.rstrip()
            m = BLOCK_HEADER.search(stripped)
            if m:
                head = stripped[: m.start()].rstrip()
                if head == "" or head.endswith((":", "-")):
                    col = len(line) - len(line.lstrip(" "))
                    dash = col
                    rest = line[col:]
                    while rest.startswith("- "):
                        dash = col
                        col += 2
                        while col < len(line) and line[col] == " ":
                            col += 1
                        rest = line[col:]
                    key_text = rest.split(":", 1)[0].strip() if ":" in rest else ""
                    parent = dash if rest.startswith(("|", ">")) else col
                    block = (index + 1, 0, key_text.strip("'\""), parent)
        index += 1
    if block is not None:
        finish((block[0], len(lines), block[2], block[3]))
    return comments


def docstring_nodes(tree):
    found = []
    for node in ast.walk(tree):
        if isinstance(node, (ast.Module, ast.ClassDef, ast.FunctionDef, ast.AsyncFunctionDef)):
            body = node.body
            if (
                body
                and isinstance(body[0], ast.Expr)
                and isinstance(body[0].value, ast.Constant)
                and isinstance(body[0].value.value, str)
            ):
                found.append((node, body[0]))
    return found


def uses_module_doc(tree):
    return any(isinstance(n, ast.Name) and n.id == "__doc__" for n in ast.walk(tree))


def scan_python(text, kept=None):
    comments = []
    lines = text.split("\n")
    offsets = []
    off = 0
    for line in lines:
        offsets.append(off)
        off += len(line) + 1
    for token in tokenize.generate_tokens(io.StringIO(text).readline):
        if token.type != tokenize.COMMENT:
            continue
        row, col = token.start
        value = token.string
        if row == 1 and value.startswith("#!"):
            continue
        if row <= 2 and PYTHON_CODING.match(value):
            continue
        span = Comment(offsets[row - 1] + col, offsets[row - 1] + token.end[1])
        if PYTHON_KEEP.match(value):
            if kept is not None:
                kept.append(span)
            continue
        comments.append(span)
    tree = ast.parse(text)
    keep_module = uses_module_doc(tree)
    for owner, statement in docstring_nodes(tree):
        if isinstance(owner, ast.Module) and keep_module:
            continue
        start = offsets[statement.lineno - 1] + statement.col_offset
        end = offsets[statement.end_lineno - 1] + statement.end_col_offset
        replacement = "pass" if len(owner.body) == 1 and not isinstance(owner, ast.Module) else ""
        comments.append(Comment(start, end, replacement, True))
    return comments


def trailing_prose(text, kept, marker):
    extra = []
    for c in kept:
        body = text[c.start : c.end]
        match = re.search(r"\s(?:" + re.escape(marker) + r"|-|--|\u2013|\u2014)(?:\s|$)", body)
        if match:
            extra.append(Comment(c.start + match.start(), c.end))
    return extra


def find_comments(path, text):
    lang = language_of(path)
    kept = []
    if lang in ("dart", "kotlin"):
        keep = DART_KEEP if lang == "dart" else KOTLIN_KEEP
        every = scan_c_like(text, lang)
        comments = [c for c in every if not keep.match(text[c.start : c.end])]
        kept = [c for c in every if keep.match(text[c.start : c.end])]
        marker = "//"
    elif lang == "python":
        comments = scan_python(text, kept)
        marker = "#"
    elif lang == "shell":
        every = scan_shell(text, heredocs=not str(path).endswith((".conf", ".template")))
        keeps = [
            c
            for c in every
            if SHELL_KEEP.match(text[c.start : c.end]) or (c.start == 0 and text.startswith("#!"))
        ]
        comments = [c for c in every if c not in keeps]
        kept = [c for c in keeps if not text[c.start : c.end].startswith("#!")]
        marker = "#"
    elif lang == "yaml":
        every = scan_yaml(text)
        comments = [c for c in every if not SHELL_KEEP.match(text[c.start : c.end])]
        kept = [c for c in every if SHELL_KEEP.match(text[c.start : c.end])]
        marker = "#"
    elif lang == "nix":
        comments = scan_nix(text)
        marker = "#"
    elif lang == "hash":
        comments = scan_hash_lines(text)
        marker = "#"
    else:
        comments = []
        marker = "#"
    comments = comments + trailing_prose(text, kept, marker)
    return sorted(comments, key=lambda c: c.start)


def line_of(text, offset):
    return text.count("\n", 0, offset) + 1


def strip_text(path, text):
    comments = find_comments(path, text)
    if not comments:
        return text
    lang = language_of(path)
    pieces = []
    last = 0
    for c in comments:
        pieces.append(text[last : c.start])
        pieces.append(c.replacement if c.replacement else "\x00")
        last = c.end
    pieces.append(text[last:])
    lines = "".join(pieces).split("\n")
    flagged = []
    for line in lines:
        if "\x00" in line:
            joined = re.sub(r"(?<=\S)[ \t]*\x00[ \t]*(?=\S)", " ", line)
            joined = re.sub(r"\x00[ \t]*", "", joined).rstrip()
            flagged.append((joined, line.replace("\x00", "").strip() == ""))
        else:
            flagged.append((line, False))
    had_final_newline = flagged[-1] == ("", False)
    if had_final_newline:
        flagged.pop()
    result = []
    run_blank = 0
    run_removed = False
    for line, removed in flagged:
        if removed:
            run_removed = True
            continue
        if line.strip() == "":
            run_blank += 1
            continue
        blanks = run_blank
        if run_removed:
            previous = result[-1].rstrip() if result else None
            if previous is None:
                blanks = 0
            elif previous.endswith(("{", "(", "[", ":")) or line.lstrip().startswith(("}", ")", "]")):
                blanks = 0
            else:
                cap = 2 if lang == "python" and not line.startswith((" ", "\t")) else 1
                blanks = min(blanks, cap)
        result.extend([""] * blanks)
        result.append(line)
        run_blank = 0
        run_removed = False
    if not run_removed:
        result.extend([""] * run_blank)
    out = "\n".join(result)
    return out + "\n" if had_final_newline and result else out


def tracked_files():
    output = subprocess.run(
        ["git", "ls-files", "-z"], cwd=ROOT, check=True, capture_output=True, text=True
    ).stdout
    return [p for p in output.split("\0") if p and in_scope(p) and (ROOT / p).is_file()]


def run_dart_format(paths):
    if not paths:
        return
    subprocess.run(["dart", "format", *map(str, paths)], cwd=ROOT, check=True, capture_output=True)


def strip_files(paths, write=True):
    changed = []
    removed = {}
    for rel in paths:
        file = ROOT / rel
        text = file.read_text(encoding="utf-8")
        new = strip_text(rel, text)
        if new != text:
            lang = language_of(rel)
            removed[lang] = removed.get(lang, 0) + text.count("\n") - new.count("\n")
            changed.append(rel)
            if write:
                file.write_text(new, encoding="utf-8")
    if write:
        run_dart_format([p for p in changed if p.endswith(".dart")])
    return changed, removed


def python_signature(text):
    tree = ast.parse(text)
    for owner, statement in docstring_nodes(tree):
        if isinstance(owner, ast.Module) and uses_module_doc(tree):
            continue
        owner.body.remove(statement)
        if not owner.body and not isinstance(owner, ast.Module):
            owner.body.append(ast.Pass())
    return ast.dump(tree)


def collapse(text):
    return re.sub(r"\s+", " ", text)


def verify(ref):
    failures = []
    with tempfile.TemporaryDirectory() as tmp:
        before = pathlib.Path(tmp) / "before"
        before.mkdir()
        files = tracked_files()
        for rel in files:
            blob = subprocess.run(
                ["git", "show", f"{ref}:{rel}"], cwd=ROOT, capture_output=True, text=True
            )
            if blob.returncode:
                continue
            target = before / rel
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_text(blob.stdout, encoding="utf-8")
        for rel in files:
            old_file = before / rel
            if not old_file.exists():
                continue
            old = old_file.read_text(encoding="utf-8")
            new = (ROOT / rel).read_text(encoding="utf-8")
            lang = language_of(rel)
            if lang == "python":
                if python_signature(old) != python_signature(new):
                    failures.append(f"{rel}: syntax tree differs")
            elif lang in ("kotlin", "shell", "nix", "hash"):
                if collapse(strip_text(rel, old)) != collapse(new):
                    failures.append(f"{rel}: code differs")
            if find_comments(rel, new):
                failures.append(f"{rel}: comments remain")
        dart = subprocess.run(
            ["dart", "run", "tool/verify_strip.dart", str(before), str(ROOT)],
            cwd=ROOT,
            capture_output=True,
            text=True,
        )
        if dart.returncode:
            failures.extend(dart.stdout.splitlines() + dart.stderr.splitlines())
    return failures


def main(argv):
    parser = argparse.ArgumentParser(
        usage="python3 tool/strip_comments.py (--all | --check [PATH...] | --verify REF | PATH...)",
        description="Remove comments from source files, keeping the functional ones.",
    )
    parser.add_argument("paths", nargs="*")
    parser.add_argument("--all", action="store_true", help="strip every tracked source file")
    parser.add_argument("--check", action="store_true", help="only list files that have comments")
    parser.add_argument("--verify", metavar="REF", help="compare the tree with REF: the code must be unchanged")
    args = parser.parse_args(argv)
    if args.verify:
        failures = verify(args.verify)
        print("\n".join(failures) or "Verified: only comments differ from " + args.verify)
        return 1 if failures else 0
    if not (args.all or args.paths or args.check):
        parser.error("give --all, --check or paths")
    paths = tracked_files() if args.all or not args.paths else [str(pathlib.Path(p)) for p in args.paths]
    changed, removed = strip_files(paths, write=not args.check)
    for lang, count in sorted(removed.items()):
        print(f"{lang}: {count} lines removed")
    print(f"{len(changed)} files {'with comments' if args.check else 'changed'}")
    return 1 if args.check and changed else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
