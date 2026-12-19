#!/usr/bin/env bash
# untracked-tools-audit.sh: list source-like files that git does not know about.
#
# Every file in a repo should be either tracked (a tool, doc or config someone will need
# again) or ignored (output you can regenerate). An untracked, unignored source file is
# unclassified, and is usually a tool nobody committed. This lists them in the main
# worktree and in every linked worktree, including worktrees that live under an ignored
# folder such as .scratch/, where nothing else ever looks.
#
# "Source-like" means a known extension (--ext), a Makefile/Dockerfile/Justfile, or an
# executable file with no extension that starts with #!.
#
# Exit codes: 0 nothing found, 1 findings, 2 usage error. Safe for a hook or cron.
# Read-only. Bash 3.2 compatible.
set -euo pipefail

usage() {
  cat <<'EOF'
usage: untracked-tools-audit.sh [options]
  -C DIR           repository to audit (default: current directory)
  --ext LIST       comma-separated extensions that count as source (replaces the default:
                   py,sh,bash,zsh,js,mjs,cjs,ts,tsx,jsx,md,json,jsonc,yaml,yml,toml,ipynb,
                   swift,go,rs,rb,lua,gd,glsl,wgsl,c,cc,cpp,h,hpp,ps1,sql,html,css,scad)
  --exclude GLOB   skip paths matching GLOB, relative to the worktree (repeatable)
  --ignored        also list source-like files inside ignored folders of each worktree
                   (tools hidden in .scratch/, tmp/ and so on); these count as findings
  --unpushed       also flag worktrees whose HEAD has commits no remote branch has
  --max N          files to print per worktree (default 40, 0 = all)
  -q, --quiet      print only the summary line
  -h, --help       this text
EOF
}

REPO="."
EXTS="py,sh,bash,zsh,js,mjs,cjs,ts,tsx,jsx,md,json,jsonc,yaml,yml,toml,ipynb,swift,go,rs,rb,lua,gd,glsl,wgsl,c,cc,cpp,h,hpp,ps1,sql,html,css,scad"
EXCLUDES=()
IGNORED=0; UNPUSHED=0; MAX=40; QUIET=0
while [ $# -gt 0 ]; do
  case "$1" in
    -C) REPO="${2:?-C needs a directory}"; shift ;;
    --ext) EXTS="${2:?--ext needs a list}"; shift ;;
    --exclude) EXCLUDES+=("${2:?--exclude needs a glob}"); shift ;;
    --ignored) IGNORED=1 ;;
    --unpushed) UNPUSHED=1 ;;
    --max) MAX="${2:?--max needs a number}"; shift ;;
    -q|--quiet) QUIET=1 ;;
    -h|--help) usage; exit 0 ;;
    *) echo "untracked-tools-audit: unknown option: $1" >&2; usage >&2; exit 2 ;;
  esac
  shift
done
case "$MAX" in ''|*[!0-9]*) echo "untracked-tools-audit: --max takes a number" >&2; exit 2 ;; esac

if ! git -C "$REPO" rev-parse --git-dir >/dev/null 2>&1; then
  echo "untracked-tools-audit: not a git repository: $REPO" >&2
  exit 2
fi

shopt -s nocasematch

# Folders that hold installed or generated code, never your tools.
HEAVY_DIRS="node_modules __pycache__ .venv venv site-packages .git .build DerivedData target .next .turbo .cache"

is_source() { # $1 = absolute path
  local base="${1##*/}" ext first
  case "$base" in
    Makefile|GNUmakefile|Dockerfile|*.Dockerfile|Justfile|Procfile) return 0 ;;
    *.*) ext="${base##*.}"; case ",$EXTS," in *",$ext,"*) return 0 ;; esac; return 1 ;;
  esac
  # no extension: an executable script with a shebang
  [ -f "$1" ] && [ -x "$1" ] || return 1
  first=""
  IFS= read -r -n 2 first < "$1" 2>/dev/null || true
  [ "$first" = "#!" ]
}

is_excluded() { # $1 = path relative to the worktree
  local d g
  for d in $HEAVY_DIRS; do
    case "/$1" in */"$d"/*) return 0 ;; esac
  done
  for g in ${EXCLUDES[@]+"${EXCLUDES[@]}"}; do
    # shellcheck disable=SC2053
    [[ "$1" == $g ]] && return 0
  done
  return 1
}

# All worktrees: main first, then linked ones, wherever they live (.scratch/ included).
WTS=()
WT_BRANCH=()
cur=""
while IFS= read -r line; do
  case "$line" in
    "worktree "*) cur="${line#worktree }" ;;
    "branch "*) WTS+=("$cur"); WT_BRANCH+=("${line#branch refs/heads/}"); cur="" ;;
    detached) WTS+=("$cur"); WT_BRANCH+=("(detached)"); cur="" ;;
    bare) cur="" ;;
  esac
done < <(git -C "$REPO" worktree list --porcelain)

HAS_REMOTE=0
[ -n "$(git -C "$REPO" remote 2>/dev/null)" ] && HAS_REMOTE=1

total=0; hit_wts=0; n_wts=0; unpushed_wts=0

i=0
while [ "$i" -lt "${#WTS[@]}" ]; do
  wt="${WTS[$i]}"; branch="${WT_BRANCH[$i]}"; i=$((i + 1))
  [ -d "$wt" ] || continue  # prunable: the directory is gone
  n_wts=$((n_wts + 1))
  found=()

  # 1. untracked and not ignored
  while IFS= read -r -d '' rel; do
    is_excluded "$rel" && continue
    case "$rel" in
      */) found+=("$rel (nested repo, not tracked here)") ;;
      *) if is_source "$wt/$rel"; then found+=("$rel"); fi ;;
    esac
  done < <(git -C "$wt" ls-files --others --exclude-standard -z 2>/dev/null)

  # 2. optionally, source-like files inside ignored paths (other worktrees are skipped:
  #    each one gets its own pass)
  if [ "$IGNORED" = 1 ]; then
    prune=()
    for d in $HEAVY_DIRS; do prune+=(-name "$d" -o); done
    for other in "${WTS[@]}"; do
      [ "$other" = "$wt" ] && continue
      case "$other" in "$wt"/*) prune+=(-path "$other" -o) ;; esac
    done
    prune+=(-false)
    while IFS= read -r -d '' rel; do
      case "$rel" in
        */)
          while IFS= read -r -d '' f; do
            r="${f#"$wt"/}"
            is_excluded "$r" && continue
            if is_source "$f"; then found+=("$r (ignored)"); fi
          done < <(find "$wt/${rel%/}" \( "${prune[@]}" \) -prune -o -type f -print0 2>/dev/null)
          ;;
        *)
          is_excluded "$rel" && continue
          if is_source "$wt/$rel"; then found+=("$rel (ignored)"); fi
          ;;
      esac
    done < <(git -C "$wt" ls-files --others --ignored --exclude-standard --directory -z 2>/dev/null)
  fi

  # 3. optionally, commits that exist only in this worktree
  ahead=""
  if [ "$UNPUSHED" = 1 ] && [ "$HAS_REMOTE" = 1 ]; then
    n=$(git -C "$wt" rev-list --count HEAD --not --remotes 2>/dev/null || echo 0)
    if [ "$n" -gt 0 ]; then ahead="$n unpushed commit(s)"; unpushed_wts=$((unpushed_wts + 1)); fi
  fi

  count=${#found[@]}
  [ "$count" -eq 0 ] && [ -z "$ahead" ] && continue
  total=$((total + count))
  [ "$count" -gt 0 ] && hit_wts=$((hit_wts + 1))
  if [ "$QUIET" = 0 ]; then
    note="$count untracked"
    [ -n "$ahead" ] && note="$note, $ahead"
    echo "== $wt [$branch] ($note)"
    shown=0
    for f in ${found[@]+"${found[@]}"}; do
      if [ "$MAX" -gt 0 ] && [ "$shown" -ge "$MAX" ]; then
        echo "   ... and $((count - shown)) more (--max 0 shows all)"
        break
      fi
      echo "   $f"
      shown=$((shown + 1))
    done
  fi
done

summary="untracked-tools-audit: $total untracked source file(s) in $hit_wts of $n_wts worktree(s)"
if [ "$UNPUSHED" = 1 ]; then
  if [ "$HAS_REMOTE" = 1 ]; then summary="$summary, $unpushed_wts with unpushed commits"
  else summary="$summary (no remote, --unpushed skipped)"; fi
fi
echo "$summary"

if [ "$total" -gt 0 ] || [ "$unpushed_wts" -gt 0 ]; then
  [ "$QUIET" = 0 ] && echo "fix: commit tools on a branch and push, or add outputs to .gitignore" >&2
  exit 1
fi
exit 0
