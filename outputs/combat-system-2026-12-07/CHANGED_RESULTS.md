# Changed-build combat results (8 Dec 2026)

Studio captures of the Combat Systems branch with rule batches 1 to 7, beside the pre-change baseline in `BASELINE_RESULTS.md`.
Same probe, same two foes, same cells. The raw rows are in `changed-e9836b5/`.

## Labels

| Field | Value |
|---|---|
| Build | `claude/combat-systems-8be57a` @ `e9836b5` (batches 1 to 7 merged with mainline `4d3c2fa`), synced from a git-archive snapshot. 12 scripts differed from what Studio held |
| verify_all | clean on `26ca33c`, 06:30 to 06:36. `e9836b5` adds one docs commit to it |
| SourceDigest before Play (06:39:10 AEDT) | 391 scripts, 5,817,124 bytes, digest 1281001465 |
| SourceDigest after Play (07:07:45) | 391, 5,817,124, digest 1281001465. No drift |
| Encounters | B1 Oath-Bound Monk (Unarmed) and the Unrelieved Guard (Dao) at their posts, one foe at a time |
| Players | 1 (Part 1); 2 (Part 2, the duel) |
| Camera | not exercised in the batteries: the player's intents were pushed on the server |
| Input class | seeded (placement, Jian, heal, KO protection), server-timed (player intents at set leads before the foe's impact), live AI. The Hanging Palm rows force the monk's heavy |
| Graphics | Studio quality as found |
| Device | this Windows PC, Studio window focused |
| Load | Batteries 06:46:09 to 06:58:37 under `heavy.lock`, nothing else running: server heartbeat 60.0 Hz in 32 of 37 samples, lowest 54.6 (during terrain load). The Hanging Palm run (06:41:46 to 06:42:42) ran beside another session's verify_all: load-affected. The HUD look (07:05:49 to 07:07:05) ran with `heavy.lock` free |
| Play window | 06:39:29 to 07:07, one Play session |

Outcomes are decided on server ticks, so load can move the lead a press achieves (each row records it) but not which rule answers a contact.

## Part 1: single client

Counts are exchanges. Punish cells hold 36 each (12 in the battery, 24 in the supplement). No cell needed a nudge.

### Answer, then Light (lead 0.05 s requested)

| Answer | Monk: foe's attack | Monk: player's Light | Guard: foe's attack | Guard: player's Light |
|---|---|---|---|---|
| Deflect | DeflectSpark 36/36 (posture 8.0 on lights, 17.9 Heavy, 30.6 Art) | **Hit 36/36** (8.0, one 20.8) | DeflectSpark 35, Block 1 | **Hit 35** (8.0, one 26.0), whiff 1 |
| Sideways dash | Evade 36/36. Heavy and Art paid 6.0 stamina back; lights paid 0 | no contact 36/36 | Evade 22 (same payment), out of reach 14 | no contact 36/36 |
| Held guard | Block 34 (chip 0.2 to 0.7), GuardBreak 2 (Art, 67.2) | not taken 36/36 | Block 36 (chip 2.2 to 7.0) | not taken 31, Hit 2, Blocked 3 |
| Nothing | Hit 6/6 (3.6 light, 12.6 Heavy) | n/a | Hit 6/6 (7.6 to 9.3 lights, 18.7 Heavy) | n/a |

Against the baseline:

| Cell | Baseline `d619c37` | Changed `e9836b5` |
|---|---|---|
| Light after a deflect | blocked 71 of 72, 0.8 damage | hits 71 of 72, 8.0 damage or more |
| A dodged Heavy or Art | paid nothing | pays 6.0 stamina back, every time |
| A dodged light | paid nothing | pays nothing (by design: only committed attacks pay) |
| Light at the end of a dash | no contact 71 of 72 | no contact 72 of 72 |
| Light after a held guard | not taken 70 of 72 | not taken 67 of 72 |

Why the Light after a dash made no contact is not established. The probe presses it when the server's Dashing state ends, 0.22 s after the dash is granted. On the monk 24 of 36 whiffed with the foe 3.0 to 4.3 studs away at the press, and 12 found the player already in Hitstun from the monk's next blow. On the guard 27 whiffed at 5.5 to 7.7 studs and 9 were in Hitstun.
By the rules' timing the counter is in reach. Pressed 0.05 s before contact, the dash ends 0.17 s after it and a Jian light is active 0.10 s later; every committed move stays in its move for 0.30 to 0.58 s after contact (the elbow 0.333 s). Two things could make the Light miss, and neither was measured: a full dash carries the dodger 14 studs while the Jian reaches 7.5, and the probe pushes the dash on the server while the player's client moves the body, so the gap and aim it takes at the press may be stale. See "Open findings".

### Deflect by the lead achieved (all deflect rows)

| Lead achieved (s) | Monk | Guard |
|---|---|---|
| 0.150 | Block 2 | Block 2 |
| 0.100 | Deflect 2 | Block 4 |
| 0.083 | Deflect 8 | Deflect 2, Block 1 |
| 0.067 | Deflect 10 | Deflect 12, Block 1 |
| 0.050 | Deflect 23 | Deflect 33 |
| 0.033 | Deflect 16 | Deflect 10, Block 1 |
| 0.017 | Deflect 15 | Deflect 12 |
| 0.000 | Deflect 2 | none reached |

A single timed press reads as it did before: the window is unchanged.

### Dash by the lead achieved (all dash rows)

| Lead achieved (s) | Monk | Guard |
|---|---|---|
| 0.200 | Hit 2 | Hit 2 |
| 0.100 | none reached | Evade 3, Hit 4 |
| 0.083 | Evade 10 | Evade 1, Hit 1 |
| 0.050 | Evade 23 | Evade 18, out of reach 8 |
| 0.033 | Evade 13 | Evade 5, out of reach 6 |
| 0.017 | Evade 6 | Evade 6 |

### Deflect taps on a rhythm, 30 s beside the foe

| Rate | Monk, baseline | Monk, changed | Guard, baseline | Guard, changed |
|---|---|---|---|---|
| 2.9 a second (87 or 88 presses) | Deflect 24, Block 29, Hit 2 | Deflect 2, Block 30, GuardBreak 2, Hit 18 | Deflect 20, Block 37, Hit 5 | Deflect 2, Block 47, Hit 22 |
| 4.7 a second (142 or 143 presses) | Deflect 1, Hit 2 | Deflect 1, Block 35, GuardBreak 4, Hit 6, Evade 5 | Deflect 10, Block 53, Hit 0 | Block 73, Hit 1 |

Mashing at three a second deflected 44 contacts in the baseline and 4 here. It now takes a hit on about a third of contacts (40 of 123).
At 4.7 a second the guard hit only once in 74 contacts: the presses overlap into a near-continuous held guard, which blocks and takes chip but no longer deflects. That is the intended fallback, and it earns no opening.

### Dash travel

One forward dash from rest: 14.79 studs (monk station) and 14.22 studs (guard station), read 0.967 s after the dash began. Baseline 14.03 and 12.94, read the same way. The 0.967 s is the probe's sampling window, not the dash's length: the Dashing state lasts 0.22 s (`Movement.DashDuration`), with the first 0.10 s invulnerable.

### When the server reports contact

Every move showed the same pattern, in both foes:

| Outcome | Reported at | Elbow (0.283 s windup) | Dao heavy (0.333 s) | Hanging Palm (1.100 s) |
|---|---|---|---|---|
| Deflected or evaded | windup + 1 tick | 0.300 | 0.350 | 1.117 |
| Landed or blocked | windup + 0.05 s | 0.333 | 0.383 | 1.150 |

The 0.05 s on a landed hit is the hold that lets a late defence from a laggy client still count. A defended contact resolves on the first active tick.

### The monk's Hanging Palm (batch 7)

Nobody throws it until `WorldDefinitions` opts the monk in. For this check the probe set `HeavyMove` on a spawned monk and made it throw heavies only. The clip was not in the build, so there was nothing to watch; contact is read from server timing.

| Answer (6 each) | Foe's palm | Player's Light |
|---|---|---|
| Held guard | Block 6/6, chip 0.7, contact 1.150 s | not pressed |
| Deflect | DeflectSpark 6/6, posture 17.9, contact 1.117 s | Hit 6/6, 8.0 |
| Sideways dash | Evade 5 (paid 6.0), no contact 1 (gap 9.4) | see below |
| Nothing | Hit 6/6, 12.6, contact 1.150 s | not pressed |

Contact lands 1.100 s after the windup starts, as built (66 ticks).
The Light after the dash read "CounterHit" on 4 of 6 here, and on 3 of 3 in the HUD run. The rows do not say which rule made it a counter. By timing it is the dodge counter: the Light is active about 0.27 s after contact and the palm stays in its recovery for 0.45 s. But the probe throws the palm again as soon as the monk is idle, and a hit into that next windup is a counter-hit too.

### HUD cues (mainline `4d3c2fa`, game-ui-rebuild)

Client entered the world through Begin Journey and creation (Studio persistence is mocked). A per-frame watcher on the monk's plate ran for 75 s (4,501 frames, 60 fps) while the probe drove four palm deflects, three palm dodges and three ordinary deflects.

- **OPEN mark.** Shown after each deflect and each paid evade, for 0.17 to 0.27 s, then hidden. Seen 9 times.
- **Parry cue.** The ring turned gold 0.23 and 0.29 s before the deflect showed on the two palm throws that were timed (target 0.27 s: the 0.10 s window plus the 0.17 s lead). On the short lights the ring is gold almost from the start, since the whole windup is inside the cue.
- **Perilous ring.** Crimson on the monk's Art, turning gold 0.25 to 0.38 s later.
- **Clean evade callout.** "CLEAN EVADE · COUNTER" appeared on the palm dodges.

Not checked: whether "Guarding" hides while a fighter is Open, the armoured-contact text, and the look of the locked body turn (batch 6).

## Part 2: two players

The OmniPvP duel (B4): two local clients through `ExecuteMultiplayerTestAsync(2, {})`, a casual Promenade duel, production `ActionIntent` remotes, seeded placement and cues, no human input. Harness `2aa28d5`. Quiet window under `heavy.lock`, 07:08:24 to 07:14:41, nothing else running.

**Functional only, paging-bound.** Free memory fell to 16 MB during the changed-build duel (median 642 MB) and page-ins ran at a median 10,000 a second, up to 73,000. No timing from this part is evidence.

The changed build failed one check, so the same duel ran on mainline in the same turn (orchestrator, 03:42), which also restored Studio.

| Check | Changed `e9836b5` (07:08:41, 56 s) | Mainline `9cb9269` (07:12:57, 48 s) |
|---|---|---|
| Two clients boot, challenge and accept, countdown to Fighting | pass | pass |
| Aimed Jian light hits; the same light 35 degrees wide whiffs | pass | pass |
| Strike record replicated; a body spun mid-swing cannot hit behind | pass | pass |
| B dodges A's heavy, cued at the windup (3 tries) | **pass: evade 3 of 3, each paid 6.0** | **fail: hit 2 of 3**, evade 1, unpaid |
| B deflects A's heavy, cued at the windup (4 tries) | pass: deflect 2, hit 1, no contact 1 | pass: deflect 3, hit 1 |
| B's Light straight after its deflect (information) | hit 2 of 2 | guarded 3 of 3 |
| One air light only, then a landing recovery | **fail**: attacks 0, landing not owed | **fail**: the same reading |
| Totals | 12 of 13 | 11 of 13 |

- The air-light check fails the same way on both builds, so it is not from the rule batches. One air whiff was recorded each time, so the light did swing; the harness read the air counters 0.38 s after the jump was confirmed and may have read them after the landing cleared them. Old fault or harness timing: not settled.
- The dodge that mainline lost twice is the case the contact hold was built for: a dash pressed 0.16 s before impact by a real client.
- One deflect try on the changed build drew no contact event at all in 0.8 s. Not explained; one sample under paging.

After the second duel the harness was removed, Studio matched the `9cb9269` snapshot (0 scripts differ; 391 scripts, 5,802,309 bytes, digest 464608259 at 07:14:27), no QA object was left in the Edit model, and both Studio locks were released at 07:14:42. Nothing was saved.

## Open findings

1. **Whether the dodge counter can be reached in play is not settled.** Pressed when the dash state ends, the Light never landed after an ordinary move (0 of 72) and read as a counter-hit after the forced palm (7 of 9). The timing allows it (Part 1). The likely limits are distance (a 14-stud dash against a 7.5-stud reach) and a probe fault (a server-pushed dash on a body the client owns). Next: the probe records the gap and the foe's state when the Light goes active, and the duel has a real client press Light after its paid dodge. No rule changes before that.
   *Item 19, 8 Dec (single client, mainline `16063cb0`):* pressed at the dash's cancel point (0.132 s) instead, the Light counter-hit the forced palm 7 of 8 and the forced Dao heavy 5 of 8, and landed 8 of 8 on the guard's ordinary moves. So the timing works when the press is early. Distance is still unread: the probe's dash reaches the client about 0.23 s late, and both duels failed at the challenge step under paging. A candidate rule (a Light out of a paid dash becomes the running attack, side branch `57d9221b`) fired 15 of 15 and whiffed 15 of 15 in the same probe; it stays unmerged. Rows and limits: `item19-16063cb0/README.md`.
   *Item 19b, 8 Dec (two players, mainline `7b16b4a2`, paging-bound):* the duel ran (12 of 13 checks). B's dodge avoided A's heavy 3 of 3, each time by leaving its reach: the heavy whiffed, there was no Evade and nothing was paid, so the harness never pressed the Light after a paid dodge. The real-client gap is still unread. The harness now reads the Light after an unpaid dodge too. Rows: `item19b-7b16b4a2/README.md`.
   *Corrected 8 Dec, after the merge:* this finding first said the dash lasts 0.967 s and cancels at 0.58 s, so the window closes first. That figure was the probe's sampling window. The record also called the palm's counter-hits an artefact outright; that was not established.
2. **A dodged light pays nothing**, by design. If the creator wants every clean dodge to pay something, that is one line in `CombatSettings`.
3. **The palm hits for the same 12.6 as the elbow.** Only its timing was agreed. Whether a 1.1 s telegraph should hit harder is for the boss-storytelling owner.
4. **A deathblow leaves an unhurt ordinary foe at 40% health** (expansion loop, 8 Dec). Intended today and pinned by two suites; whether a finish should always fell an ordinary foe is for after the merge.
5. **A Light pressed at a foe out of a dash could miss inside its reach. Fixed offline (batch 9); not yet read in Studio.** The 19b clip's whiff had the foe 6.6 studs away when the Light went active, and a Jian light reaches 8.0. Cause, reproduced with the server's own aim, commit and sweep code (`tools/test_omni_combat.luau`, section 8c): a Light has no windup turn, so its line is fixed at the press, and the blade is swept from wherever the body is by the first active frame. A body carried 4.2 studs sideways during the 0.10 s windup sweeps a line 4 studs beside the foe. Standing still, the same press lands. The rule now, for a Light pressed out of a dash: the press notes the foe it is pointed at, and at the first active frame the line turns by the angle the body's own travel moved that spot through. Numbers and limits are in `VERIFICATION.md`, batch 9. Reach is unchanged.
6. **A Light could not touch a foe closer than about 3.2 studs. Fixed offline (batch 9); not yet read in Studio.** Found while reproducing finding 5, and it explains the expansion loop's item 18r (0 of 48 Lights pressed 2.5 studs from a knot captain made contact). The server sweeps the blade the clip shows, and a stepping clip carries the hilt well ahead of the root: the Jian light's blade runs from 4.2 to 7.6 studs out. Offline, a standing Light missed at 0.8, 1, 1.5, 2, 2.5 and 3 studs and landed from 3.5 to 9. The arm behind the blade is now swept as well, from the body to the hilt, so the Light lands from 1 stud out to its reach. This is also the likeliest reason the running-attack candidate (`57d9221b`) whiffed 15 of 15 in item 19: its blade starts 5.2 studs out and the foe stood about 4 away. That reading is inferred, not rerun. *Ruling on 18r (14:45):* the captains do not out-speed a Light. Their AI cannot deflect a Jian light thrown from neutral (it acts only on a press at least 0.25 s after the swing starts), a Guandao light is slower than a Jian light, and their poise armour (0.3) does not carry a swing through a Light. Run offline, the pre-batch-9 contact code misses a still foe at 2.5 studs at Scale 1.0 and 1.1 (contact begins at 3.00 and 2.90 studs). The captains are to be rerun on a build with batch 9, with the event kind and weapon logged.
7. **The 19b duel's deflect 0 of 4 reads as paging and timing, not a rule fault.** The four tries ended three different ways: hit, no contact event at all, a heavy that whiffed with no dodge, and hit. A rule fault would repeat one outcome. The harness cues B's press 0.09 s before the heavy's first active frame through a server-to-client-to-server round trip, and a press parries only a contact 0 to 0.10 s after it; page-ins ran at a median 41,744 a second with free memory at 0 MB. The dash cue in the same run (0.16 s lead) drew no invulnerable-frame evade in 3 tries either. The same harness on the same deflect code parried 3 of 4 on mainline and 2 of 4 on the changed build at 07:08 under lighter paging (Part 2), and the offline timing suites pass. The run did not record when the press reached the server, so this is inferred. The harness now writes `press=` (the press stamp against the first active frame) on every deflect row, so 19c gives the number.

## Not captured

- B2 (two attackers), B3 (Shen), B3b (camp captains).
- Ordinary keyboard and mouse input, camera locked and unlocked, strikes by direction, lock loss mid-swing, death and retry.
- Deflects needed to break posture, and the second dodge in a pulse train.
- The creator's five minutes on either build.
- Device checks on a gamepad. The phone checks are not owed: deferred with all mobile work (creator, 8 Dec 2026: "I don't think it's worth the effort to make this mobile compatible we will work on that months down the line").
