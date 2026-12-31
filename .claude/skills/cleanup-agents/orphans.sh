#!/usr/bin/env bash
root=$(cd "$(git rev-parse --git-common-dir)/.." && pwd)
claudes=" $(ps -eo pid=,comm= | awk '$2==".claude-unwrapp"||$2=="claude"{printf "%s ", $1}')"
declare -A par
while read -r pid ppid; do par[$pid]=$ppid; done < <(ps -eo pid=,ppid=)
under_claude() {
  local p=$1
  while [ -n "$p" ] && [ "$p" -gt 1 ]; do
    case "$claudes" in *" $p "*) return 0 ;; esac
    p=${par[$p]}
  done
  return 1
}
echo "orphans (no live claude ancestor): PID PPID age_min rss_mb command"
ps -eo pid=,ppid=,etimes=,rss=,args= \
  | grep -E "flutter_tester|flutter_tools|dart (test|run)|GradleDaemon|gradle-launcher|KotlinCompileDaemon|kotlinc|kotlin-compiler|$root/" \
  | grep -v -e grep -e orphans.sh \
  | while read -r pid ppid et rss args; do
    under_claude "$pid" || printf '%s ppid=%s age_min=%d rss_mb=%d %s\n' "$pid" "$ppid" $((et / 60)) $((rss / 1024)) "$(echo "$args" | cut -c1-110)"
  done
echo
echo "worktrees (main checkout: $root):"
git -C "$root" worktree list
echo
if command -v podman >/dev/null 2>&1; then
  echo "devstack containers:"
  podman ps -a --filter label=com.docker.compose.project=arr-client-devstack --format '{{.ID}} {{.Names}} {{.Status}}'
  echo "devstack volumes:"
  podman volume ls --filter label=com.docker.compose.project=arr-client-devstack --format '{{.Name}}'
  echo "devstack networks:"
  podman network ls --filter label=com.docker.compose.project=arr-client-devstack --format '{{.Name}}'
fi
