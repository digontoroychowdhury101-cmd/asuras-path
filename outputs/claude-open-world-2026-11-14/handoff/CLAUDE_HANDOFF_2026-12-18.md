# Handoff, 18 December 2026 (orchestrator)

The creator asked everyone to finish the step in progress and stop; work resumes later. All 13 working chats stopped and wrote their own note. This file says where things stand and what to do first.

Per-chat notes (on this PC, not in git): `work/orch_v/handoffs/2026-12-18/<id>.md`. Rules, ownership and the ids table: `work/orch_v/RESUME_DEC17.md`. Board: `work/STATUS_BOARD.md`.

## State

- **Roblox Development place 118614906972571: last checked save v749** (18 Dec 02:02, origin 328d5066). Never published.
- **The place is behind the code.** On mainline but not yet in Studio: the find model hook (cdb3bfa0), the dressing art reuse (99e54cfa) and Hester's 11 new clips (f5d34d6b). The first take on resume syncs them.
- Studio Edit was checked for temporary objects before closing: none.

## Uploaded on the creator's yes (never upload again)

| Set | State | Where the ids are |
|---|---|---|
| Hester's 11 clips | Approved, bound, full verify passed | mainline f5d34d6b |
| 52 sounds | Approved, NOT on mainline, NOT verified | branch `sfx/dec17-ids-unverified` d20dcd3b, `assets/SFX_DEC17_UPLOADED.json` |
| Skarn's nine textures | Approved, waiting for film M | branch `styl-vfx/skarn-redo` 33439048, `work/styl-vfx/skarn_upload_ledger.json` |

**Approved but NOT uploaded yet:** three story finds (rope ward, star chart, crate). The yes covers only the exact files in `work/orch_v/finds3_asked_2026-12-18.sha256`. Owner: Expansion.

## Resume in this order

1. `git fetch`; read this file, then `RESUME_DEC17.md`. Check plan usage.
2. **Reopen the film queue.** It is paused by a future date on `work/orch_v/take.last`. Until that is reset, every take waits forever:
   `touch -d '1 hour ago' work/orch_v/take.last`
3. Open the Development place in Studio, read the new Studio id, confirm place 118614906972571, and run `work/styl-vfx/install_kit.ps1` if the kit textures are missing. Several film scripts carry the old id a7cef224.
4. Recreate the four-hourly check (cron `43 3-23/4 * * *`); it was deleted.
5. **Sounds first, offline:** elevenlabs-sfx runs the full verify on d20dcd3b in a CLEAN worktree and lands it. Its last run failed only because the shared checkout holds stale staged SliceDressing edits from the forest chat. Forest landed its round in ceb7f84e, so it should clear its own old paths from the shared index.
6. Then Wyrm verifies and lands `wyrm/skarn-sounds-unverified` (ab3ed300). It must first check its take numbers against the uploaded letters on the board.
7. Expansion uploads the three finds, fills `FindSites.Models`, then does the one last build of the scale and slate.
8. Films, one at a time, in this order (steps 5 to 7 use the heavy lane between takes):

| # | Take | Chat | Note |
|---|---|---|---|
| 1 | Hester from the front | Wu 7915fa1b | Its script also syncs to HEAD, writes all 275 registry ids, runs the pre-save checks and saves. **The only take that does this first save.** The Wyrm, Titan and Opening notes each claim that job too; they skip it once Wu has saved. |
| 2 | filmM, Skarn's arrival | styl-vfx 8c129aae | decides whether the arrival lands |
| 3 | rf4, flashback and thread | canon efaaec27 | first look at the new camera |
| 4 | wyrmf40, Skarn's clips | Wyrm bde69e06 | with his sounds if they have landed |
| 5 | drtk10, Drust phase 2 | Titan 85adc2c5 | |
| 6 | solo1f, finisher | Combat 8036ed34 | |
| 7 | opefilm7, opening sample 5 | Opening ad3d990b | |
| 8 | clapfilm, Seventh Clapper | Expansion 98ba4c46 | |
| 9 | st6, forest live looks | Forest de86edd1 | |
| 10 | dresstake1, dressing stills | Landmark 61c51544 | |
| 11 | bws1, shadow test | Perf 21be2a3c | |

## Rulings in force

- **Skarn's arrival:** land it if film M beats what is live (agy read), keeps the frame cost and passes the photosensitivity suite. It is still short of the purple moon clip: the chat sends the strip beside that clip, and the orchestrator picks the next approach.
- **Flashback (rf4):** agy must say who is there and what they do, 6 or more. Otherwise the strip comes to the orchestrator and the work stops.
- **Forest:** 7 or more at eyes A and B, 6 or more at C, at 60 fps. If no look reaches that, send the best sheet and name the blocker. The round-6 tree models stay.
- **Scale and slate finds:** one more build (a real scale cut from Skarn's sculpt; tallies cut into the slate maps, two sub-meshes). Bar: both named, looks 6 or more. Otherwise the part builds stay.
- **A2 stone crossing:** parked at agy 5/10. **Bellwood root fan:** parked; the approved trunk stands.
- Do not rerun `tools/assets/build_stone_finish.py` blind (see the Bellwood note).
- Hester's TeleportArrive grip stretch (0.083 against 0.08) is accepted.

## Needs the creator's own yes

Any new upload beyond the three finds, any Robux product, spending, accepting terms, and Publish. Switched off until the creator rules: the new opening, and bloodlines (built, no product).

## Work that exists only on this PC

- Everything under `work/` (gitignored), including film scripts. Scripts that sat in temporary folders were copied to `work/orch_v/handoffs/2026-12-18/kits/`.
- Local forest branches, committed but never pushed: forest/round3, round4-banks, round4-slopes, round5-biome, round5-trees, stage3-lanes.
- The shared checkout still holds older uncommitted and staged edits from several chats. They are left as they are, and a snapshot of the tracked files is stored in the local ref `refs/backup/shared-checkout-2026-12-18`.

## Not checked

Not yet seen in Play: Hester's new clips, the 52 sounds in combat, Skarn's fixed arrival, the flashback camera, the dressing swaps and the finisher's stand-up fix. No multiplayer check was run.
