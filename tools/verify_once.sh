#!/usr/bin/env bash
# One full verify_all of one commit in the queue's own clean copy. Started by tools/job_queue.py (kind verify), one at a time.
# Usage: bash tools/verify_once.sh <commit> <tag>     The built place is kept as <queue>/places/<tag>.rbxlx on a pass.
# The copy is reused between runs, because writing 9,800 files takes minutes here. Its links into the main checkout's ignored asset
# folders are always removed BEFORE git touches it: on 8 Dec a checkout wrote through such a link into the real files.
set -uo pipefail
C=$1; TAG=$2
TOOLS=$(cd "$(dirname "$0")" && pwd)
M=$(cd "$(git -C "$TOOLS" rev-parse --path-format=absolute --git-common-dir)/.." && pwd)
Q=$M/work/orch_v/queue; WT=$Q/verify_copy; mkdir -p "$Q/places"; cd "$M" || exit 4
# One run at a time in the copy: on 24 Dec a cancelled run went on beside the next one, and each spoiled the other's files.
BUSY=$WT.busy
until mkdir "$BUSY" 2>/dev/null; do
  sleep 1; P=$(cat "$BUSY/pid" 2>/dev/null)
  if [ -n "$P" ] && kill -0 "$P" 2>/dev/null; then echo "another run (pid $P) is still using $WT: nothing was changed"; exit 6; fi
  rm -rf "$BUSY"        # its run is gone
done
echo $$ > "$BUSY/pid"; trap 'rm -rf "$BUSY"' EXIT
links() { powershell -NoProfile -ExecutionPolicy Bypass -File "$(cygpath -w "$TOOLS/$1_assets.ps1")" -RootDir "$(cygpath -w "$M")" -WorktreeDir "$(cygpath -w "$WT")"; }
if [ -e "$WT/.git" ]; then
  links unlink || { echo "links left in $WT: nothing was changed, look at it by hand"; exit 5; }
  rm -f "$(git -C "$WT" rev-parse --path-format=absolute --git-dir)/index.lock"   # left by a killed run; no other git works in this copy
  git -C "$WT" checkout -q -f --detach "$C" && git -C "$WT" clean -q -ffdx || { echo "could not switch the copy to $C"; exit 4; }
else
  git worktree add -q --detach "$WT" "$C" || { echo "could not make the copy"; exit 4; }
fi
echo "testing $(git -C "$WT" log --oneline -1)"
links link || { links unlink; exit 5; }
(cd "$WT" && ASURA_SESSION="queue $TAG" PYTHONUTF8=1 PATH="$M/work/bin/py3shim:$PATH" ASURA_BUILD_OUTPUT=work/verify.rbxlx bash tools/verify_all.sh); rc=$?
[ $rc = 0 ] && cp "$WT/work/verify.rbxlx" "$Q/places/$TAG.rbxlx"
links unlink || rc=5
echo "verify_all of $(git rev-parse --short "$C"): exit $rc"
exit $rc
