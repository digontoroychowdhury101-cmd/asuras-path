# VFX audio plan

Owner: elevenlabs-sfx session. Written 8 Dec 2026, 19:32.

VFX_STANDARD.md rule 15 says every effect ships with matching sound and music. This file sets the rules and the budget for that work, and the way the sound plugs into the kit. The row-by-row list is agy's `specs/AUDIO_INVENTORY.md`: all 158 spec rows, their sound beats, a family per row, and whether each sound exists (`REUSE <Key>`) or is new. This plan uses its family codes (`F01` to `F14` base families, `E01` to `E06` element layers) and its row IDs (`B-x`, `P-x`). It does not repeat the inventory's tables. Where the two disagree, this file wins, and the differences are listed in section 7.

## 1. The gate proof: ColossalHammer (`B-5.4`)

The slam's sound is the template for every other move.

- **Videos:**
  - `work/vfx-audio/slam/ink_slam_v6_sound.mp4`: styl-vfx's v6 with the track muxed on.
  - `ink_slam_v5_sound.mp4`: the same mix on v5, for comparison.
- **Track:** `slam_v6.wav`, 48 kHz 24-bit. Contact is at 2.65 s, from styl-vfx's `ink_slam_v6.beats.json`. The impact is −8 dB RMS and the whole track −17.4 LUFS.
- **Video capture:** v6 refreshes its picture only about every 0.13 s, because Studio throttles an unfocused window. So the visible contact can be up to 0.13 s late against the true beat. The track follows the beats file's game-timeline times.
- **Sources:** 21 ElevenLabs SFX v3 takes (seven layers, three takes each, 132 credits) plus the CC0 `impact_big.wav`.
- **Masters:**
  - tracked: `outputs/research/sfx-auditions-2026-12/vfx/colossal_hammer/`, with `PROVENANCE.json` (prompts, generation ids, hashes) and `mix_slam.py`;
  - recovery copy: `assets/source/audio/vfx/colossal_hammer/`.
- **Status:** held from upload until the creator approves the gate. The takes were picked by measurement; nobody has listened to them yet.

Its layers follow `BOSSES.md` 5.4. Times are from contact.

| Time (s) | Layer | Take | Gain (dB) |
|---|---|---|---|
| −1.80 to −0.15 | Forge anvil ring, then a rising stone hum | `slam_gather_b` | −6 |
| −0.64 to −0.15 | Ember sparks crawling over the floor | `slam_crawl_b` | −16 |
| −0.48 to −0.15 | Hammer whoosh rising to its peak | `slam_whoosh_a` | −9 |
| −0.15 to −0.03 | Intake drop: the whole mix high-passed at 200 Hz and lowered 6 dB | (processing) | −6 |
| −0.01 | Dark aged-bronze bell crack (transient) | `slam_crack_c` | −3.5 |
| −0.03 | Stone floor boom (body) | `slam_boom_a` | −2.5 |
| 0.00 | `impact_big` punch (CC0) | `impact_big.wav` | −9 |
| +0.10 to +2.75 | Rock-ridge crackle rolling outward (tail) | `slam_wave_a` | −8 |
| +2.05 to +3.00 | Crest of the rumble: the wave passes under the camera at +2.23 s (beats `wave2`) | `slam_wave_b` | −5 |
| +2.40 to +3.70 | Dust settling and cooling ember ticks, gone by +3.70 s (beats `settle_end`) | `slam_settle_c` | −7 |

BOSSES.md 5.4 lets the settle run to +5.20 s. The game timeline clears the aftermath by +3.70 s, so the sound follows the picture.

The master runs through a soft tanh saturator (drive 1.8) and is normalised to −1 dBFS.

## 2. Families, spread and weight

### 2.1 Every hit has three layers

1. **Transient (0 to 30 ms).** It must still read through a 300 Hz high-pass, because phone and laptop speakers lose the body. Parry, dodge and hit timing ride on it.
2. **Body (30 to 250 ms).** This carries the weight. Weapon class sets its low end (section 2.3).
3. **Tail (0.15 to 2.5 s).** Ring, grit, wave or settle. Element layers (`E01` to `E06`) sit here, 3 to 6 dB under the transient, so an element never smears a timing cue.

The **intake drop** (a 40 to 150 ms high-passed dip just before contact) belongs only to `F06` slams and `F10` finishers. On light combos it would blur fast strings.

### 2.2 Spread on every play

Nothing plays twice the same.

- **Pitch:** each play picks a pitch at random inside the family's range (inventory section 3A), centred on the weapon's offset (section 2.3). `SpatialAudio.play` already jitters unlooped sounds by 0.95 to 1.05 when no pitch is passed. Kit cues always pass their own pitch, so tight families stay tight: `F14` chimes stay within 0.97 to 1.03, a 1 percent drift on each side.
- **Volume:** each play varies by ±1 dB (a factor of 0.89 to 1.12) around the family level.
- **Takes:**
  - Families that fire many times a second (`F01`, `F02`, `F04`) rotate through their takes and never play the same take twice running. They use the `SfxCues.pickStep` rule, which footsteps already use.
  - Sheet clips (several hits in one upload) play one slice at a time through `PlaybackRegion`, as `StepsStone` does.
- **Combo steps:** each step in a light combo raises the pitch by 0.02 (L1 +0.00 through L4 +0.06), so a string climbs without sounding like a different weapon.

### 2.3 Weapon weight

| Weapon (`PLAYER.md`) | Swing family | Pitch centre | Swing level | Contact body |
|---|---|---|---|---|
| Unarmed 3.1 | `F01` | 0.96 | 0.40 | `Blunt`, `GithubLightImpact` |
| Jian 3.2 | `F01` | 1.04 | 0.40 | `Flesh` |
| TwinDaggers 3.6 | `F01` | 1.08 | 0.35 | `Flesh`, lighter |
| WarFan 3.8 | `F01` | 1.08 | 0.35 | `Flesh` + wind tail |
| Catalyst 3.9 | `F01` + `E05` | 1.02 | 0.35 | `Blunt`, light |
| Dao 3.3 | `F02` | 1.00 | 0.50 | `Flesh` |
| Guandao 3.4 | `F02` | 0.94 | 0.55 | `Flesh` + shaft hum |
| ChainScythe 3.7 | `F02` + `F13` chain | 0.98 | 0.50 | `Flesh` |
| Prayer of the Defiled 3.10 | `F02` + `F14` bell | 0.96 | 0.50 | `Blunt` + bell tail |
| Heaven-Piercing Guandao 3.12 | `F02` + `E03` | 0.94 | 0.55 | `Flesh` + static tail |
| Odachi 3.5 | `F03` | 0.95 | 0.70 | `HeavyImpactArmour` |
| Calamity Bone Cleaver 3.11 | `F03` + `E06` | 0.90 | 0.75 | `GithubHeavyImpact` |
| IronBullMaul 3.13 (boss only) | `F03` | 0.85 | 0.85 | `F06` slam set |

- **Bosses:** a boss swing uses the family of its weapon, pitched 0.04 lower. Colossal bosses (Titan, Bull and the Wyrm's body) pitch `F06` between 0.85 and 0.92.
- **Player slams** sit between 0.98 and 1.04 so they never sound as big as a boss's.
- **Whiffs** follow the same three tiers (inventory gap `P-3.14.10`).

## 3. What exists and what is new

The inventory gives the full mapping. In summary:

- **Reuse:** `PresentationAssets.Audio` already registers 133 IDs (inventory section 1). Of those, 31 are voice lines; the others are effects, beds and themes. The inventory marks each row `REUSE <Key>` where one fits.
- **Upload, don't regenerate:** 18 takes are on disk but not uploaded:
  - the 7 Dec combat auditions;
  - the Skarn takes;
  - the S-01 thunder;
  - the two ossuary bells.

  They wait on the listening ranking. After that they are uploaded, not made again.
- **New:** 100 takes. 85 belong to base families, 15 to element layers. `build_skill_audio.py`'s synthesised `MendClick`, `MendHum`, `MendBloom` and `MendPulse` can cover two of them if uploaded.

## 4. Music

### 4.1 What plays today

`BossMusic.luau` looks in SoundService for `BossMusic_<bossId>`, and for `BossMusic_<bossId>_P2` when the intensity is 2 or more and `BossEncounterRules.nextPhaseToWarm` names a next phase.

Until 10 Dec no such tracks existed: the October records (ASSET_REQUIREMENTS row 25, FINAL_ACCEPTANCE A6) list them as missing, and every boss played the `BossDrone` loop on the Music bus, pitched to 1.12 in phase 2. The 11 loops of section 4.2 are now uploaded and wired as those Sounds (`assets/BOSS_MUSIC_UPLOADED.json`).

The overworld has three ElevenLabs Music v2.5 themes from 24 Nov (`ThemeDay`, `ThemeNight`, `ThemeVesperhold`; CREDITS.md, "Overworld score and night beds").

### 4.2 What is needed

The inventory (section 4B) lists the themes and their musical direction.

**Themes: 7, made with Music v2.5 in the creator's workspace**

- Six bosses: `BossMusic_GrandmasterShen`, `_VenerableBaize`, `_SlumberingTitan`, `_SovereignWu`, `_TwinSentinels`, `_AzureWyrm`.
- `BossMusic_Miniboss`, shared by the four minibosses.
- Lengths:
  - bosses: 120 s takes (Baize's came back at 110 s);
  - miniboss: 96 s;
  - made 9 Dec: the loop masters are a whole number of bars long, 69 to 110 s (`outputs/research/sfx-auditions-2026-12/music/`, `loops.json`).
- Seams: each wrap is scored against every bar change in its own take (chroma distance plus spectral flux, one beat either side). All 11 sit at or under the take's 75th percentile, so each wraps like an ordinary bar change. Shen, Wu, the Miniboss and Wu P2 start a few bars after the prompt's first section, where the music matches how the take ends. Baize P2 crossfades over one beat. This is measured, not heard; the creator's listen decides.
- Intros: every take's opening up to its loop start is a natural intro (`intro_end_s` in `loops.json`; 8 to 39 s). It is cut as `BossMusic_<Name>_intro.ogg` beside each loop master, with no fade, and it hands off to the loop at the same sample as the take. Play it once, then repeat the loop. A music upload is 11 intros plus 11 loops.
- Uploaded (creator's yes, 9 Dec 12:09): the 11 loops, 9 Dec 13:00, all Approved at the 13:03 Open Cloud readback. Ids are in `assets/BOSS_MUSIC_UPLOADED.json`. Each is a looped `Sound` in SoundService (`default.project.json`), named as `BossEncounterRules.scoreTracks` asks and set to the level in the table below; `tools/test_boss_music_ids.luau` pins them. The 11 intros are held for the audio quota: the ledgers show 83 audio uploads in the 30 days before, and an account that is not ID-verified gets 100 a month. Intro playback is Combat's (`BossMusic.luau`), on its after-reset list.

**Levels.** Every loop is brought to −16 LUFS, and phase-2 tracks to −15 LUFS so the phase change lifts. Set the gain on the `Sound`, not in the file. `Volume` is scaled from 0.38, BossMusic's current level, for a −16 LUFS track.

| Track | Loop (s) | Seam (percentile) | LUFS | Gain (dB) | `Sound.Volume` |
|---|---|---|---|---|---|
| `BossMusic_GrandmasterShen` | 105.0 | 19 | −14.3 | −1.7 | 0.314 |
| `BossMusic_SovereignWu` | 99.0 | 9 | −14.8 | −1.2 | 0.331 |
| `BossMusic_TwinSentinels` | 110.0 | 31 | −12.6 | −3.4 | 0.256 |
| `BossMusic_SlumberingTitan` | 101.2 | 70 | −11.9 | −4.1 | 0.237 |
| `BossMusic_VenerableBaize` | 96.0 | 68 | −16.8 | +0.8 | 0.415 |
| `BossMusic_AzureWyrm` | 103.1 | 27 | −12.9 | −3.1 | 0.266 |
| `BossMusic_Miniboss` | 69.3 | 14 | −19.2 | +3.2 | 0.551 |
| `BossMusic_GrandmasterShen_P2` | 107.5 | 2 | −12.2 | −2.8 (to −15) | 0.276 |
| `BossMusic_VenerableBaize_P2` | 108.0 | 56 | −11.4 | −3.6 (to −15) | 0.250 |
| `BossMusic_SovereignWu_P2` | 72.0 | 26 | −12.0 | −3.0 (to −15) | 0.269 |
| `BossMusic_TwinSentinels_P2` | 110.0 | 73 | −11.0 | −4.0 (to −15) | 0.240 |
- One take each. Music cost is too high for three takes; regenerate only the themes the creator rejects.

**Phase-2 variants: 4**

- `_P2` for Shen, Baize, Wu and the Twins' enrage.
- Each is 120 s long (made 9 Dec) and written as a variation of its phase-1 theme (same key and tempo family), so the switch at the phase change sounds like one piece.

**Stingers: 22, made with SFX v3, not Music**

- Groups:
  - 6 intros;
  - 4 phase changes or enrage;
  - 6 boss signatures;
  - 2 player ultimates;
  - 4 for deathblow, signature finisher, boss victory and miniboss reward.
- A stinger is a musical hit of 1.5 to 5 s. SFX v3 makes those at about a fifth of the Music rate, and three takes each still costs less than one Music take.
- The four reward and victory stingers replace the stock `HudKit.Sounds.Objective` calls the inventory lists.

**Timing.** A stinger's peak lands on its one-frame shape (inventory section 4C gives each shape and time).

- Each stinger master records `lead`, the seconds from the start of the file to its peak, measured from the waveform once it is generated.
- Made 9 Dec: 2 takes each, 416 credits (SFX v3 bills about 3.3 credits per second per take). Takes, picks and leads are in `outputs/research/sfx-auditions-2026-12/stingers/` (`leads.json`).
- SFX v3 mostly ignores a prompt's timed riser. Of the 18 stingers meant to build to a late hit, 5 picks do (Intro Shen 1.20 s, Intro Wu 0.70 s, Intro Twins 1.14 s, Phase Wu 0.58 s, Sig Baize 0.66 s). The other 13, both ultimates included, open on or near the hit, so they sync but carry no anticipation. The four victory and reward stingers open on the hit, as intended.
- The 11 short front-loaded picks (intros for Baize, Titan and Wyrm; phase changes for Shen and Baize; the Twins' enrage; signatures for Shen, Titan, Wu, Bull and Wyrm) also have a pre-roll version: a reversed swell of the take's own tail, then the prompt's silent gap, then the hit. These cost no credits and sit in `stingers/preroll/` beside the picks. Each has its own lead in `leads.json`. The creator picks one version per stinger, and any rejected pre-roll gets a riser retake.
- Supernova and Blazing Sun have joined versions (`stingers/joined/`, 66 credits for the risers). The generated risers peak early and fade, so each is handed over to a reversed swell of its hit's tail, which climbs to a 50 ms silent gap; the hit lands at 4.70 s and 5.10 s.
- **Wiring rule: no doubled build.** When a move's own sound already has a windup swell, its stinger plays the front-loaded pick, not the pre-roll. Sig_Bull is the case today: the ColossalHammer mix carries the windup and the quiet gap before contact.
- The cue fires at `shape time − lead`.
- The 2-frame cuts (`Kit.Flash` with `speedlines_radial`) get 40 to 50 ms of silence first: the theme ducks 12 dB for that gap, and the stinger's peak lands on frame 1.

**Code gaps, for Combat Systems.** These are not changes this session makes.

1. `BossEncounterRules.phasePrewarm` has no `TwinSentinels` entry, so `BossMusic_TwinSentinels_P2` would never play.
2. Minibosses never send `BossIntro`, so `BossMusic_Miniboss` needs an aggro hook (`B-8.5.3`).
3. `BossMusic` has no duck call for stingers.

## 5. Credits

The plan's balance is 12,559 used of 40,000, leaving 27,441, read at 19:28. The allowance resets on 14 Dec at 21:18 (AEDT). Every batch:

- stays inside the included credits;
- reads `account_get_usage` first;
- runs `estimate_only`;
- uses only the Starter connector, never the card.

`estimate_only` has quoted about three times what was finally billed for SFX v3, so the measured rates below are the ones to plan with.

**Rates**

- SFX v3: 3.3 credits per second of audio, measured on the slam batch (132 credits for 40.2 s).
- Music v2.5: 15 credits per second, measured on the 9 Dec themes (19,440 credits for 1,296 s). `estimate_only` quoted 25.

| Batch | Audio | Credits |
|---|---|---|
| Wu's 12 keys, plus FleshHitLight, FleshHitHeavy and CounterSting (22:00 batch) | about 135 s (3 takes) | 450 |
| 88 one-shot takes (new, three takes each, 1.5 s average) | 396 s | 1,310 |
| 12 sustained beds and loops (`F09`, frost bed, snow slide, dirt step sheet, mala set; two takes each, 8 s average) | 192 s | 630 |
| 22 stingers (SFX v3, three takes, 4 s average) | 264 s | 870 |
| 7 themes (Music v2.5, one take: 6 × 120 s + 96 s; made 9 Dec) | 816 s | 12,240 |
| 4 phase-2 variants (Music v2.5, one take, 120 s; made 9 Dec) | 480 s | 7,200 |
| **Total** | | **22,700** |

After the themes (9 Dec 01:31) the account read 32,444 of 40,000, leaving 7,556 until the 14 Dec reset. That covers the stingers (about 870) and keeps the 4,900 floor. Any retake before the reset is the orchestrator's call.

**Order of work**

1. The 22:00 batch.
2. Upload the slam once the gate is approved.
3. The SFX families: the most-used rows first (`F04`, `F01`, `F02`, `F05`, `F06`).
4. The stingers.
5. The themes, in this order: Twins (the proof boss), Shen, Baize, Wu, Titan, Wyrm, miniboss.
6. The phase-2 variants.

Anything not done before 14 Dec 21:18 moves to the new month rather than going over.

## 6. Wiring

### 6.1 Cue table

Sound joins the kit as data:

- `src/shared/VfxAudio.luau`: pure data with the same shape as `SfxCues`, so a Lune test can pin it.
- `src/client/Controllers/VfxAudioPlayer.luau`: plays the cues.

Each move's timeline in `KIT_API.md` gains `Kit.Sound` beats beside its visual primitives. They use the same clock: seconds from contact, or from release or event start, as in `BOSSES.md` and `PLAYER.md`.

```luau
export type SoundBeat = {
	t: number,                 -- seconds from contact (negative = windup)
	cue: string,               -- PresentationAssets.Audio key
	at: "Caster" | "Target" | "Impact" | "Listener", -- Listener = 2D on SoundService
	bus: "Effects" | "Music",  -- stingers use Music via Audio.group
	volume: number,            -- family level from section 2
	pitch: { number }?,        -- { min, max }; omitted = the family's range
	lead: number?,             -- stinger file start to its peak; the player subtracts it
	stopOn: { string }?,       -- events that cut this beat, e.g. { "Interrupted", "Staggered" }
}
```

ColossalHammer as it will ship:

```luau
VfxAudio.Moves.ColossalHammer = {
	{ t = -1.80, cue = "HammerSlamWindup", at = "Caster", bus = "Effects", volume = 0.9, stopOn = { "Interrupted", "Staggered" } },
	{ t = 0.00, cue = "HammerSlamImpact", at = "Impact", bus = "Effects", volume = 1.0 },
	{ t = 0.00, cue = "Stinger_Sig_Bull", at = "Listener", bus = "Music", volume = 0.7, lead = 0.15 },
}
```

### 6.2 Rules for the player and the test

- **Stems.** Each layered sound ships as two stems, split at contact:
  - The **windup stem** starts on the telegraph and stops if the move is cancelled, so an interrupted slam never booms.
  - The **impact stem** fires on the contact event itself, not on a timer, so lag or hit-stop never puts the boom off the hit.

  The gate mix splits at 0.00 s into `HammerSlamWindup` (1.80 s, intake drop included) and `HammerSlamImpact` (3.7 s).
- **Voices.** `Assets.Limits.Voices` is 32 for everything, speech included. A move may hold at most three voices at once: windup, impact and stinger. Layers beyond that are mixed into a stem, as the slam's eight layers are.
- **Buses.**
  - Effects bus: everything positional, with the rolloff `SpatialAudio` sets (7 to 120 studs). Boss slams and ultimates widen it to 300 studs.
  - Music bus: stingers, played 2D on SoundService and grouped with `Audio.group`.
  - Ambience bus: world beds only; no combat sound uses it.
- **Scheduling.** The player schedules beats with `task.delay` from the replicated telegraph start. A beat whose time has already passed when the event arrives (late join, packet delay) is skipped, not played late, unless it is a contact beat.
- **Test (`tools/test_vfx_audio.luau`).** It checks that:
  - every `cue` is a `PresentationAssets.Audio` key or listed in `VfxAudio.Pending`;
  - beats are sorted by `t`;
  - each `pitch` lies inside its family's range;
  - no move holds more than three voices at once;
  - each stinger's `lead` is at least 0 and shorter than its clip.

### 6.3 Who builds it

The cue table and the player are code, so they land through the normal review once the kit exists. styl-vfx owns `VfxKit`; this session owns the data and the masters. HitSurface and the CounterHit signal stay with Combat Systems, as agreed earlier.

## 7. Where this plan differs from the inventory

| Inventory says | This plan |
|---|---|
| 22 stingers in the music section, generator not named | Stingers come from SFX v3 (section 4.2). Music v2.5 is kept for the 11 themes and variants. |
| Light combo pitch steps +0.03 per index | +0.02 per index, capped at +0.06, so an L4 Guandao doesn't sound like a Dao. |
| Intake drop described for the proof slam | Limited to `F06` and `F10`; never on lights (section 2.1). |
| Element layers −3 to −6 dB | Kept, and placed only in the tail (section 2.1). |
| Spectacles play their layers as separate cues | Spectacles ship as a windup stem and an impact stem, with at most three voices per move (section 6.2). |
