# Handoff, 19 December 2026, 21:45 (orchestrator)

The creator, 19 Dec about 21:31: "Finish off all ongoing work and then pause everything as I need the PC for other stuff, ensure to create handoff for each chat such that when I next resume it starts off where it left off."

All 13 working chats finished the step in hand, left every queue and wrote a note. This file replaces `CLAUDE_HANDOFF_2026-12-18.md` as the first thing to read. Per-chat notes (on this PC, not in git): `work/orch_v/handoffs/2026-12-19/<id>.md`. Rules, ownership and ids: `work/orch_v/RESUME_DEC17.md`. Board: `work/STATUS_BOARD.md`. My running notes: `side-session-notes/local_49bb5ffa.../final-report-asks-2026-12-09.md`, items 1 to 67.

## State at the pause

- **Code:** local == origin == 09bdd0e3 on `ux/onboarding-overhaul`.
- **Roblox Development place 118614906972571:** last save v767 (game-ui, 21:30), synced to 09bdd0e3, pre-save checks passed. Never published. Before closing, Edit was scanned: no leftovers, no camera children.
- **Closed:** Studio and Blender. Every lock and slot is free. `work/orch_v/take.queue` is empty. No waiter, verify or render is running.
- **Film queue is paused** by a future date on `work/orch_v/take.last`. Until it is reset, every take waits forever with no error.
- **The four-hourly check (cron 05ddb6e3) is deleted.**
- Chats do nothing until a message that starts with `RESUME`.
- Known fault in the saved place: Skarn's arrival lightning is blue (`AZURE` in HEAD's `WyrmEffects.luau`; Studio's copy equals HEAD). It breaks the never-blue rule. Nothing lands on it before the Gate 0 ruling below.

## Resume in this order

1. `git fetch`; read this file; check plan usage (weekly limit resets 23 Dec).
2. Reopen the film queue: `touch -d '1 hour ago' work/orch_v/take.last`.
3. Open the Development place through `explorer.exe roblox-studio:` (never the exe from an agent shell). Read the new Studio id from `list_roblox_studios`. Run `work/styl-vfx/install_kit.ps1` if kit textures are missing. Judge textures from a still; game-ui's preload probe gave a false failure.
4. Recreate the four-hourly check: cron `43 3-23/4 * * *`.
5. Send each chat `RESUME` with the path of its note. Heavy lane first, in this order (several waiters were chained to markers that no longer exist, so each chat re-appends):

| Heavy job | Chat | Minutes |
|---|---|---|
| verify_all of 328043ed (camera fade), then land | Combat 8036ed34 | 8 |
| Drust P2 baseline grid, then Gate 1 patch renders | Titan 85adc2c5 | 8 + 10 |
| Hester mask A wear rerun, crown and fan rerun | Wu 7915fa1b | 3 + 4 |
| Skarn jaw job 2 | Wyrm bde69e06 | 15 |
| Finds round 11 (scale, slate) | Expansion 98ba4c46 | 6 |

6. Films, one at a time, through `lane_take.sh`. Boss takes film locked on until Combat's fade fix has landed.

| # | Take | Chat | What it must show |
|---|---|---|---|
| 1 | wublink | Wu | Hester's six blink sounds in Play; agy hears an as-played mix (gather files run 0.77 s against a 0.5 s hold) |
| 2 | blood2 | styl-vfx 8c129aae | bloodline round 2, front three-quarter at 15 and 40 studs |
| 3 | skw42 | Wyrm | double-sided frame cost, Orbit launch film, forced walk and run gait log |
| 4 | vaulttake | Landmark 61c51544 | Bellwood Hollow skin before and after, build time, eye C frame cost |
| 5 | rf5b1 | canon efaaec27 | flashback and fate thread retake, then save |
| 6 | Drust take | Titan | P2 stance, Pursuit, his four new sounds with agy listening |
| 7 | st7 | forest de86edd1 | round 2 looks at eyes A, B, C |
| 8 | clap2, robber2 | Expansion | Clapper carry refilm; grave-robber look still |
| 9 | gate0 | styl-vfx | Skarn's arrival in the real fight: HEAD, then 1f185c15 |
| 10 | camera before and after, Shen readability | Combat | fade pop, Fade 0.6 beside a lighter value |
| 11 | bws1 | perf 21be2a3c | basin shadow test and three scene reads, in a quiet window |

For take 9, styl-vfx could not start a real Skarn fight from a script (it only starts through the court gate's prompt). Wyrm's W42 films run in the real fight under the real profile: styl-vfx asks Wyrm how its script starts one, then Combat if needed.

## Where each chat stands

| Chat | Note | Unlanded branch and tip | First step |
|---|---|---|---|
| Titan (Drust, Cairn) | 85adc2c5.md | `titan/85adc2c5-paused-1219` e1ef6a43 | P2 grid, then Gate 1 patch, sheet with sha256 to me |
| styl-vfx | 8c129aae.md | `styl-vfx/skarn-redo` 1f185c15; `styl-vfx/bloodline-looks` 6a87e53f | blood2, then the court-gate problem, then Gate 0 |
| Wu (Hester, Twins) | 7915fa1b.md | `wu/hester-regalia-pause-1219` d8cf32df | look at the nine storyboard stills, then the mask rerun |
| Combat | 8036ed34.md | `claude/combat-systems-8be57a` 328043ed | verify, land, tell the boss owners |
| Wyrm (Skarn) | bde69e06.md | `wyrm/skarn-pause-1219` 94aeab0d | W42 slot, one verify, one landing, then jaw job 2 |
| Expansion | 98ba4c46.md | `expansion/98ba4c46-paused-1219` 6111c09a | finds round 11, then the two films |
| Landmark | 61c51544.md | `landmark-biome/vault-skin` eb65ec4b | the vault take, proof to me |
| canon | efaaec27.md | `canon-world/pause-19dec` 6e9bd696 | rf5b retake |
| forest | de86edd1.md | `forest/round6-verge` c28d4b15 (on canopy 1ce4512d, ground 7bcce491) | st7, agy ranking, greyscale check |
| elevenlabs-sfx | 2c2b9e64.md | none | collect the Drust and blink listens; judge four quiet sounds at real gain |
| perf | 21be2a3c.md | none | bws1, last in the film order |
| game-ui | 648d051f.md | none (9214c2ad landed) | done; icons in combat are unchecked |
| m1-07 | fb25a939.md | none (6cbb8062 landed, saved v756) | done; next card from me |
| Opening (not running) | none | none | cues not yet heard in Studio; creator's look at sample 5; rear-foot plant |
| Bellwood fork, kense, study chats (not running) | none | none | parked or done; kense waits for my go on the Effekseer slot |

Shared-checkout files left on purpose, never stage them for another chat: `src/client/Controllers/WyrmEffects.luau` (styl-vfx's filming copy of 1f185c15), `src/server/Services/LandmarkWorld.luau` and `tools/test_vesperhold_loader.luau` (Landmark's vault skin), plus each chat's own list in its note.

## Rulings made on 19 Dec that are still to be carried out

- **Drust:** brief `work/orch_v/DRUST_FUR_CRYSTAL_BRIEF_2026-12-19.md`. The three P2 look maps are never uploaded. Phase 1 stays as designed: fur only, no crystals. Gate order: P2 grid, Gate 1 patch, me, one small test upload asked of the creator, Gate 1b in a sandbox place, Gate 2, P1 grid, Gate 3. Glow strength 1 to 2 on the crystal's core and crack lines only.
- **Skarn's arrival:** brief `work/orch_v/SKARN_THUNDER_REDESIGN_2026-12-19.md`. No more rounds of the current recipe. Gate 0 films the real fight (real profile, real Skarn, player's camera): HEAD first, then 1f185c15 through a Play-only swap proven by part names. From that sheet I rule on a quick fix for the blue. Then grey-box, art to me and the creator, full film.
- **Every look take:** the scene's real lighting profile and the player's camera, stated on the sheet. A forced harness light voids it.
- **Skarn's body:** double-sided wings after a cost check; Orbit launch fix filmed before landing; jaw build, then proof to me, then the creator (1 mesh and 26 clips); bend layer after the jaw. No change to the Skarn fight profile.
- **Camera fade:** Combat's fix lands after its verify. Open point for me: a large body beside the lens that does not cover the player no longer fades.
- **Hester:** proofs, proposal sheet and the Vow Unmade storyboard come to me before her P2 rig is touched.
- Still in force from earlier: boss order and the Ossuary court are later decisions; build nothing that assumes either.

## Uploaded on the creator's yes (never upload again)

`assets/SFX_DEC19_UPLOADED.json` (75, includes Skarn's BoltStrike and GroundImpact), `assets/SFX_WUBLINK19_UPLOADED.json` (6), `assets/SFX_DRUST19_UPLOADED.json` (4), `assets/HOTBAR_ICONS_UPLOADED.json` (21), `work/finds_up3/ledger.json` (three finds), plus the ledgers named in the 18 Dec handoff. ElevenLabs: 32,953 characters left, resets 14 Jan 2027; never bill the card.

## The creator

Nothing is waiting on the creator. Asks that will come, each with pictures or sound first: Drust's test upload after Gate 1; Skarn's storm art after Gate 2; Skarn's new mesh and 26 clips after the jaw proof; Hester's batch (strands, crown, fan, mask A, robe mend) and the Vow Unmade storyboard; the Bellwood Hollow before and after; the Seventh Clapper carry clips; the scale and slate finds; bloodline looks and the 79 Robux reroll question, only once a look passes. Later, from the earlier list: Midnight Scythe, Cairn's rock-magic sounds, split body and brighter colour map, the Robux shop, the opening's friend Warden, dodge carry, boss stingers, monk bark, landmark dressing pieces, remaining Skarn voice takes.

## Traps worth knowing before the first hour

- Interrupting a chat that has a queued message does not run the message; the chat reads the interrupt as the creator's stop. Send the message again.
- A killed lane waiter strands whoever waits on its release marker. After a pause, every chat re-appends.
- The Studio id changes on every launch; scripts with a fixed id fail with "No Studio matches".
- The first minutes of a Play are void for timing and video until the terrain build finishes.
