#!/usr/bin/env bash
root=$(cd "$(git rev-parse --git-common-dir)/.." && pwd)
tools='flutter_tester|flutter_tools|dart (test|run)|GradleDaemon|gradle-launcher|KotlinCompileDaemon|kotlinc|kotlin-compiler'

under_root() {
  case "$1" in "$root" | "$root"/*) return 0 ;; esac
  return 1
}

in_scope() {
  local cwd=$1 args=$2
  under_root "$cwd" || case "$args" in *"$root"/* | *"$root") true ;; *) false ;; esac
}

under_claude() {
  local p=$1
  while [ -n "$p" ] && [ "$p" -gt 1 ]; do
    case "$claudes" in *" $p "*) return 0 ;; esac
    p=${par[$p]}
  done
  return 1
}

list_orphans() {
  claudes=" $(ps -eo pid=,comm= | awk '$2==".claude-unwrapp"||$2=="claude"{printf "%s ", $1}')"
  declare -gA par=()
  while read -r pid ppid; do par[$pid]=$ppid; done < <(ps -eo pid=,ppid=)
  ps -eo pid=,ppid=,etimes=,rss=,args= | grep -v -e grep -e orphans.sh | while read -r pid ppid et rss args; do
    cwd=$(readlink "/proc/$pid/cwd" 2>/dev/null)
    in_scope "$cwd" "$args" || continue
    echo "$args" | grep -qE "$tools|$root/" || continue
    under_claude "$pid" || printf '%s ppid=%s age_min=%d rss_mb=%d %s\n' "$pid" "$ppid" $((et / 60)) $((rss / 1024)) "$(echo "$args" | cut -c1-110)"
  done
}

if [ "${BASH_SOURCE[0]}" = "$0" ]; then
  echo "scope: this repo only ($root and its .claude/worktrees)"
  echo "orphans (no live claude ancestor): PID PPID age_min rss_mb command"
  list_orphans
  echo
  echo "worktrees:"
  git -C "$root" worktree list | grep -F "$root"
  echo
  if command -v podman >/dev/null 2>&1; then
    echo "devstack containers:"
    podman ps -a --filter label=com.docker.compose.project=arr-client-devstack --format '{{.ID}} {{.Names}} {{.Status}}'
    echo "devstack volumes:"
    podman volume ls --filter label=com.docker.compose.project=arr-client-devstack --format '{{.Name}}'
    echo "devstack networks:"
    podman network ls --filter label=com.docker.compose.project=arr-client-devstack --format '{{.Name}}'
  fi
fi
