# solo1 and solo1b: Play checks of the Drust fixes and the lethal finisher

Single-client only. Studio "Development" (MCP), lane_take. No two-player run.

## solo1b, 16 Dec 2026 (claimed 14:46:19, released 14:54:00)

Studio's combat scripts (CombatRules, CharacterService, AIService) matched mainline d3c6f90a, which contains the finisher land 48c8cd3c and the Drust fixes 7b405cef. Five other scripts differed (opening and boss animation) and were left unsynced. Nothing was saved. Load at claim: CPU 72% then 12%, 4.7 GB free; 30-39% during the take. Terrain 4356/4356 before every check.

| Check | Result | Reading |
|---|---|---|
| Finisher kills an ordinary foe (creator 15 Dec, "Kill outright") | **pass** | Unrelieved Guard, marked Ordinary by the server, at 120/120, stance broken. Heavy press at 3.1 studs: Deathblow event value 120 at 0.15 s, health 0, KO at 1.77 s. Clip `solo1c_finisher`. |
| Boss deaf to a fight it has no roster player in | **pass** | Venerable Baize, a monk raised 60 studs away. Phase A (empty roster): 25 fight noises, Baize stayed Idle, moved 0 studs. |
| Same boss wakes for its own player | **pass** | Phase B (player on roster): 14 noises, Alert 0.3 s, Combat 1.8 s, moved 57.8 studs. Clip `solo1b_deaf`. |
| Ordinary mob Alert walk stops short without stalling | **pass** | Oath-Bound Monk from 14 studs behind: Alert 0.1 s, Engage 1.1 s, windup 5.0 s at 3.7 studs, Hit 5.0 s, longest stall 0.0 s. The foe saw the player on the way, so the stop branch itself did not fire. Clip `solo1b_alert`. |
| HUD marks while locked on to the monk | read | 2996 frames in 50 s (about 60 fps). At most 1 plate shown. Cues fired: HEAVY, PARRY!, DODGE! with their ring colours, and one "ARMOURED · NO STAGGER" shout at 5.05 s. No warnings between 6 s and 44 s, while the monk mostly guarded (12 guards taken, 4 hits by the foe in 41 s). Not judged against a spec. |

The first finisher attempt in the same take placed the player at 5.3 studs, outside Settings.Deathblow.Range 5.0. The press became an ordinary Heavy: the guard took 20 and lived. That was the harness, not the game. The rerun stood 2 studs off and passed.

Frame sheets for review are in `Downloads\combat_solo1b_strips_1216`. The agy critique is below.

## solo1, 15 Dec 2026 (run 11:59-12:08)

- Alert walk: the monk and the guard both passed (no stall, contact at 4.6 s and 1.5 s). No regression from the Alert stop.
- Monk deflect 4/4, dash counter 2/3. Armour: CounterHit x4, none armoured. aiwatch monk: foe 54 hits against the player's 5.
- Baize site fight: fought, floor ok.
- Deaf boss: void, because the coordinates were stale after the world move. solo1b replaced it.
- Twins and Wu site checks: void. Both stayed Idle with the player 144 studs off, probably AwaitingEntry or the fog gate. **Still open.**
- The video was void: the desktop recording was one frozen white frame. solo1b used Studio's own capture.

## agy critique (frame sheets, 16 Dec) and what I checked

agy scores: finisher 4/10 and 5/10, Alert walk 6/10, deaf boss 5/10. All four agree with the server readings where the event is in frame.

- **Real issue, confirmed by me on a 5 fps crop (clip 2.6-5.0 s):** the guard crouches through the finish, then stands **fully upright for about 0.5 s as "DEFEATED" shows**, then falls. That is the pose gap between the end of the victim's finisher and the knockout fall. Every finish that ends in a knockout shows it, and with "Kill outright" that is now every finish on an ordinary foe. **Not fixed: needs its own piece.**
- The "WHAT DEATH TAKES" card covers the centre while the player arrives (first frames, teleport only). Harness timing, not the finish.
- The "DEATHBLOW" and "DEFEATED" banners read faintly over light ground. A legibility point for the UI owner.
- agy's "white tether line" is the fate thread, a shipped feature. Not a bug.
- The Alert turn (0.1 s) and Baize's Phase A stillness are not visible at these frame rates (Baize is off frame in Phase A). The server readings above carry them.

## solo1d: filmed retake of the killing finish (16 Dec, 19:26–19:28)

Take claimed 19:26:17, released 19:28:39. Studio matched origin 7f0b5519 apart from BossAnimationRules, which is not combat's and was left unsynced. Nothing was synced or saved.

- **Reading:** the Unrelieved Guard (Ordinary) was finished at 3.4 studs. HP went 120 → 0 in the blow: Deathblow 120 at 0.13 s, KO at 1.75 s. Killed outright. Pass.
- **Film (clip `solo1d_finisher`, 30 fps; sheets in `Downloads/combat_solo1d_strips_2026-12-16`):** the stand-pop is still there. From about 3.40 to 3.70 s, as DEFEATED shows, the guard stands upright with its arms down, then kneels and falls. 0db8a1b4 did not fix it in Play. Fail.
- **agy (one run, 3/10):** saw the same upright frames. It also noted a fall that snaps with no settle, a camera cut mid-fall, small low-contrast DEATHBLOW/DEFEATED banners, a 1.5 s thrust hold with little impact effect, and the body dissolving about 1.5 s after the fall (EnemyDissolve, by design).
- **Cause (offline, not yet seen in Play):** the join to the Death clip relied on `Held`, and on the Death clip having a length at the KO frame. Either failing plays the fall from its standing first frame, and an unloaded clip shows the bare rig. 1fccccbc joins by the victim clip's key and holds the kneel while the clip loads. test_finisher_victim_pose cases D and E fail 4 without it and pass 16 with it. **Not seen in Play: needs another short filmed take.**
