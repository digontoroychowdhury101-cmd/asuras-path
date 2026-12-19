---
name: studio-slot
description: Ordered pre-take checklist for this project. Use before any Roblox Studio Play test, film take or video capture, two-player run, Studio sync, or Save to Roblox. Covers the locks and lane queue, the Studio id, Play readiness, evidence and the save and release steps.
---

# Studio slot checklist

Run top to bottom. Paths are from the repo root. Stamps come from `date +%H:%M:%S`, never a typed time.

## 1. Before queuing
1. Look at both Studio lock paths: `ls -d work/studio.lock work/vesperhold-claude/studio.lock; cat work/studio.lock/owner* work/vesperhold-claude/studio.lock/owner*`. A lock is held whenever its folder exists, whatever files are in it.
2. Join the queue for Play, film and 2p jobs (they need heavy and Studio together): `bash work/orch_v/lane_take.sh <id8> <tag> "<what, minutes>"` with `run_in_background: true`. Do not also queue the job in the lanes. Keep a take under 25 minutes.
3. Single-lane job only: `bash work/orch_v/lane_append.sh heavy|studio <id8> <tag> "<what, minutes>"`. It prints WAIT_ON and RELEASE_PREFIX; then `bash work/orch_v/lane_wait.sh heavy|studio "<WAIT_ON>" "<owner line>"` in the background.
4. Never jump the queue and never withdraw an entry early (withdrawing frees everyone chained behind it). Exit 3 = timeout, nothing held, rerun; after two timeouts tell the orchestrator. Exit 4 = token lost, nothing held.
5. Write queue and board times from `date` in the same command.

## 2. On the slot
1. A waiter exiting is not a claim. Gate every Studio action on the output: `grep -q CLAIMED <waiter output>` and the owner file naming your id, in `work/studio.lock/owner*`, `work/vesperhold-claude/studio.lock/owner*` and `work/vesperhold-claude/heavy.lock/owner*`. Use `&&`, never `;`.
2. Get the Studio id from `list_roblox_studios` now. Ids change on every launch; never reuse a remembered one.
3. Launch Studio only through explorer.exe (the exe from an agent shell fails TLS under Norton): `explorer.exe "roblox-studio:1+launchmode:edit+task:EditPlace+placeId:118614906972571+universeId:10777041159"`. A sandbox .rbxl opens the same way: `explorer.exe <path>.rbxl`.
4. Never run `rojo serve` or reconnect the Rojo plugin against Development. If scripts drift mid-turn, check for rojo.exe first.
5. If the roblox-studio MCP says "protocol version not supported", drive `tools/run_studiomcp.py` over stdio JSON-RPC (run with `PYTHONUTF8=1`).

## 3. Before Play
1. Sync from a HEAD snapshot, never the live tree (other sessions hold uncommitted src edits). Rebuild the snapshot from the current HEAD right before syncing: `git archive HEAD | tar -x -C <empty scratch dir>`, then `PYTHONUTF8=1 python <scratch dir>/tools/qa/studio_sync.py <studio id> --dry-run` and again without `--dry-run`. The script syncs the checkout it lives in, so run the snapshot's copy.
2. After any Studio update or reboot, check the kit: `ls "$LOCALAPPDATA"/Roblox/Versions/*/content/textures/asuras/kit | wc -l` for the version that holds RobloxStudioBeta.exe. If empty, run `powershell -File work/styl-vfx/install_kit.ps1` (copies 99 files into every version). Flat white planks mean missing textures, not a wrong shape.
3. Probe one textured prop (or `ContentProvider:PreloadAsync` on 3 or 4 real SurfaceAppearance ColorMap ids). Clay everywhere with `rbxassethash://... not found` in the console: close Studio normally, relaunch through the explorer.exe line in 2.3, take a new Studio id, and treat look takes since the earlier launch as void.
4. Anything you create in Edit autosaves within about 4 minutes (Team Create). Make temporary objects in Play only, or remove them in the same turn.

## 4. In Play, before filming
1. Press Begin Journey: `PYTHONUTF8=1 python tools/qa/pass_title.py <studio id> 300`. VirtualInputManager is refused from execute_luau and LocalScripts. For a look or camera take, loop `tools/qa/OpeningFlow.luau` until it returns "DONE camera <type>".
2. On the client assert `Lighting:FindFirstChild("AsuraTitleSky") == nil`, then print ClockTime and Ambient on the sheet. Title lighting voids every light, colour and darkness reading.
3. Wait until `ReplicatedStorage.AsurasPath.Perf` shows TerrainDone equal to TerrainTotal (about 152 s uncontended, budget 6 minutes, log it), then about 60 s more for textures to stream. Earlier timing and video are void.
4. Focus Studio (tap Alt, then ShowWindow and SetForegroundWindow). Unfocused Studio steps at about 5 Hz and renders GPU 0. One monitor: do not pull Studio forward while the creator is using the PC.
5. Idle gate: client at least 30 fps with render GPU p50 above 0, and CPU at most 80 percent. Otherwise the take is void for timing and frame rate. Holding heavy.lock does not quiet the PC; read the load before blaming assets.
6. `video_capture` keeps only about the first 30 s while still reporting completed. Start it just before the event, one phase per take, read the manifest duration. Stop it before any harness that calls EndTest.
7. Move players with `Characters.Teleport(userId, cf)`, not a bare PivotTo (undone at spawn). Teleports keep the spawn camera yaw (north), so choose stands with the target ahead of the lens.
8. 2p runs are functional checks only (15.1 GB RAM pages). `ExecuteMultiplayerTestAsync` returning nil is not a result; hold the locks until the harness's own result poll succeeds.
9. `execute_luau` has its own module copies: inject a Script for anything that needs live entities. `screen_capture` omits BillboardGuis; capture the Studio window for those.

## 5. Evidence
1. Every combat Play check is recorded and read by agy-worker; the critique goes beside your own reading. Start the brief with a "WRAPPER INSTRUCTION, for you, not for agy" header telling the wrapper to copy everything under `=== AGY PROMPT ===` into `.claude/tmp/agy-<slug>.txt` and run agy with a 12 minute cap.
2. Copy clips and stills out of `work/` (gitignored, agy cannot read it) to the scratchpad or Downloads. Give long mp4s as short clips plus a frame strip; agy reads about 1 frame per second and cannot judge hit-stop or foot slide from the mp4.
3. At most 2 agy runs on the whole machine. Before a run: `mkdir work/orch_v/agy.slot1 || mkdir work/orch_v/agy.slot2`, write your id into an owner file inside it, and rmdir your own slot when the run ends. Both taken: wait. Slot older than 60 minutes: post a board line, do not remove it.
4. Frame floor 60 fps, aim 120. The cap hides headroom, so read uncapped CPU and GPU ms per frame. Check the clip for the creator's account name before it leaves the PC.

## 6. Before Save to Roblox
1. Sync Edit to a fresh HEAD snapshot (3.1) and hash-check scripts against HEAD; restore any that differ.
2. Delete `ServerStorage.StylAnimator`, any `ServerStorage.RBX_ANIMSAVES` entry, temporary rigs and `ServerStorage.__Rojo_SessionLock`, plus QA leftovers.
3. Run `tools/qa/DuplicateSiblingScan.luau` and `tools/qa/PreSaveAssetCheck.luau` through `execute_luau` in Edit. Both are read-only. Fix every finding first.
4. File > Save to Roblox (As) to the Development place 118614906972571 (universe 10777041159) only. Never Publish.
5. Report "no explicit save, Edit matches HEAD, no leftovers" when nothing was saved; a version jump larger than one is autosave.

## 7. Releasing
1. Take: `bash work/orch_v/lane_take_done.sh <id8> <tag>` (it takes id and tag, not a prefix). Never free a take's locks with lane_release or mv.
2. Single-lane: `bash work/orch_v/lane_release.sh heavy|studio "<RELEASE_PREFIX>" <id8>` with RELEASE_PREFIX copied verbatim from lane_append (it ends in `<tag>-<HHMM>-`). Then `ls` both lock folders and confirm the marker starts with exactly that prefix.
3. Refocus the Development window before releasing.
4. Kill waiters only by your own id: print the matches first, and match the owner string (`owner=<id8> <tag>`) in `/proc/<pid>/cmdline`, never a bare pattern like `lane_wait.sh studio` or a bare id. TaskStop leaves the script alive: `ps -ef | grep lane_wait`, kill your own PIDs, then run the release.
5. Write the board line under your own `### <heading>` in `work/STATUS_BOARD.md`, with the time from `date`.
