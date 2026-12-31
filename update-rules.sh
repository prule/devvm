#!/usr/bin/env bash
# Updates the vendored engineering rules (docs/rules/) in every git repo under
# ~/projects/current to the latest commit. Run INSIDE the VM.
#
#   ./update-rules.sh                  update every outdated repo
#   ./update-rules.sh --dry-run        show what would change without modifying repos
#   ./update-rules.sh --filter NAME    only repos whose path matches a pattern
#   ./update-rules.sh --root DIR       somewhere other than ~/projects/current
#   ./update-rules.sh --repo URL       rules repo (default: https://github.com/prule/engineering-rules.git)
#   ./update-rules.sh --branch REF     rules branch (default: main)
#   ./update-rules.sh --push           also push updated repos to origin
#
# Skips repos that are already up to date, have tracked uncommitted changes, or
# are not on their default branch. Individual failures do not stop the run;
# they are listed at the end and the script exits non-zero.
set -uo pipefail

ROOT="$HOME/projects/current"
RULES_REPO="https://github.com/prule/engineering-rules.git"
RULES_BRANCH="main"
DRY=0
PUSH=0
FILTER=""

while [ $# -gt 0 ]; do
  case "$1" in
    --dry-run) DRY=1 ;;
    --push)    PUSH=1 ;;
    --filter)  FILTER="${2:?--filter needs a pattern}"; shift ;;
    --root)    ROOT="${2:?--root needs a directory}"; shift ;;
    --repo)    RULES_REPO="${2:?--repo needs a URL or path}"; shift ;;
    --branch)  RULES_BRANCH="${2:?--branch needs a branch name}"; shift ;;
    -h|--help) sed -n '2,15p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "unknown option: $1" >&2; exit 2 ;;
  esac
  shift
done

[ -d "$ROOT" ] || { echo "root directory not found: $ROOT" >&2; exit 1; }

say()  { printf '%s\n' "$*"; }
step() { printf '  %-32s %s\n' "$1" "$2"; }

latest_sha="$(git ls-remote "$RULES_REPO" "refs/heads/$RULES_BRANCH" 2>/dev/null | awk '{print $1; exit}')"
if [ -z "$latest_sha" ]; then
  echo "could not resolve $RULES_BRANCH from $RULES_REPO" >&2
  exit 1
fi
short_latest="${latest_sha:0:7}"

default_branch_of() {
  local repo="$1" ref
  ref="$(git -C "$repo" symbolic-ref --quiet --short refs/remotes/origin/HEAD 2>/dev/null || true)"
  if [ -n "$ref" ]; then
    printf '%s\n' "${ref#origin/}"
  else
    printf 'main\n'
  fi
}

subtree_split_of() {
  local repo="$1"
  git -C "$repo" log -1 --grep='^git-subtree-dir: docs/rules/\?$' --format='%b' 2>/dev/null \
    | awk '/^git-subtree-split:/ {print $2; exit}'
}

say "==> Engineering rules: $short_latest ($RULES_REPO @ $RULES_BRANCH)"
say "==> Scanning $ROOT"

updated=0
uptodate=0
skipped=0
declare -a notices=()
declare -a failed=()

while IFS= read -r gitdir; do
  repo="$(dirname "$gitdir")"
  [ -d "$repo/docs/rules" ] || continue

  rel="${repo#"$ROOT"/}"
  if [ -n "$FILTER" ]; then
    case "$rel" in *"$FILTER"*) ;; *) continue ;; esac
  fi

  current_split="$(subtree_split_of "$repo")"
  if [ "$current_split" = "$latest_sha" ]; then
    step "$rel" "up to date ($short_latest)"
    uptodate=$((uptodate + 1))
    continue
  fi

  if [ -z "$current_split" ]; then
    step "$rel" "no subtree history — skipped"
    notices+=("$rel (no git-subtree-split for docs/rules; squash-merged?)")
    skipped=$((skipped + 1))
    continue
  fi

  short_current="${current_split:0:7}"
  branch="$(git -C "$repo" branch --show-current 2>/dev/null || true)"
  def_branch="$(default_branch_of "$repo")"

  if [ "$branch" != "$def_branch" ]; then
    label="${branch:-detached HEAD}"
    step "$rel" "on $label (not $def_branch) — skipped ($short_current -> $short_latest)"
    notices+=("$rel (on $label, not $def_branch)")
    skipped=$((skipped + 1))
    continue
  fi

  if [ -n "$(git -C "$repo" status --porcelain --untracked-files=no 2>/dev/null)" ]; then
    step "$rel" "dirty working tree — skipped ($short_current -> $short_latest)"
    notices+=("$rel (uncommitted changes)")
    skipped=$((skipped + 1))
    continue
  fi

  if [ "$DRY" -eq 1 ]; then
    step "$rel" "would update ($short_current -> $short_latest)"
    updated=$((updated + 1))
    continue
  fi

  # Fast-forward from origin first so the subtree merge lands on current main.
  if git -C "$repo" rev-parse --abbrev-ref --symbolic-full-name '@{u}' >/dev/null 2>&1; then
    if ! pull_out="$(git -C "$repo" pull --ff-only --quiet 2>&1)"; then
      step "$rel" "PULL FAILED"
      printf '      %s\n' "$pull_out" >&2
      failed+=("$rel (git pull --ff-only failed)")
      continue
    fi
    # Pulling main may already have brought in the latest rules.
    current_split="$(subtree_split_of "$repo")"
    if [ "$current_split" = "$latest_sha" ]; then
      step "$rel" "up to date after pull ($short_latest)"
      uptodate=$((uptodate + 1))
      continue
    fi
    short_current="${current_split:0:7}"
  fi

  if out="$(cd "$repo" && GIT_MERGE_AUTOEDIT=no git subtree pull --prefix docs/rules "$RULES_REPO" "$RULES_BRANCH" --squash 2>&1)"; then
    if [ "$PUSH" -eq 1 ]; then
      if push_out="$(git -C "$repo" push --quiet 2>&1)"; then
        step "$rel" "updated and pushed ($short_current -> $short_latest)"
        updated=$((updated + 1))
      else
        step "$rel" "updated, PUSH FAILED ($short_current -> $short_latest)"
        printf '      %s\n' "$push_out" >&2
        failed+=("$rel (push failed)")
      fi
    else
      step "$rel" "updated ($short_current -> $short_latest)"
      updated=$((updated + 1))
    fi
  else
    step "$rel" "SUBTREE PULL FAILED ($short_current -> $short_latest)"
    printf '      %s\n' "$out" >&2
    failed+=("$rel (git subtree pull failed)")
  fi
done < <(find "$ROOT" -maxdepth 4 -name .git -type d -prune 2>/dev/null | LC_ALL=C sort)

say ""
if [ "$DRY" -eq 1 ]; then
  say "==> $updated would update, $uptodate up to date, $skipped skipped"
else
  say "==> $updated updated, $uptodate up to date, $skipped skipped, ${#failed[@]} failed"
fi

if [ "${#notices[@]}" -gt 0 ]; then
  for n in "${notices[@]}"; do say "      - $n"; done
fi
if [ "${#failed[@]}" -gt 0 ]; then
  for f in "${failed[@]}"; do say "      ! $f"; done
fi

if [ "$DRY" -eq 0 ] && [ "$PUSH" -eq 0 ] && [ "$updated" -gt 0 ]; then
  say ""
  say "    Changes are committed locally. Push each repo, or re-run with --push."
fi

[ "${#failed[@]}" -eq 0 ]
