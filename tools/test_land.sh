#!/usr/bin/env bash
# Self-check for tools/land.sh against a throwaway bare origin and clones (never this repository).
# Usage: bash tools/test_land.sh [<scratch dir>]
set -u
LAND=$(cd "$(dirname "$0")" && pwd)/land.sh
S=${1:-${TMPDIR:-/tmp}/test_land}; rm -rf "$S"; mkdir -p "$S" && cd "$S" || exit 9
export LAND_BRANCH=main GIT_CONFIG_NOSYSTEM=1
FAIL=0; ok() { echo "ok   $1"; }; bad() { echo "FAIL $1"; FAIL=1; }
check() { if eval "$2"; then ok "$1"; else bad "$1"; fi; }
land() { (cd "$1" && shift && bash "$LAND" "$@") > "$S/out.txt" 2>&1; }
mk() { git clone -q origin.git "$1" && git -C "$1" config user.name t && git -C "$1" config user.email t@t && git -C "$1" config core.autocrlf false; }

git init -q --bare origin.git && git -C origin.git symbolic-ref HEAD refs/heads/main
mkdir seed && cd seed && git init -q -b main && git config user.name t && git config user.email t@t && git config core.autocrlf false
mkdir -p places src; printf 'old state\n' > PROJECT_STATE.md; printf 'a1\n' > a.txt; printf 'b1\n' > b.txt; printf 'c1\n' > c.txt
printf 'place\n' > places/AsurasPath.rbxlx; printf 'x\n' > src/x.luau
mkdir -p tools/qa && cp "$(dirname "$LAND")"/qa/local_{files.py,only.toml} tools/qa/
git add -A && git commit -qm seed && git remote add origin ../origin.git && git push -q origin main; cd ..
mk work; mk other
printf 'land a change\n' > msg.txt

# 1. normal landing
cd work; printf 'a2\n' > a.txt; printf 'b-local\n' > b.txt; printf 'u\n' > u.txt; printf 'other session line\n' >> PROJECT_STATE.md; cd ..
land work --msg-file "$S/msg.txt" --state "S1 landed a" a.txt; echo "rc=$?" >> out.txt; cat out.txt
check "normal: LANDED printed" 'grep -q "^LANDED " out.txt'
check "normal: local ref equals origin" '[ "$(git -C work rev-parse main)" = "$(git -C origin.git rev-parse main)" ]'
check "normal: content landed" '[ "$(git -C origin.git show main:a.txt)" = a2 ]'
check "normal: state line first on origin" '[ "$(git -C origin.git show main:PROJECT_STATE.md | head -1)" = "S1 landed a" ]'
check "normal: other session line not landed" '! git -C origin.git show main:PROJECT_STATE.md | grep -q "other session"'
check "normal: working PROJECT_STATE keeps both" '[ "$(head -1 work/PROJECT_STATE.md)" = "S1 landed a" ] && grep -q "other session" work/PROJECT_STATE.md'
check "normal: unrelated edit and untracked file kept" '[ "$(cat work/b.txt)" = b-local ] && [ -f work/u.txt ]'
check "normal: nothing staged" 'git -C work diff --cached --quiet'
check "normal: a.txt clean" '[ -z "$(git -C work status --short -- a.txt)" ]'

# 2. stale local ref catches up
printf 'c2\n' > other/c.txt
land other --msg-file "$S/msg.txt" --state "S2 other c" c.txt || bad "other landing failed: $(cat out.txt)"
printf 'a3\n' > work/a.txt
land work --msg-file "$S/msg.txt" --state "S3 a again" a.txt; cat out.txt
check "stale: catch-up noticed and landed" 'grep -q "behind" out.txt && grep -q "^LANDED " out.txt'
check "stale: refs equal" '[ "$(git -C work rev-parse main)" = "$(git -C origin.git rev-parse main)" ]'
check "stale: c.txt brought up to date" '[ "$(cat work/c.txt)" = c2 ] && git -C work diff --cached --quiet'
check "stale: unrelated edit still kept" '[ "$(cat work/b.txt)" = b-local ]'

# 3. a path changed on origin is refused
git -C other fetch -q origin && git -C other reset -q --hard origin/main
printf 'a-other\n' > other/a.txt; land other --msg-file "$S/msg.txt" --state "S4" a.txt || bad "other a landing failed"
T0=$(git -C origin.git rev-parse main); printf 'a-mine\n' > work/a.txt
land work --msg-file "$S/msg.txt" --state "S5" a.txt; rc=$?; cat out.txt
check "conflict: refused, origin untouched" '[ $rc -ne 0 ] && grep -q "merge by hand" out.txt && [ "$(git -C origin.git rev-parse main)" = "$T0" ]'

# 4. baseline place refusals
land work --msg-file "$S/msg.txt" --state "S6" places/AsurasPath.rbxlx; rc=$?
check "baseline listed: refused" '[ $rc -ne 0 ] && grep -q "protected baseline" out.txt'
printf 'edited\n' > work/places/AsurasPath.rbxlx; land work --msg-file "$S/msg.txt" --state "S7" b.txt; rc=$?
check "baseline edited: refused" '[ $rc -ne 0 ] && grep -q "baseline place differs" out.txt'
git -C work checkout -q -- places/AsurasPath.rbxlx

# 5. --verified required for src/, assets/, default.project.json
printf 'x2\n' > work/src/x.luau; land work --msg-file "$S/msg.txt" --state "S8" src/x.luau; rc=$?
check "verified: refused without flag, prints verify command" '[ $rc -ne 0 ] && grep -q "verify_all.sh" out.txt && grep -q heavy.lock out.txt'
land work --msg-file "$S/msg.txt" --state "S8b" Src/x.luau; rc=$?
check "case: Src/ without --verified refused" '[ $rc -ne 0 ] && grep -q "verify_all.sh" out.txt'
T0=$(git -C origin.git rev-parse main)
land work --msg-file "$S/msg.txt" --state "S8c" --verified "test" Src/x.luau; rc=$?
check "case: Src/x.luau refused, origin untouched" '[ $rc -ne 0 ] && grep -q "does not match the case" out.txt && [ "$(git -C origin.git rev-parse main)" = "$T0" ]'
land work --msg-file "$S/msg.txt" --state "S8d" Places/AsurasPath.rbxlx; rc=$?
check "case: Places/AsurasPath.rbxlx refused" '[ $rc -ne 0 ] && grep -q "protected baseline" out.txt'
printf 'Co-Authored-By: x\n' > badmsg.txt; land work --msg-file "$S/badmsg.txt" --state "S9" b.txt; rc=$?
check "attribution line: refused" '[ $rc -ne 0 ] && grep -q attribution out.txt'
printf 'x\n\nGenerated with [Claude Code](https://claude.com)\n' > badmsg.txt; land work --msg-file "$S/badmsg.txt" --state "S9b" b.txt; rc=$?
check "Generated with Claude trailer: refused" '[ $rc -ne 0 ] && grep -q attribution out.txt'
printf 'Footsteps generated with ElevenLabs, regenerated with v3\n' > sfxmsg.txt; land work --dry-run --msg-file "$S/sfxmsg.txt" --state "S9c" b.txt; rc=$?
check "ElevenLabs wording: passes" '[ $rc -eq 0 ] && grep -q "DRY RUN" out.txt'

# 6. dry run pushes nothing
T0=$(git -C origin.git rev-parse main); L0=$(git -C work rev-parse main)
land work --dry-run --msg-file "$S/msg.txt" --state "S10" --verified "verify_all SUCCESS (test)" src/x.luau; rc=$?; cat out.txt
check "dry-run: exit 0, nothing pushed, ref unchanged" '[ $rc -eq 0 ] && grep -q "DRY RUN" out.txt && [ "$(git -C origin.git rev-parse main)" = "$T0" ] && [ "$(git -C work rev-parse main)" = "$L0" ]'
check "dry-run: nothing staged" 'git -C work diff --cached --quiet'

# 7. a file that has to stay on this PC (local_only.toml): refused by its name, and by its content under another name: here a joint table. This PC only.
K=/c/Users/disha/AsurasPath; ONE=$(sed -n 's/^path = "\(.*\.luau\)"$/\1/p' work/tools/qa/local_only.toml | head -1)
T0=$(git -C origin.git rev-parse main); printf 'other text\n' > "work/$(basename "$ONE")"; cp "$K/$ONE" work/harmless.txt
land work --msg-file "$S/msg.txt" --state "S11" "$(basename "$ONE")"; rc=$?
check "stays here, by name: refused, origin untouched" '[ $rc -ne 0 ] && grep -q "has to stay on this PC" out.txt && [ "$(git -C origin.git rev-parse main)" = "$T0" ]'
land work --msg-file "$S/msg.txt" --state "S12" harmless.txt; rc=$?
check "stays here, by content: refused, origin untouched" '[ $rc -ne 0 ] && grep -q "has to stay on this PC" out.txt && [ "$(git -C origin.git rev-parse main)" = "$T0" ]'

[ $FAIL = 0 ] && echo "ALL LAND CHECKS PASSED" || { echo "LAND CHECKS FAILED"; exit 1; }
