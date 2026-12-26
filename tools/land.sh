#!/usr/bin/env bash
# Land the working-tree content of exactly the listed paths as one commit on origin's tip,
# through a private index, then bring the shared checkout's ref, index and files level.
# Usage: bash tools/land.sh [--dry-run] --msg-file <file> --state "<PROJECT_STATE line>" [--verified "<run and result>"] <path>...
# Does not run verify_all or take heavy.lock: verification is a separate, queued step.
set -uo pipefail
B=${LAND_BRANCH:-ux/onboarding-overhaul}; R=${LAND_REMOTE:-origin}   # overridable for tools/test_land.sh only
die() { echo "LAND REFUSED: $*" >&2; exit 1; }
DRY=0; MSG=; STATE=; VER=; P=()
while [ $# -gt 0 ]; do
  case $1 in
    --dry-run) DRY=1; shift ;;
    --msg-file) MSG=${2:-}; shift 2 || die "--msg-file needs a file" ;;
    --state) STATE=${2:-}; shift 2 || die "--state needs a line" ;;
    --verified) VER=${2:-}; shift 2 || die "--verified needs text" ;;
    --) shift; P+=("$@"); break ;;
    -*) die "unknown option $1" ;;
    *) P+=("$1"); shift ;;
  esac
done
cd "$(git rev-parse --show-toplevel)" || die "not in a git checkout"

# a. refusals
[ ${#P[@]} -gt 0 ] || die "no paths listed"
[ "$(git symbolic-ref -q HEAD)" = "refs/heads/$B" ] || die "checkout is not on $B"
NEEDV=0; shopt -s nocasematch   # the checkout has core.ignorecase=true
for p in "${P[@]}"; do
  case $p in places/AsurasPath.rbxlx|outputs/AsurasPath.rbxlx) die "$p is a protected baseline place" ;; esac
  case ${p##*/} in .env|.env.*|*credentials*|*.pem|auth.json) die "$p looks like a secret" ;; esac
  case $p in src/*|assets/*|default.project.json) NEEDV=1 ;; esac
done
shopt -u nocasematch
git diff --quiet HEAD -- places/AsurasPath.rbxlx outputs/AsurasPath.rbxlx || die "a baseline place differs from HEAD in the working tree"
[ -n "$MSG" ] && [ -s "$MSG" ] || die "message file missing or empty: ${MSG:-none}"
! grep -qiE '^[[:space:]]*co-authored-by:|generated with \[?claude' "$MSG" || die "message file has an attribution line"
[ -n "$STATE" ] || die "--state line is required"
[ "$(printf '%s' "$STATE" | wc -w)" -le 60 ] || die "--state line is over 60 words"
[ ! -e "$(git rev-parse --git-path index.lock)" ] || die ".git/index.lock exists (check for a running git first)"
if [ $NEEDV = 1 ] && [ -z "$VER" ]; then
  echo "LAND REFUSED: src/, assets/ or default.project.json listed without --verified. Run, under heavy.lock through the lane helpers:" >&2
  echo "  ASURA_BUILD_OUTPUT=work/verify.rbxlx bash tools/verify_all.sh" >&2
  exit 1
fi

# b. origin tip and the local ref
git fetch -q "$R" || die "git fetch $R failed"
H0=$(git rev-parse "refs/remotes/$R/$B") || die "no $R/$B"
L=$(git rev-parse "refs/heads/$B")
if [ "$L" != "$H0" ]; then
  git merge-base --is-ancestor "$L" "$H0" || die "local $B ($L) is ahead of or diverged from $R ($H0)"
  echo "local $B is behind $R ($L -> $H0); catching up after the push"
fi

# c. a path (or a folder on it) spelled in another case than origin's would add a second entry
LS=$(git -c core.quotePath=false ls-tree -r -t --name-only "$H0")
for p in "${P[@]}"; do
  q=$p
  while :; do
    c=$(printf '%s\n' "$LS" | grep -ixF -- "$q" | head -1)
    [ -z "$c" ] || [ "$c" = "$q" ] || die "$p does not match the case of $c on $R"
    [ "$q" = "${q%/*}" ] && break; q=${q%/*}
  done
done
# a listed path that origin changed since the local ref needs a hand merge
for p in "${P[@]}"; do
  [ "$p" = PROJECT_STATE.md ] && continue
  [ "$(git rev-parse -q --verify "$L:$p")" = "$(git rev-parse -q --verify "$H0:$p")" ] || die "$p changed on $R since $L: merge by hand"
done

# d. build the commit in a private index
T=$(mktemp -d) || die "mktemp failed"; command -v cygpath >/dev/null && T=$(cygpath -m "$T")
trap 'rm -rf "$T"' EXIT
export GIT_INDEX_FILE=$T/idx
git read-tree "$H0" || die "read-tree failed"
for p in "${P[@]}"; do
  [ "$p" = PROJECT_STATE.md ] && continue
  if [ -e "$p" ]; then
    [ -f "$p" ] || die "$p is not a file"
    m=$(git ls-tree "$H0" -- "$p" | cut -d' ' -f1); [ -n "$m" ] || m=100644
    h=$(git hash-object -w -- "$p") || die "hash-object $p failed"
    git update-index --add --cacheinfo "$m,$h,$p" || die "update-index $p failed"
  else
    git update-index --force-remove -- "$p" || die "remove $p failed"
  fi
done
{ printf '%s\n' "$STATE"; git show "$H0:PROJECT_STATE.md"; } > "$T/ps.md" || die "cannot read $H0:PROJECT_STATE.md"
h=$(git hash-object -w --no-filters "$T/ps.md") && git update-index --add --cacheinfo "100644,$h,PROJECT_STATE.md" || die "PROJECT_STATE.md build failed"
cp "$MSG" "$T/msg"; [ -n "$VER" ] && printf '\n%s\n' "$VER" >> "$T/msg"
TREE=$(git write-tree) || die "write-tree failed"
NEW=$(git commit-tree "$TREE" -p "$H0" -F "$T/msg") || die "commit-tree failed"
unset GIT_INDEX_FILE
echo "NEW=$NEW on H0=$H0"; git diff --stat "$H0" "$NEW"

# a move posed from Mixamo or its joint table (tools/qa/local_only.toml) never goes to GitHub, by name or by content
PYTHONUTF8=1 python tools/qa/local_files.py commit "$NEW" "$H0" || die "a file that has to stay on this PC is in this landing"

# e.
[ $DRY = 1 ] && { echo "DRY RUN: nothing pushed, refs and files untouched"; exit 0; }

# f. Obsidian sync (warning only)
for p in "${P[@]}" PROJECT_STATE.md; do
  [ -f tools/obsidian_sync.py ] || { echo "WARNING: tools/obsidian_sync.py missing, Obsidian not synced"; break; }
  case ${p##*.} in md|markdown|txt|luau|lua|py|json|toml|yaml|yml|sh|command|ps1|cmd|bat|csv|patch) ;; *) continue ;; esac
  if [ -e "$p" ]; then a=--path; else a=--delete; fi
  PYTHONUTF8=1 python tools/obsidian_sync.py $a "$p" --quiet || echo "WARNING: obsidian_sync failed for $p"
done

# g. push, then bring the shared checkout level
git push -q "$R" "$NEW:refs/heads/$B" || die "push rejected; nothing else changed (refetch and rerun)"
git update-ref "refs/heads/$B" "$NEW" "$L" || { echo "PUSHED $NEW but local $B moved since $L: fix the ref by hand" >&2; exit 2; }
git reset -q -- "${P[@]}" PROJECT_STATE.md
if [ "$L" != "$H0" ]; then
  git diff --name-only --no-renames "$L" "$H0" | while IFS= read -r p; do
    [ "$p" = PROJECT_STATE.md ] && continue
    printf '%s\n' "${P[@]}" | grep -qxF -- "$p" && continue
    if { git cat-file -e "$L:$p" 2>/dev/null || [ ! -e "$p" ]; } && git diff --quiet "$L" -- "$p"; then
      if git cat-file -e "$NEW:$p" 2>/dev/null; then git checkout -q "$NEW" -- "$p"; else git reset -q -- "$p"; rm -f -- "$p"; fi
    else
      git reset -q -- "$p"; echo "LOCAL EDIT KEPT, needs owner: $p"
    fi
  done
fi
{ printf '%s\n' "$STATE"; cat PROJECT_STATE.md; } > "$T/wps.md" && cat "$T/wps.md" > PROJECT_STATE.md

# h. report
LR=$(git rev-parse "refs/heads/$B"); OR=$(git rev-parse "refs/remotes/$R/$B")
echo "local $LR $R $OR"
[ "$LR" = "$OR" ] && echo "LANDED $NEW" || { echo "NOT LANDED: local and $R differ" >&2; exit 3; }
git status --short --untracked-files=no -- "${P[@]}"
