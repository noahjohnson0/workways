#!/usr/bin/env bash
# Exercise templates/worktree-hygiene/scripts/wt-gc.sh on throwaway repos with one
# worktree per case: busy, dirty, untracked, detached, exp pushed/unpushed, normal,
# fresh, locked, mid-rebase, missing dir, ignored-only, plus exp branches with no
# worktree. Checks the dry run changes nothing, --apply removes exactly the right
# set and archives unpushed commits (tag mode and bundle mode), and a rerun is a no-op.
set -eu   # no pipefail: `git ... | grep -q` would fail on SIGPIPE when grep exits early

GC="$(cd "$(dirname "$0")/.." && pwd)/templates/worktree-hygiene/scripts/wt-gc.sh"
T=$(mktemp -d "${TMPDIR:-/tmp}/wt-gc-test.XXXXXX")
PIDS=""
cleanup() { for p in $PIDS; do kill "$p" 2>/dev/null || true; wait "$p" 2>/dev/null || true; done; [ -n "${KEEP_T:-}" ] || rm -rf "$T"; }
trap cleanup EXIT

NOW=$(date +%s); OLD=$((NOW - 3 * 86400))
OLD_T=$(date -r "$OLD" +%Y%m%d%H%M 2>/dev/null || date -d "@$OLD" +%Y%m%d%H%M)
export GIT_AUTHOR_DATE="$OLD +0000" GIT_COMMITTER_DATE="$OLD +0000"
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@example.com GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@example.com
export GIT_CONFIG_NOSYSTEM=1 HOME="$T"   # no user hooks or config

FAIL=0
ok()   { echo "  ok    $*"; }
bad()  { echo "  FAIL  $*"; FAIL=1; }
has_wt()  { git -C "$R" worktree list --porcelain | grep -qx "worktree $(cd "$1" 2>/dev/null && pwd -P || echo "$1")"; }
has_br()  { git -C "$R" show-ref -q --verify "refs/heads/$1"; }
expect_wt()    { if has_wt "$R-worktrees/$1"; then ok "kept worktree $1"; else bad "worktree $1 should be kept"; fi; }
expect_no_wt() { if [ ! -e "$R-worktrees/$1" ] && ! git -C "$R" worktree list | grep -q -- "-worktrees/$1 "; then ok "removed worktree $1"; else bad "worktree $1 should be gone"; fi; }
expect_br()    { if has_br "$1"; then ok "kept branch $1"; else bad "branch $1 should be kept"; fi; }
expect_no_br() { if ! has_br "$1"; then ok "deleted branch $1"; else bad "branch $1 should be gone"; fi; }

commit_in() { echo "$2" > "$1/$2.txt"; git -C "$1" add "$2.txt"; git -C "$1" commit -qm "$2"; }
backdate() { # worktree dir: make it look idle for 3 days
  local admin; admin=$(git -C "$1" rev-parse --absolute-git-dir)
  for f in "$admin/HEAD" "$admin/index" "$admin/logs/HEAD"; do [ -e "$f" ] && touch -t "$OLD_T" "$f"; done
  touch -t "$OLD_T" "$1"
}

setup() { # $1 = dir. Builds the repo, sets R.
  R="$1/repo"
  git init -q --bare -b main "$1/remote.git"
  git init -q -b main "$R"
  printf '.scratch/\nbuild/\n' > "$R/.gitignore"
  git -C "$R" add .gitignore; git -C "$R" commit -qm init
  git -C "$R" remote add origin "$1/remote.git"; git -C "$R" push -q -u origin main
  W="$R-worktrees"; mkdir -p "$W"
  add() { git -C "$R" worktree add -q "$@"; }

  add -b exp/claude/busy "$W/busy" main
  add --detach "$W/dirty" main;        echo change >> "$W/dirty/.gitignore"
  add --detach "$W/untracked" main;    echo new > "$W/untracked/notes.txt"
  add --detach "$W/detached" main;     commit_in "$W/detached" det1
  add -b exp/codex/pushed "$W/pushed" main;     commit_in "$W/pushed" p1
  git -C "$W/pushed" push -q origin exp/codex/pushed
  add -b exp/codex/unpushed "$W/unpushed" main; commit_in "$W/unpushed" u1
  add -b feature/real "$W/normal" main;         commit_in "$W/normal" real1
  add -b exp/claude/locked "$W/locked" main;    git -C "$R" worktree lock "$W/locked"
  add --detach "$W/rebasing" main;     mkdir "$(git -C "$W/rebasing" rev-parse --absolute-git-dir)/rebase-merge"
  add --detach "$W/gone" main;         rm -rf "$W/gone"
  add --detach "$W/ignored" main;      mkdir "$W/ignored/build"; echo x > "$W/ignored/build/out.o"
  for w in busy dirty untracked detached pushed unpushed normal locked rebasing ignored; do backdate "$W/$w"; done
  add --detach "$W/fresh" main        # not backdated: idle 0h

  git -C "$R" branch exp/claude/orphan main
  git -C "$R" branch exp/claude/young main
  # an unpushed commit on the orphan branch, made without a worktree
  local tree c; tree=$(git -C "$R" write-tree); c=$(git -C "$R" commit-tree "$tree" -p main -m orphan1)
  git -C "$R" update-ref refs/heads/exp/claude/orphan "$c"
  touch -t "$OLD_T" "$R/.git/logs/refs/heads/exp/claude/orphan"
  # young: commit date is old, but its reflog was just written, so it is not idle

  (cd "$W/busy" && exec sleep 600) & PIDS="$PIDS $!"
  sleep 1
}

state() { { git -C "$R" worktree list --porcelain; git -C "$R" show-ref; } | sort; }

echo "== tag mode"
setup "$T/a"
before=$(state)
out=$(bash "$GC" -C "$R")
echo "$out" | sed 's/^/    /'
if [ "$before" = "$(state)" ]; then ok "dry run changed nothing"; else bad "dry run changed refs or worktrees"; fi
echo "$out" | grep -q "would-rm .*-worktrees/detached " && ok "dry run plans detached" || bad "dry run plan missing detached"

out=$(bash "$GC" -C "$R" --apply)
echo "$out" | sed 's/^/    /'
for w in busy dirty untracked normal locked rebasing fresh; do expect_wt "$w"; done
for w in detached pushed unpushed ignored gone; do expect_no_wt "$w"; done
for b in exp/claude/busy exp/claude/locked exp/claude/young feature/real; do expect_br "$b"; done
for b in exp/codex/pushed exp/codex/unpushed exp/claude/orphan; do expect_no_br "$b"; done
tags=$(git -C "$R" tag -l 'exp-archive/*')
for t in detached/detached codex/unpushed claude/orphan; do
  if echo "$tags" | grep -q "^exp-archive/$t-"; then ok "archived $t"; else bad "no archive tag for $t"; fi
done
if echo "$tags" | grep -q "/pushed-"; then bad "pushed branch was tagged"; else ok "pushed branch not tagged"; fi
for m in det1 u1 orphan1; do
  if git -C "$R" log --format=%s --tags | grep -qx "$m"; then ok "commit $m reachable from a tag"; else bad "commit $m lost"; fi
done
out=$(bash "$GC" -C "$R" --apply)
echo "$out" | grep -q "remove 0 worktree(s) and 0 branch(es)" && ok "rerun is a no-op" || bad "rerun did something: $(echo "$out" | tail -1)"

echo "== bundle mode"
setup "$T/b"
bash "$GC" -C "$R" --apply --archive bundle >/dev/null
n=$(ls "$R/.git/wt-gc-bundles"/*.bundle 2>/dev/null | wc -l | tr -d ' ')
[ "$n" = 3 ] && ok "3 bundles written" || bad "expected 3 bundles, got $n"
if [ -z "$(git -C "$R" tag -l 'exp-archive/*')" ]; then ok "no tags in bundle mode"; else bad "tags created in bundle mode"; fi
git clone -q "$T/b/remote.git" "$T/b/restore"
for f in "$R/.git/wt-gc-bundles"/*.bundle; do
  git -C "$T/b/restore" bundle verify -q "$f" >/dev/null 2>&1 || bad "bundle does not verify: $f"
  git -C "$T/b/restore" fetch -q "$f" "refs/wt-gc/*:refs/restored/$(basename "$f" .bundle)/*"
done
for m in det1 u1 orphan1; do
  if git -C "$T/b/restore" log --format=%s --glob='refs/restored/*' | grep -qx "$m"; then ok "commit $m restored from bundle"; else bad "commit $m not in any bundle"; fi
done

echo
if [ $FAIL -eq 0 ]; then echo "PASS"; else echo "FAILED"; exit 1; fi
