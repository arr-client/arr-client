import json
import os
import re
import subprocess
import sys

CONTEXT = "ci-tree-verified"
CREATOR = "github-actions[bot]"
QUEUE_REF = re.compile(r"^refs/heads/gh-readonly-queue/[^/]+/pr-([0-9]+)-[0-9a-f]{40}$")
TREE = re.compile(r"^[0-9a-f]{40}$")


def queue_pr(ref):
    found = QUEUE_REF.match(ref or "")
    return int(found.group(1)) if found else None


def describe(tree):
    return f"tree {tree}"


def verified(statuses, tree):
    if not TREE.match(tree or ""):
        return False
    return any(
        status.get("context") == CONTEXT
        and status.get("state") == "success"
        and status.get("description") == describe(tree)
        and (status.get("creator") or {}).get("login") == CREATOR
        for status in statuses
    )


def run(args, **kwargs):
    return subprocess.run(args, check=True, capture_output=True, text=True, timeout=60, **kwargs).stdout


def tree_of_head():
    return run(["git", "rev-parse", "HEAD^{tree}"]).strip()


def gh_json(path):
    return json.loads(run(["gh", "api", "--paginate", "--slurp", path]))


def verify(env, tree_of=tree_of_head, get=gh_json):
    try:
        if env.get("GITHUB_EVENT_NAME") != "merge_group":
            return False
        number = queue_pr(env.get("GITHUB_REF"))
        if number is None:
            return False
        repo = env.get("GITHUB_REPOSITORY")
        if not repo:
            return False
        head = get(f"repos/{repo}/pulls/{number}")
        head = head[0] if isinstance(head, list) else head
        sha = head["head"]["sha"]
        pages = get(f"repos/{repo}/commits/{sha}/statuses?per_page=100")
        statuses = [status for page in pages for status in (page if isinstance(page, list) else [page])]
        return verified(statuses, tree_of())
    except Exception as error:
        print(f"Not verified: {error}", file=sys.stderr)
        return False


def attest(env, tree_of=tree_of_head, post=None):
    tree = tree_of()
    if not TREE.match(tree):
        raise ValueError(f"not a tree hash: {tree!r}")
    repo = env["GITHUB_REPOSITORY"]
    sha = env["HEAD_SHA"]
    if not re.match(r"^[0-9a-f]{40}$", sha):
        raise ValueError(f"not a commit: {sha!r}")
    args = [
        "gh", "api", "--method", "POST", f"repos/{repo}/statuses/{sha}",
        "-f", "state=success", "-f", f"context={CONTEXT}", "-f", f"description={describe(tree)}",
    ]
    (post or run)(args)
    print(f"Attested {describe(tree)} on {sha}")


def main(argv, env=os.environ):
    if argv == ["verify"]:
        print("match" if verify(env) else "no match")
        return 0
    if argv == ["attest"]:
        attest(env)
        return 0
    print("usage: tree_attest.py attest|verify", file=sys.stderr)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
