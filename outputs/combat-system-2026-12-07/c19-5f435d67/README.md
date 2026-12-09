# Studio turn c19: warnings and trails (19d), caster silhouette (19c), neutral lights on captains (18s)

9 December 2026, Combat Systems. Single client, focused, untimed. Nothing was saved or published. The two-player duel was not run.

## Build and ledger

- Place: Development `118614906972571`, as Wu's Twins upload left it: `5f435d67` plus Wu's unlanded Depart edits. A dry-run sync showed 8 scripts differing from `5f435d67` (WorldDefinitions, BossTypes, BossAttackCatalog, BossAnimationRules, BossRoster, BossMotion, BossAttackService, BossTactics). I synced nothing.
- Both studio.locks held 03:19:20 to 03:48:27, released as `studio.lock.released-8036ed34-c19-034827`. Play ran from 03:21:44 to about 03:48.
- SourceDigest before and after Play: 401 scripts, 5,966,277 bytes, digest 2067737451 (`logs/digest_before.txt`, `logs/digest_after.txt`). QA objects left in Edit: 0.
- The probes ran as inserted scripts, because `execute_luau` requires get their own module copies and cannot see the live services.

## 19d: boss warnings (the Slumbering Titan)

Server cues were logged by wrapping `Characters.Cue`; the client's rings were read from the parts under the camera (`logs/titan_cues.txt`, `logs/titan_rings.txt`).

| Move | Server Telegraph | What the client drew |
| --- | --- | --- |
| WorldTremor | `kind=Shockwave el=Earth r=240 lead=1.50`, one Telegraph (pulse 1) | 32 ring segments in (209,138,86) at the aim. Then BossHazard rings at the boss, two more 1.15 s apart, same colour |
| MagmaWake | `kind=Ritual el=Magma r=135 lead=2.00` at the arena centre | A ring in (255,176,102) at the centre, then a disc of r=135 in the same colour |
| CryptHand | `kind=PerilousGrab r=22 lead=1.60`, no element | A ring in the default red (220,35,52) |
| Dao_Heavy, Dao_Art (captain's guards, during 18s) | `kind=WeaponCut class=Heavy arc=110/180`, 10 Telegraphs | No ring, as designed for a cut under 360 degrees |

Element colours and placement match the server cue on every row read. WorldTremor's later pulses send no Telegraph of their own; the later rings come from the BossHazard.

**Finding: the Titan's warnings are drawn under the floor.** Every ring was at Y 0.0 to 0.3. The hall floor is at Y 154 and the Titan's root at Y 163.5, so the rings sit about 154 studs below the player and cannot be seen. The cause is in `BossAttackService.luau:189`: `rootY` is `boss.Spawn.Y` only when the boss has a Summons or Court gate, and otherwise 3. The Titan's site has no gate. Correction, 9 Dec 11:00: I first wrote that hits still land, but the player was at 1 HP under KO protection, so that was never shown. The hazard code measures a player's height from the same wrong floor (`altitude <= Height` in BossHazards), so WorldTremor and MagmaWake could not hit anyone in the hall; only CryptHand, which measures from his body, could. Fixed in `fightFloor` (see VERIFICATION, "The floor a boss fights on"). For the recording only, an inserted script rewrote `y` on Telegraph and BossHazard cues to the player's floor (`logs/titan_cues2.txt`, `logs/titan_rings2.txt`); those rows are seeded and prove only colour and shape. The fix waits for Wu's 48b, because the orchestrator asked Combat to stay off BossAttackService until it lands.

Not read: thrust, lane and thrown-wave warnings, and ShockwaveLock. None occurred in this turn.

## 19d: weapon trails

Beams under `Workspace.AsuraStrikeArcs`, four lights with each weapon (`logs/trails_srv.txt`, `logs/trails_seen.txt`).

| Weapon | Beams seen | Colour, start to end |
| --- | --- | --- |
| TwinDaggers | 12 | (255,255,255) to (139,66,221) |
| Catalyst | 32 | (255,255,255) to (83,241,208) |

The weapon was restored to Jian afterwards.

## 19c: caster silhouette (Blazing Sun)

Cast through `SpellRules.begin`: startup 5.10 s, total 10.45 s, mock persistence (`logs/sun_cast.txt`). The ViewportFrame under `PlayerGui.AsuraFireCanvas` held 58 parts; the worst gap to the caster's own part was 0.455 studs (Brow); 0 constraints left and 0 unanchored parts, so the pose is held (`logs/sun_sil.txt`).

The silhouette is drawn for the local caster only (`FireCanvas.emerge` under `if cast.Own`). No foe or other player gets one, so the NPC half of this item does not apply.

Not run: the two-player duel (Light after an unpaid dodge, `press=` on deflect rows). It needs a quiet heavy.lock hold of about 8 minutes.

## 18s: neutral lights on captains, Jian held

Scratch copies of the captain probes with `CAPTAIN_OPENING = "Open"` (the mainline probes use `"Recovery"`), logging the weapon, the player's state and every strike row.

| Probe | Result | Captain or quartermaster |
| --- | --- | --- |
| m1_04 Salt Road | 28 PASS, 0 FAIL (rerun with rows: 27, 0) | knots 2, 1, KO on attempt 1 of 3 |
| m1_05 Stair deserters | 40 PASS, 0 FAIL | knots 2, 1, KO on attempt 1 of 3 |
| m1_06 Ledger, door 1 | 13 PASS, 1 FAIL | knots 2, 1, KO on attempt 1 of 3 |

Every Light from 2.5 studs made contact on its first strike: `P>F Hit@+0.09` to `+0.15`, or `F:Blocking@+0.03 P>F Block@+0.10`, and one `CounterHit@+0.10` on a quartermaster caught between Recovery and Startup. This agrees with the 18r ruling: the earlier 0 of 48 came from the point-blank geometry that batch 9 fixed.

The one FAIL in m1_06 is "the objective tracker shows step 1". It is a HUD check, not a combat row, and belongs to the expansion loop.

## The Titan's walk, measured for the Titan session

74 s at 60.0 Heartbeats a second (`logs/titan_track_server2.txt`, `logs/titan_track_client2.txt`). The player moved round him every 10 s.

- Server root: speed while moving p50 16.9, p90 17.1, max 17.3 studs/s over 0.25 s windows (cap 17). Fastest turn 100 degrees a second over 1 s, 107 over 0.25 s (limit 100). The root was never anchored and AutoRotate was never on.
- After each Ritual and WorldTremor exit he turned about 140 degrees in 1.5 s, at 101 degrees a second (109 once, in the fastest 0.2 s). The exit obeys the turn limit; it does not snap.
- Client copy: the root's position changed on 325 of 763 moving frames (25.6 changes a second), step p50 0.566, max 3.682 studs, longest unchanged run 21 frames.
- A comparison foe (Grave-Robber Digger, scale 1, server-owned): the client saw changes on 73 of 382 moving frames (11.5 a second), longest unchanged run 23 frames (`logs/mob_walk_server.txt`, `logs/mob_track_client.txt`).

So the server root obeys both limits, and the stepping is how this Studio client receives every server-owned NPC root. It is not particular to the Titan or to turning. A live server was not measured. Smoothing belongs on the client's visual, which the animation owners hold.

## Video and the agy critique

Eight clips were recorded (`titan1` to `titan5`, `trails`, `sun`, and one per probe). They stay on this PC and are not committed. The stills checked showed no account name; the name tag and player list were off. agy stalled on the mp4 files three times, so its critique covers two frame strips only (the end of the m1_05 fight and six seconds of the Titan), with no audio. It is in `agy_critique.md` beside this file, with my check of each point. It saw no swing, so the strike rows above are not confirmed by video.
