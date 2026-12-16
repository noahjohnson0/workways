#!/usr/bin/env bash
# wt-gc.sh: remove throwaway experiment worktrees and exp/* branches.
#
# A worktree is a candidate only if it is marked as an experiment:
#   - detached HEAD (git worktree add --detach), or
#   - on a branch under the experiment prefix (default exp/).
# It is removed only if it is also:
#   - not the main worktree, not locked, no rebase/merge/cherry-pick/bisect in progress
#   - idle for at least --hours (newest of: HEAD/index/reflog mtime, dir mtime, HEAD commit)
#   - not busy: no process has its cwd inside it
#   - clean: no tracked changes and no untracked files (ignored files are deleted with it)
# Commits that no surviving ref reaches (remote branch, tag, local branch outside the
# prefix) are archived first: a tag under exp-archive/ (default) or a verified bundle.
# Then exp/* branches with no worktree, idle for --hours, are archived and deleted.
#
# Dry run by default. Pass --apply to change anything. Bash 3.2 compatible.
set -euo pipefail

usage() {
  cat <<'EOF'
usage: wt-gc.sh [options]
  --apply               remove for real (default: dry run, prints the plan)
  --hours N             minimum idle age in hours (default 24)
  --prefix P            experiment branch prefix (default exp/)
  --archive tag|bundle  how to keep unpushed commits (default tag)
  --bundle-dir DIR      where bundles go (default <git-common-dir>/wt-gc-bundles)
  --no-branches         only worktrees; leave branches without a worktree alone
  -C DIR                repository to clean (default: current directory)
  -h, --help            this text
EOF
}

APPLY=0; HOURS=24; PREFIX="exp/"; ARCHIVE=tag; BUNDLE_DIR=""; BRANCHES=1; REPO="."
while [ $# -gt 0 ]; do
  case "$1" in
    --apply) APPLY=1 ;;
    --hours) HOURS="$2"; shift ;;
    --prefix) PREFIX="$2"; shift ;;
    --archive) ARCHIVE="$2"; shift ;;
    --bundle-dir) BUNDLE_DIR="$2"; shift ;;
    --no-branches) BRANCHES=0 ;;
    -C) REPO="$2"; shift ;;
    -h|--help) usage; exit 0 ;;
    *) echo "wt-gc: unknown argument: $1" >&2; usage >&2; exit 2 ;;
  esac
  shift
done
case "$HOURS" in ''|*[!0-9]*) echo "wt-gc: --hours must be a whole number" >&2; exit 2 ;; esac
case "$ARCHIVE" in tag|bundle) ;; *) echo "wt-gc: --archive must be tag or bundle" >&2; exit 2 ;; esac
case "$PREFIX" in */) ;; *) PREFIX="$PREFIX/" ;; esac

# git status must not refresh the index: that write would reset the idle clock.
export GIT_OPTIONAL_LOCKS=0

COMMON=$(cd "$REPO" && cd "$(git rev-parse --git-common-dir)" && pwd -P)
MAIN=$(git -C "$REPO" worktree list --porcelain | sed -n '1s/^worktree //p')
g() { git -C "$MAIN" "$@"; }
[ -n "$BUNDLE_DIR" ] || BUNDLE_DIR="$COMMON/wt-gc-bundles"

NOW=$(date +%s)
CUTOFF=$((NOW - HOURS * 3600))
if [ $APPLY -eq 1 ]; then DO=""; else DO="would "; fi

TMP=$(mktemp -d "${TMPDIR:-/tmp}/wt-gc.XXXXXX")
trap 'rm -rf "$TMP"' EXIT

if stat -c %Y / >/dev/null 2>&1; then
  mtime() { stat -c %Y "$1" 2>/dev/null || echo 0; }
else
  mtime() { stat -f %m "$1" 2>/dev/null || echo 0; }
fi

# Refs that survive a gc run. A commit reachable from one of these is not lost.
g for-each-ref --format='%(refname)' refs/remotes refs/tags refs/heads \
  | grep -v "^refs/heads/${PREFIX}" | sed 's/^/^/' > "$TMP/keep" || true

# Process working directories, for the busy check.
BUSY_OK=1
if [ -d /proc/self ] && [ -e /proc/self/cwd ]; then
  for p in /proc/[0-9]*; do readlink "$p/cwd" 2>/dev/null || true; done > "$TMP/cwds"
elif command -v lsof >/dev/null 2>&1; then
  lsof -n -d cwd -Fn 2>/dev/null | sed -n 's/^n//p' > "$TMP/cwds" || true
else
  BUSY_OK=0; : > "$TMP/cwds"
  echo "wt-gc: no /proc and no lsof; cannot tell busy worktrees, removing none" >&2
fi

is_busy() { # $1 = physical path
  [ $BUSY_OK -eq 1 ] || return 0
  awk -v d="$1" '$0 == d || index($0, d "/") == 1 { found = 1; exit } END { exit !found }' "$TMP/cwds"
}

N_RM=0; N_KEEP=0; N_BR=0
: > "$TMP/archived"  # archive() runs in $(...), so it counts in a file

# archive LABEL COMMIT: keep commits no surviving ref reaches. Prints a note.
archive() {
  label=$1; commit=$2
  n=$( { echo "$commit"; cat "$TMP/keep"; } | g rev-list --stdin --count )
  if [ "$n" -eq 0 ]; then echo "pushed"; return 0; fi
  short=$(g rev-parse --short "$commit")
  safe=$(printf '%s' "$label" | tr -c 'A-Za-z0-9._/-' '-')
  if [ "$ARCHIVE" = tag ]; then
    tag="exp-archive/${safe}-${short}"
    if [ $APPLY -eq 1 ]; then
      g tag -f "$tag" "$commit" >/dev/null
      echo "^refs/tags/$tag" >> "$TMP/keep"
    fi
    echo "$commit" >> "$TMP/archived"
    echo "$n unpushed commit(s), ${DO}tag $tag"
  else
    file="$BUNDLE_DIR/$(printf '%s' "$safe" | sed 's#/#__#g')-${short}.bundle"
    if [ $APPLY -eq 1 ]; then
      mkdir -p "$BUNDLE_DIR"
      tmpref="refs/wt-gc/tmp-$$"
      g update-ref "$tmpref" "$commit"
      { echo "$tmpref"; cat "$TMP/keep"; } | g bundle create -q "$file" --stdin
      g update-ref -d "$tmpref"
      g bundle verify -q "$file" >/dev/null 2>&1 || { echo "bundle verify failed: $file" >&2; return 1; }
    fi
    echo "$commit" >> "$TMP/archived"
    echo "$n unpushed commit(s), ${DO}bundle $file"
  fi
}

say() { printf '%-7s %s  (%s)\n' "$1" "$2" "$3"; }
keep() { N_KEEP=$((N_KEEP + 1)); say keep "$1" "$2"; }

# Stale entries whose directory is gone.
if [ $APPLY -eq 1 ]; then g worktree prune; else g worktree prune -n -v 2>&1 | sed 's/^/prune   /'; fi

# Parse the worktree list into one tab-separated line per worktree. Empty fields are
# "-": read with IFS=tab collapses adjacent tabs.
g worktree list --porcelain | awk '
  /^worktree / { if (p) print p "\t" h "\t" b "\t" l "\t" pr; p = substr($0, 10); h = b = l = pr = "-"; next }
  /^HEAD /     { h = $2 }
  /^branch /   { b = substr($0, 8) }
  /^detached/  { b = "(detached)" }
  /^locked/    { l = 1 }
  /^prunable/  { pr = 1 }
  /^bare/      { b = "(bare)" }
  END { if (p) print p "\t" h "\t" b "\t" l "\t" pr }
' > "$TMP/wts"

# Branches still checked out somewhere (not counting entries about to be pruned).
awk -F'\t' '$5 == "-" && $3 ~ /^refs\/heads\// { sub(/^refs\/heads\//, "", $3); print $3 }' "$TMP/wts" > "$TMP/checked_out"

while IFS="$(printf '\t')" read -r path head ref locked prunable; do
  [ "$path" = "$MAIN" ] && continue
  [ "$prunable" = "-" ] || continue
  branch=""
  case "$ref" in
    "(detached)") label="detached/$(basename "$path")" ;;
    refs/heads/${PREFIX}*) branch=${ref#refs/heads/}; label=${branch#"$PREFIX"} ;;
    "(bare)") continue ;;
    *) keep "$path" "branch ${ref#refs/heads/} is not an experiment"; continue ;;
  esac
  [ "$locked" = "-" ] || { keep "$path" "locked"; continue; }

  admin=$(git -C "$path" rev-parse --absolute-git-dir 2>/dev/null) || { keep "$path" "not readable"; continue; }
  busyop=""
  for f in rebase-merge rebase-apply MERGE_HEAD CHERRY_PICK_HEAD REVERT_HEAD BISECT_LOG; do
    [ -e "$admin/$f" ] && busyop=$f
  done
  [ -n "$busyop" ] && { keep "$path" "operation in progress: $busyop"; continue; }

  newest=$(g log -1 --format=%ct "$head" 2>/dev/null || echo 0)
  for f in "$admin/HEAD" "$admin/index" "$admin/logs/HEAD" "$path"; do
    t=$(mtime "$f"); [ "$t" -gt "$newest" ] && newest=$t
  done
  age_h=$(( (NOW - newest) / 3600 ))
  [ "$newest" -gt "$CUTOFF" ] && { keep "$path" "idle ${age_h}h < ${HOURS}h"; continue; }

  real=$(cd "$path" && pwd -P)
  is_busy "$real" && { keep "$path" "busy: a process has its cwd inside"; continue; }

  git -C "$path" status --porcelain --untracked-files=normal > "$TMP/status" 2>/dev/null \
    || { keep "$path" "git status failed"; continue; }
  [ -s "$TMP/status" ] && { keep "$path" "dirty: uncommitted or untracked files"; continue; }

  note=$(archive "$label" "$head") || { keep "$path" "archive failed"; continue; }
  if [ $APPLY -eq 1 ]; then
    if ! g worktree remove "$path" 2>"$TMP/err"; then
      keep "$path" "git worktree remove refused: $(head -1 "$TMP/err")"; continue
    fi
  fi
  N_RM=$((N_RM + 1))
  say "${DO:+would-}rm" "$path" "idle ${age_h}h, ${branch:-detached}, $note"
  if [ -n "$branch" ]; then
    if [ $APPLY -eq 1 ]; then g branch -D -q "$branch"; fi
    N_BR=$((N_BR + 1))
    say "${DO:+would-}del" "branch $branch" "its worktree was removed"
  fi
done < "$TMP/wts"

# Experiment branches with no worktree.
if [ $BRANCHES -eq 1 ]; then
  g for-each-ref --format='%(refname:short)	%(objectname)	%(committerdate:unix)' \
    "refs/heads/${PREFIX%/}" > "$TMP/branches"
  while IFS="$(printf '\t')" read -r branch sha ct; do
      grep -qxF "$branch" "$TMP/checked_out" && continue
      newest=$ct
      t=$(mtime "$COMMON/logs/refs/heads/$branch"); [ "$t" -gt "$newest" ] && newest=$t
      age_h=$(( (NOW - newest) / 3600 ))
      if [ "$newest" -gt "$CUTOFF" ]; then say keep "branch $branch" "idle ${age_h}h < ${HOURS}h"; continue; fi
      note=$(archive "${branch#"$PREFIX"}" "$sha") || { say keep "branch $branch" "archive failed"; continue; }
      if [ $APPLY -eq 1 ]; then g branch -D -q "$branch"; fi
      N_BR=$((N_BR + 1))
      say "${DO:+would-}del" "branch $branch" "idle ${age_h}h, $note"
  done < "$TMP/branches"
fi

N_ARCH=$(wc -l < "$TMP/archived" | tr -d ' ')
echo "wt-gc: ${DO}remove $N_RM worktree(s) and $N_BR branch(es), ${DO}archive $N_ARCH tip(s), kept $N_KEEP worktree(s)${DO:+. Dry run: pass --apply}"
