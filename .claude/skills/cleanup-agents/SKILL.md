---
name: cleanup-agents
description: Clean up after builder, QA and devops agents: orphaned flutter_tester, dart and flutter test processes, gradle and kotlin daemons, tool/devstack podman containers, finished worktrees and merged local branches. Use after an agent returns, after a PR merges, or when the host load is high.
---

# Clean up after agents

Agents run as children of the orchestrator's `claude` process. When an agent returns without stopping what it started, the leftovers are re-parented to PID 1 (or to a user systemd manager) and keep running: `flutter_tester` and `dart`/`flutter test` processes, Gradle and Kotlin compile daemons, `kotlinc`, podman containers from `tool/devstack`. Worktrees under `.claude/worktrees` pile up the same way.

Run these steps in order. Always start from the main checkout: `cd "$(git -C "$(git rev-parse --git-common-dir)/.." rev-parse --show-toplevel)"`. Kill by PID, never with a blanket `pkill`. List first, then act.

## 1. See the load

```bash
uptime; free -g | sed -n 2p
ps -eo pid,ppid,pcpu,rss,etimes,args --sort=-pcpu | head -25 | cut -c1-200
```

## 2. Find leftovers

Scope: this repo only, and this session only. Other projects and other claude sessions run on the same machine; their processes must never be listed, killed or touched. If a PID is not in the list, do not kill it.

Run `.claude/skills/cleanup-agents/orphans.sh` (it only lists; pass a claude PID or set `ROOT` to override the session root). It finds the session root by walking up from its own PID to the nearest `claude` process, builds that root's descendant set, and prints three sections with PID, PPID, age in minutes, RSS in MB, cwd and arguments:

1. Descendants of the session root that match this repo's tools (flutter_tester, dart and flutter test, Gradle and Kotlin daemons, kotlinc). The root itself and the shell running the script are never listed. A line flagged `STALE-WORKTREE` has its cwd in a `.claude/worktrees` directory that is not locked, so its agent is no longer running: those are the leftovers of finished agents. Lines without the flag may belong to a running agent: leave them.
2. Reparented: no live `claude` ancestor (whatever the PPID is, and whatever the process is called), and cwd or command line inside this repo root or its worktrees. Anything outside the repo root, such as another project, is never listed.
3. Anything else running in this repo directory: every process, whatever its name, whose cwd or command line is inside the repo root or any `.claude/worktrees/*` dir, tagged `UNDER-ROOT`, `OTHER-CLAUDE-TREE` or `REPARENTED`. The script, the session root and kernel threads are left out. Anything in this list is only information: deciding what to kill stays a manual step, and never kill the owner's own processes (editors, emulators, their own `flutter run` or `adb`).

Then it lists the worktrees and the `tool/devstack` podman containers, volumes and networks.

Anything outside the root's tree and outside this repo is out of scope. Anything the owner started outside the tree is not an agent's: leave it. That means editors, emulators, the owner's own `flutter run` and `adb`, and a Gradle daemon the owner's IDE or terminal uses.

## 3. Kill orphans

Only the ones step 2 listed (STALE-WORKTREE or reparented), and only agent leftovers: `flutter_tester`, `dart`/`flutter test` runs, Gradle and Kotlin daemons and `kotlinc` started from a `.claude/worktrees/...` path or by an agent.

```bash
kill <pid> ...            # SIGTERM, children first
sleep 3                   # separate call: never chain sleep with other commands in the foreground
kill -9 <pid> ...         # only for those still alive
```

Find children with `pgrep -P <pid>`. A `flutter_tester` is always an agent's when it has no live `claude` ancestor and no `flutter run` of the owner's above it.

## 4. Remove devstack leftovers

Only containers, volumes and networks that `tool/devstack` created: its compose project is `arr-client-devstack`, so they carry the label `com.docker.compose.project=arr-client-devstack` and names that start with `arr-client-devstack`. Step 2 lists exactly those. Remove them only when no live `claude` descendant uses them (no running agent has a devstack up or `tool/devstack` in its command line).

```bash
podman rm -f <container id> ...
podman volume rm <name> ...
podman network rm <name> ...
```

Never remove anything else, and never `podman system prune`.

## 5. Remove finished worktrees

For each directory in `.claude/worktrees` of a finished QA review or a merged builder PR:

1. Skip it when a process has its cwd there: `for p in /proc/[0-9]*; do readlink $p/cwd; done | grep <abs path>`.
2. Skip it when `git -C <dir> status --porcelain` shows anything.
3. Skip worktrees of open PRs (`gh pr list --state open --json headRefName`), locked ones (an agent is alive), and any branch with no PR whose work is unpushed.
4. `git worktree remove <dir>`, then `git worktree prune`. Use `--force` only when the tree is clean (step 2 passed) and removal still refuses.
5. Delete the local branch only when its PR is merged: `gh pr list --state all --head <branch> --json number,state`, then `git branch -D <branch>`. Delete leftover `qa-*` branches.

Never use `git reset --hard`, force push or change git config.

## 6. Confirm

```bash
uptime; free -g | sed -n 2p; git worktree list | wc -l
```

Report what was killed (PID, what it was, age, memory) and what was removed. Never touch the owner's own processes or the main checkout.

## When to run

- Every time an agent returns, before starting its replacement.
- After every merge.
- When the owner reports high CPU or memory.

## Briefing agents so they leave nothing behind

Add to every builder, QA and devops brief: put a hard `timeout` on long tests; leave no stray `flutter_tester` or test process; before returning, list and stop your own background processes by PID (including Gradle and Kotlin daemons you started and the `tool/devstack` containers, volumes and networks you created) and remove your own scratch worktrees; report anything you could not stop.
