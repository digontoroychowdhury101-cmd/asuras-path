# Prompt sheets: Drust Phase 2 and the Stormcrowned bloodline look

Written 20 Dec 2026, 19:29. These are prompt sheets only. Nothing here has been generated or uploaded. Generation waits for the creator's yes. For Drust it also waits for his look gate (`work/titan_v/DRUST_P2_PROPOSAL.md`, "No sound until the look gate passes"). Stormcrowned waits for its round 6+ visuals.

**Rules for every row** (in addition to the rules in `PROMPT_SHEETS.md`):
- Use the b76f1136 Starter connector only. Read `account_get_usage` before each batch. Stay inside the included characters, with no overage and no top-ups.
- **Credits.** The `PROMPT_SHEETS.md` convention is about 3.3 credits a second, so a 1 s take costs about 3. A credit cell here is credits per take times takes. A short sound gets 3 takes and a loop gets 2.
- **Prompt influence.** Use 0.5. A loop gets 0.6, as in the court veil set (§42).
- **Attack onset.** An attack one-shot must start within 50 ms. Trim any take whose onset is over 50 ms before the ask (attack SFX onset rule, 19 Dec).
- **Format.** Mono. Level one-shots to -18 LUFS (hits) or -24 LUFS (the quiet class), with a peak of -3 dBTP or less. Level loops to -24 LUFS at the file, then lower them in game with Volume. Make a `_phone` pass as well (§13).
- **Content.** SFX have no voices and no music. Loops are seamless and about 4 s long. Check the seam over four plays.
- agy-worker ranks every set blind beside the measured picks. No sound may borrow a threat mark (Bell, ShenJadeChime, BasinGong, TelegraphDeflect).

---

## Sheet 1. Drust Phase 2 (VenerableBaize)

**Source.** The source is the rev 3 proposal (`work/titan_v/DRUST_P2_PROPOSAL.md`), approved in direction by the orchestrator on 20 Dec (STATUS_BOARD 10:41 and 10:54). The sfx feasibility reply is in `work/titan_v/DRUST_P2_FEASIBILITY.md`. Phase 2 has:
- the transition, **Rime Unsealed** (2.8 s);
- three moves: **Rime Roar**, **Rime Lances** and **Rime Bloom**;
- a crystal-core look for the whole phase.

Character (BOSS_SHEETS §3, SFX_AUDITIONS §15): starved, hoarse and devoted. He is never a wolf, a stock lion or a dragon. P2 sounds are crimson rime and crystal: glassy, grinding and cold. No sound is blue-bright or sci-fi.

**What the code calls today.** Phase 2 still runs phase 1's moves (`BossRoster.luau:62` passes no `unboundMoves`; `BossAttackCatalog.Baize` has MeteorPounce, FeralClaws and RidgeMaw). Every Drust key the code calls today already has an id in `PresentationAssets.luau:136-161`, so no called key is missing a sound. Every row below is a **new key that nothing calls yet**:
- **Move keys** follow GameFeel's chain `Swing_<Actor>_<Move>` (`GameFeelController.luau:219`). They play once the moves exist in `BossAttackCatalog`.
- **Beat keys** follow the house `Drust_<Cue>` form. They need wiring by the owners named in the proposal: Combat for the moves, Titan and styl-vfx for the transition and hazard beats.

### Already have a sound (no new generation)

| Key | Id in PresentationAssets | Note |
|---|---|---|
| `Drust_HitHissP2` | 77024837227374 | P2 hit (BossVoiceCues `Hit:2`); creator's yes 19 Dec |
| `Swing_VenerableBaize_MeteorPounce` | 101423138854409 | plays in both phases |
| `Swing_VenerableBaize_RidgeMaw` | 110619763184629 | plays in both phases |
| `Swing_VenerableBaize_FeralClaws` | 96296948195883 | plays in both phases |
| `Drust_RoarCrimson` | 121273682210071 | Phase cue. Also the transition roar at 2.45 s. Rime Roar reuses it (feasibility reply) |
| `Drust_RoarWake`, `_Hiss`, `_Huff`, `_Rumble`, `_Click`, `_Call`, `_Breath`, `DrustPaw` | uploaded | Intro, hit, taunts, defeat, victory, paws |
| `Stinger_Phase_Baize`, `Stinger_Sig_Baize` | uploaded | Music stingers, out of scope |
| `Swing_VenerableBaize_RimeRoar` | **reuse `Drust_RoarCrimson`'s asset** | Register the same id, or play it about 1 semitone lower in code. 0 credits. The roar now plays twice in the transition (Phase cue at t=0 and the wave at 2.45 s). sfx's reply keeps the 2.45 s one, so this waits for gate 4 timing. |

### New keys

| Key | What it is for | Prompt | Length | Influence | Takes | Credits |
|---|---|---|---|---|---|---|
| `Drust_RimeClimb` | Transition 0-0.56 s: crimson rime climbs his legs as he sinks onto his forepaws. Quiet class, -24. | crimson frost creeping fast up a huge beast's legs, a dry crystalline crackle and fine ice ticking as it spreads, close, low and quiet, building slightly, mono. No roar, no voice, no music. | 1.5 s | 0.5 | 3 | 5 x 3 = 15 |
| `Drust_RimeTear` | Transition 0.99-1.19 s: the crust bursts and crystal growths tear through the hide | a thick crust of ice splitting open and jagged crystal growths grinding up through fur and hide, a hard glassy crack that starts at once, then a heavy grinding tear, close, mono. No roar, no voice, no music. | 1.2 s | 0.5 | 3 | 4 x 3 = 12 |
| `Drust_PawSlam` | Transition 1.55 s: forepaws slam and ice webs out. Attack class: onset within 50 ms, -18. | two huge forepaws slamming onto frozen stone, a heavy dull impact on the first frame with ice cracking outward in a quick web, glassy splinters, mono. No boom, no roar, no voice, no music. | 1.0 s | 0.5 | 3 | 3 x 3 = 9 |
| `Drust_RimeWave` | Transition 2.45 s: the crimson rime stain spreads to radius 32, under RoarCrimson | a wave of frost racing outward across stone, a fast rushing hiss of crystals forming with a brittle crackling edge, fading as it spreads, mono. No roar, no voice, no music. | 2.0 s | 0.5 | 3 | 7 x 3 = 21 |
| `Drust_CoreHum` | P2 idle loop: the crystal cores, played low under the P2 score (feasibility: about -28 in game) | a very faint low hum of resonating crystal with an occasional soft glassy tick, cold and close, steady, mono, seamless loop. No bell ring, no voice, no music. | 4 s, loop | 0.6 | 2 | 13 x 2 = 26 |
| `Drust_RingThump` | Rime Roar: one thump per ring (3 rings, 1.0 s apart); code pitches each ring about ±1 semitone. Onset within 50 ms. | one deep muffled thump of a shockwave rolling over frozen ground, a short heavy pulse with a brittle ice rattle on its tail, mono. No boom, no roar, no voice, no music. | 0.8 s | 0.5 | 3 | 3 x 3 = 9 |
| `Swing_VenerableBaize_RimeLances` | Rime Lances: the paw rake that sends three crack runs across the floor. FrostmereIceCrack is a stand-in until then. | a heavy claw raking across ice, then cracks splitting fast across a frozen floor away from the listener, a sharp tearing crackle racing outward, mono. No roar, no voice, no music. | 1.5 s | 0.5 | 3 | 5 x 3 = 15 |
| `Drust_LanceEruption` | Rime Lances: crystal blades erupt along each lane. Attack class, onset within 50 ms. | jagged crystal blades bursting up out of frozen ground, a hard glassy crunch on the first frame and a short scrape of ice, mono. No boom, no voice, no music. | 1.0 s | 0.5 | 3 | 3 x 3 = 9 |
| `Drust_LanceShatter` | Rime Lances: the blades shatter as they fade (about 0.6 s after the eruption) | standing crystal blades shattering, a bright brittle break into falling ice fragments, short and clean, mono. No bell ring, no voice, no music. | 0.8 s | 0.5 | 3 | 3 x 3 = 9 |
| `Swing_VenerableBaize_RimeBloom` | Rime Bloom: the 1.4 s shudder, then four crystals flung onto the marked spots | a huge beast shuddering, crystals cracking loose from its hide, then four heavy shards flung through the air in a quick whooshing spread, mono. No roar, no voice, no music. | 1.0 s | 0.5 | 3 | 3 x 3 = 9 |
| `Drust_BloomPlant` | Rime Bloom: each crystal lands and plants on its spot | one heavy crystal shard spiking down into frozen stone, a short hard glassy thunk, mono. No voice, no music. | 0.6 s | 0.5 | 3 | 3 x 3 = 9 |
| `Drust_BloomBurst` | Rime Bloom: each spot bursts (1.0 s centre, 1.3 s the three outer). Attack class, onset within 50 ms. There is no screen flash, so the sound carries the hit. | a planted crystal bursting apart, an immediate sharp glassy explosion with ice shards spraying outward and a short cold hiss, mono. No boom, no voice, no music. | 1.0 s | 0.5 | 3 | 3 x 3 = 9 |

**Levels.** Use the quiet class (-24) for RimeClimb, RimeWave, BloomPlant and LanceShatter. Use -18 for PawSlam, RimeTear, RingThump, LanceEruption, BloomBurst and both Swing keys. CoreHum is a loop: level it to -24 at the file and play it low in game.

**Order.** Transition first (Climb, Tear, Slam, Wave). Then the three moves, then CoreHum.

**Totals, sheet 1.** The sheet has 12 new keys. Rime Roar takes RoarCrimson's id, and 8 other P2-relevant keys already have sounds. Takes: 11 x 3 + 1 x 2 = **35 takes**. Credits: **about 152** at the house rate.

The earlier figure of about 550 came from the feasibility reply. It priced about 12 credits a take and added redos. The house rate has held: §16's set billed 226 against a 687 estimate. Keep about 150 more in reserve for one redo round.

---

## Sheet 2. Stormcrowned (bloodline look, cosmetic only)

**Source.** The look lives in `BloodlineLooks.luau` on `styl-vfx/bloodline-looks`, at lines 172-330, and has three parts:
- the arc crown on the head: present at rest, full in combat, and an arc jumps on each swing;
- lightning filaments over the weapon trail;
- a rising thunder column finisher, 72 studs tall, that rises in 0.22 s and lasts 2.4 s.

Its rule entry is `Stormcrowned = { Rarity = "Legendary", Trigger = "Finisher", Draft = true }` (`src/shared/BloodlineRules.luau:43`). The code names three sounds:
- `CrownHum`, played as `sound(..., head.Position, 0.3)` on entering combat (line 291);
- `Crack` at the column base (line 327);
- `Roll` 30 studs up, at Volume 0.8 (line 328).

The weapon filament has no sound key, so nothing is written for it. The board says: violet-white over violet-black is allowed (18:28). The look must never be cartoonish. Round 6 failed, and its visuals are being rethought.

**Loops.** CrownHum is a loop, per the brief. Crack and Roll are one-shots, since the column is a single 2.4 s event.

**Fix needed before CrownHum ships.** The branch plays CrownHum through `sound()`, which is a one-shot `Audio.at`, not through `bed()`. As written it would play once at combat entry. To loop it while the crown is up in combat, styl-vfx must switch that line to `bed("Bloodline_Stormcrowned_CrownHum", head, 0.3)` and stop it when combat ends, the way Ashpalm's Smoulder works.

**How it differs from Skarn's thunder** (`Skarn_BoltStrike` family, §20):
- Skarn's sound is a real mountain storm, dry and huge: a sky-scale crack, a natural thunder roll and a hiss tail, from a 55-stud dragon.
- Stormcrowned is a personal effect at human scale.
  - The crack is a tight, close electric snap with a glassy, sizzling upper edge. It has no sky-scale crack.
  - The roll rises and thins upward and is gone in about 2.4 s.
  - Neither sound has a low thunder tail, and nothing sits under about 80 Hz. That keeps it out of combat's low end. High-pass at 80 Hz before levelling.
- So a player can tell a cosmetic finisher from a Skarn bolt that will hurt them.

| Key | What it is for | Prompt | Length | Influence | Takes | Credits |
|---|---|---|---|---|---|---|
| `Bloodline_Stormcrowned_CrownHum` | Crown loop in combat. Faint, rides the head; -24 at the file, Volume 0.3 in code. | a faint close electric hum of a small crackling arc, a thin airy buzz of static with soft irregular fizzing ticks, slightly unsteady, light and high, mono, seamless loop. No low rumble, no thunder, no bell, no voice, no music. | 4 s, loop | 0.6 | 2 | 13 x 2 = 26 |
| `Bloodline_Stormcrowned_Crack` | Finisher: the column strikes up from the ground. Attack class: onset within 50 ms, -18. | one tight close lightning snap on the first frame, a sharp electric crack with a bright glassy sizzle, very short, human scale, then a quick rising whoosh of crackle, mono. No boom, no deep thunder, no sub bass, no voice, no music. | 1.0 s | 0.5 | 3 | 3 x 3 = 9 |
| `Bloodline_Stormcrowned_Roll` | Finisher: the column's rumble, played 30 studs up while the column stands (2.4 s). Quiet class, -24. | a short crackling roll of electricity travelling upward and thinning away into the air, a dry mid-range rumble with fizzing sparks, no low thunder tail, gone in two seconds, mono. No boom, no sub bass, no voice, no music. | 2.5 s | 0.5 | 3 | 8 x 3 = 24 |

**Totals, sheet 2.** 3 keys, **8 takes**, **about 59 credits**.

---

**Both sheets.** 15 new keys, 43 takes, about 211 credits at the house rate. None of it is spent until the creator says yes.
