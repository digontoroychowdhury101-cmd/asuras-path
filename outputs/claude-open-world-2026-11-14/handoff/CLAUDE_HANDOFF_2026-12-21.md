# Master handoff, 21 Dec 2026 00:10 AEDT (orchestrator 49bb5ffa)

Everything was stopped on the creator's word on 20 Dec at about 23:35: "STOP EVERYTHING AND CLOSE EVERYTHING YOU ARE USINF THEN CLOSE URSELF FULLY", then "Ensure each session gives you a detailed hand off as to what tasks it did not manage to complete as well". Work resumes after the weekly usage reset, Wed 23 Dec 19:00 AEDT (2026-12-23T08:00Z), on the creator's word. Usage at the stop: 95% weekly (Fable 48%).

Read this file, then the chat notes in `chats-2026-12-21/` (copies of `work/orch_v/handoffs/2026-12-20b/`). Each note opens with its unfinished tasks. The older master handoff `CLAUDE_HANDOFF_2026-12-19.md` and the held sheet `work/orch_v/RESUME_DEC17.md` hold the standing rules and every creator decision.

## State at the stop (checked by the orchestrator, 00:02 to 00:10)
- All twelve working chats reported PAUSED and wrote a note. Helper agents were stopped mid-work, not finished; each note says how far each got.
- Origin tip: a24e6f6d (Ringed Scale). Nothing was landed, uploaded or saved during the stop.
- Locks: heavy.lock, both studio locks: free. Lane and take waiters: none alive. `work/orch_v/take.queue`: empty.
- Film queue frozen: `work/orch_v/take.last` is stamped 2031.
- Heavy lane: the old chain is dead. `work/orch_v/heavy_tail.txt` still names `heavy.lock.released-70951281-rework5-2300-`, whose marker will never be written.
- Four-hourly cron d74079e9: deleted. No background bridge is running.
- Roblox Studio: place closed, then the window closed. Last manual save v818 (20 Dec 21:42); Team Create autosaves Edit. Blender: no blender process running.
- Not checked: Edit was not scanned for leftovers before closing (the story chat's take claimed the machine at 23:53 and reported releasing without a Save).

## Resume, in order
1. `git fetch`; read this file and `RESUME_DEC17.md`; check usage.
2. Reset the heavy lane tail: `mkdir work/vesperhold-claude/heavy.lock.released-70951281-rework5-2300-bridged-<HHMMSS>` so the first new lane_append runs at once.
3. Unfreeze the film queue: `touch -d '1 hour ago' work/orch_v/take.last`.
4. List `RobloxStudioBeta` processes first; if none, open Studio with `explorer.exe roblox-studio:`, then open_place 118614906972571. Get the new Studio id. Run `work/styl-vfx/install_kit.ps1` and test a textured prop before any look take.
5. Recreate the cron `43 3-23/4 * * *` (session-only).
6. Send each chat a message starting `RESUME` with its note path, the new Studio id and "re-append your lane jobs". Chats that died: start a fresh chat from its note.

## Lane order to restore first (verify and land, no new work)
1. Combat: one verify_all, then land 285545a8 to f19d3a42 (StopRamp, braked windup, gait direction, the verify_all guard and three suites that never ran). Combat lands before Wyrm; Wyrm rebases.
2. Wyrm: verify_all, then land the 15 uploaded Skarn clips (29 paths); send the hash to Titan.
3. Titan: verify and land the four template tools and Drust's walk-start values.
4. sfx: verify and land SkillAudio (spell cue leads) with the music licence text.
5. Expansion: film 15 still to the orchestrator, land the slate, then the ONE Save owed (scale and slate).
6. game-ui: the ctlt take (sync, 1x stills, Save) for the Controls plate landed in 3a37be8e.
Then the film takes, then new work.

## Per chat: note and the first unfinished item
| Chat | Note | First unfinished item |
|---|---|---|
| ElevenLabs sound (2c2b9e64) | 2c2b9e64.md | Boss music loops: Hester and Drust seams failed twice, third builds unheard; four more cues to generate (about 8.6 of 17 minutes left to 14 Jan) |
| Drust and Cairn (85adc2c5) | 85adc2c5.md | Land template tools; Hester's fixed-time idle reading never ran and gates her whole ask |
| Hester and Twins (70951281) | 70951281.md | Voss redo: diagnosis sheet not made; Hester five-clip rework authored, not rendered |
| Skarn (ab593821) | ab593821.md | 15-clip landing; teeth rebuild (diagnosis written, renders not run); paw digits |
| Combat (8036ed34) | 8036ed34.md | Land the Drust server work; shen10g take; sound wiring parked until ids exist |
| Expansion (98ba4c46) | 98ba4c46.md | Slate not landed; one Save owed; robber lamp (film 17) not run |
| Landmark (61c51544) | 61c51544.md | Ridge and court rock take void, redo on a quiet machine; Bellwood stone colour v2 mid-bake |
| Forest look (de86edd1) | de86edd1.md | st10 take not filmed (forest/round9-floor bee7e9c3, pushed, not landed) |
| Performance (21be2a3c) | 21be2a3c.md | Snow refuge capture snc3 not run; harness fixes syntax-checked only |
| Effects (8c129aae) | 8c129aae.md | r7tk take (Gate 1 and Stormcrowned) not filmed; Ashpalm r7 failed its look |
| Game UI (648d051f) | 648d051f.md | ctlt take not run; eleven flat widgets not started |
| Story and world (efaaec27) | efaaec27.md | rf71 refilm (fate thread and flashback) not run |
Parked before the stop and unchanged: m1-07 (fb25a939), Bellwood fork (42cbce2e).

## Waiting for the creator's yes (nothing uploads without it)
- READY: 85 coverage sounds, manifest `work/orch_v/sound_upload_85.sha256` (sha256 4b210dad689ffa7b6ae587cf6d6cf4822a7bcf947fa4a04f254f596e12c785b5); list in `work/orch_v/SOUND_UPLOAD_LIST_2026-12-20.md`.
- READY: Falls monk Q6 retake, take a.
- Coming, not ready: boss music cues and the three chant beds (the creator liked all six P1 cues and the chants; that is approval of direction, not an upload yes); Hester P2 stage 1 (5b model + P1_Transform, P2_Transform, P2_IdleBroken from freeze_rev9c, pin 838a9fe7..., only after Titan's idle reading is clean); Skarn upload5 (joints and rebuilt teeth); sound batches 4 to 6; Drust step clips and the rest of his list; new Voss model; Bellwood stone colour maps; the others on the held sheet.
- WITHDRAWN, never upload: Skarn upload4 jaw model; Hester P2 pass 5 skin.

## Rulings made on 20 Dec that a new orchestrator must keep
- Music: ElevenLabs Music is usable while the game is an "Indie Game" (under $500k lifetime revenue and publisher under $1M a year); past that, Enterprise Music within 60 days or remove it. Budget is MINUTES: 17 generated and 30 downloaded per cycle on Starter, reset 14 Jan 2027. Order of remaining cues: Anselm P2, Hester P2, Drust P2, Twins P2. Chant a = opening bed (sfx owns that edit in OpeningController), c = Saltreach, b = title and Sanctuary. Music assets stay private on Roblox.
- Sound: hits trimmed to 50 ms onset, swings never trimmed by more than about 30 ms and fired early by their lead. DragonsMawImpact does not fit its 259 ms lead (cast to hit 0.217 s): it fires at cast start.
- Hester: rev 9c accepted. Her 28 unpublished clips go on no ask; five per phase are reworked. Rules.Floats is read by nothing: Titan's step player takes it.
- Drust: braked windup accepted (Combat); Strike keeps its slide, residue parked; proof take may sync f19d3a42 for the take only (asked by Titan, NOT yet ruled: the same terms as 49ddc70c are the natural answer).
- Robbers: no re-export. One steady lamp, moved to the approach side; no flicker; no second light.
- Lane: never kill a waiter with entries behind it; `work/orch_v/lane_bridge.sh` repairs a dead entry.
- Open rulings waiting on the orchestrator: Skarn wing finger bones (2 spars, not 3); Titan's f19d3a42 question; Combat's AsuraBrakeDistance; Anselm's cut sounds replace or layer (Combat proposed replace per cut).
