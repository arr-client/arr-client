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

load_tree() {
  declare -gA par=() comm=()
  while read -r pid ppid c; do par[$pid]=$ppid; comm[$pid]=$c; done < <(ps -eo pid=,ppid=,comm=)
}

is_claude() {
  case "${comm[$1]}" in claude | .claude-unwrapp) return 0 ;; esac
  return 1
}

find_session_root() {
  local p=$$
  while [ -n "$p" ] && [ "$p" -gt 1 ]; do
    is_claude "$p" && { echo "$p"; return 0; }
    p=${par[$p]}
  done
  return 1
}

has_ancestor() {
  local p=${par[$1]} target=$2
  while [ -n "$p" ] && [ "$p" -gt 1 ]; do
    [ "$p" = "$target" ] && return 0
    p=${par[$p]}
  done
  return 1
}

under_live_claude() {
  local p=$1
  while [ -n "$p" ] && [ "$p" -gt 1 ]; do
    is_claude "$p" && return 0
    p=${par[$p]}
  done
  return 1
}

locked_worktrees() {
  git -C "$root" worktree list --porcelain | awk '/^worktree /{w=substr($0,10)} /^locked/{print w}'
}

describe() {
  local pid=$1 cwd=$2 mark=$3 line
  line=$(ps -o ppid=,etimes=,rss=,args= -p "$pid")
  read -r ppid et rss args <<<"$line"
  printf '%s ppid=%s age_min=%d rss_mb=%d%s cwd=%s %s\n' "$pid" "$ppid" $((et / 60)) $((rss / 1024)) "$mark" "$cwd" "$(echo "$args" | cut -c1-110)"
}

same_group() {
  [ "$1" = "$$" ] && return 0
  [ "$(ps -o pgid= -p "$1" 2>/dev/null | tr -d " ")" = "$(ps -o pgid= -p "$$" | tr -d " ")" ]
}

main() {
  load_tree
  local session=${1:-${ROOT:-}}
  [ -n "$session" ] || session=$(find_session_root)
  echo "scope: this repo only ($root and its .claude/worktrees); session root claude pid: ${session:-none}"
  local locked
  locked=$(locked_worktrees)
  local pid cwd args mark wt
  echo
  echo "descendants of the session root matching this repo's tools (flag STALE-WORKTREE = cwd in an unlocked .claude/worktrees dir):"
  if [ -n "$session" ]; then
    for pid in "${!par[@]}"; do
      [ "$pid" = "$session" ] && continue
      same_group "$pid" && continue
      has_ancestor "$pid" "$session" || continue
      has_ancestor "$$" "$pid" && continue
      args=$(ps -o args= -p "$pid" 2>/dev/null)
      echo "$args" | grep -qE "$tools" || continue
      echo "$args" | grep -q orphans.sh && continue
      cwd=$(readlink "/proc/$pid/cwd" 2>/dev/null)
      mark=""
      case "$cwd" in
        "$root"/.claude/worktrees/*)
          wt=${cwd#"$root"/.claude/worktrees/}
          wt="$root/.claude/worktrees/${wt%%/*}"
          printf '%s\n' "$locked" | grep -qxF "$wt" || mark=" STALE-WORKTREE"
          ;;
      esac
      describe "$pid" "$cwd" "$mark"
    done | sort -n
  fi
  echo
  echo "reparented (no live claude ancestor), any name, cwd or args inside $root:"
  for pid in "${!par[@]}"; do
    [ "$pid" -gt 1 ] || continue
    under_live_claude "$pid" && continue
    args=$(ps -o args= -p "$pid" 2>/dev/null)
    [ -n "$args" ] || continue
    cwd=$(readlink "/proc/$pid/cwd" 2>/dev/null)
    in_scope "$cwd" "$args" || continue
    same_group "$pid" && continue
    has_ancestor "$pid" "$$" && continue
    describe "$pid" "$cwd" " REPARENTED"
  done | sort -n
  echo
  echo "anything else running in this repo directory incl. worktrees (any name; tag shows the tree it is in):"
  for pid in "${!par[@]}"; do
    [ "$pid" -gt 1 ] || continue
    same_group "$pid" && continue
    [ "$pid" = "$session" ] && continue
    has_ancestor "$$" "$pid" && continue
    has_ancestor "$pid" "$$" && continue
    args=$(ps -o args= -p "$pid" 2>/dev/null)
    [ -n "$args" ] || continue
    cwd=$(readlink "/proc/$pid/cwd" 2>/dev/null)
    in_scope "$cwd" "$args" || continue
    if [ -n "$session" ] && has_ancestor "$pid" "$session"; then
      mark=" UNDER-ROOT"
    elif under_live_claude "$pid"; then
      mark=" OTHER-CLAUDE-TREE"
    else
      mark=" REPARENTED"
    fi
    describe "$pid" "$cwd" "$mark"
  done | sort -n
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
}

if [ "${BASH_SOURCE[0]}" = "$0" ]; then
  main "$@"
fi
