# SFX auditions, December 2026

**Status, 8 Dec 2026 (01:40 AEDT).**
- 10 sounds, 27 takes: generated, measured, trimmed, levelled and encoded.
- **Uploaded:** the 5 picks with no open listening question (section 8), after the creator's yes. Ids are in `assets/SFX_AUDITIONS_UPLOADED.json`.
- **Not wired.** Combat Systems answered the timing questions on 8 Dec (section 7); the wiring is next.
- **Waiting for the listening ranking:** the deflect pool, guard break, perilous and clear cues and the boss slam. Their picks in section 5 come from measurements only. agy-worker ranks the takes by ear after its quota returns (about 22:00, 8 Dec), and the creator has the final say.

**Owner.** elevenlabs-sfx (`local_2c2b9e64-dc0c-4c79-9c41-a83a35898387`), the sound-effects chat in `outputs/orchestration/ROSTER_2026-12-07.md`.

**Listen.** Open [auditions/index.html](auditions/index.html) in a browser. Each file plays there, and loops repeat so the seam can be heard.

| Path | What |
|---|---|
| `raw/` | The 27 takes as ElevenLabs sent them (MP3, 128 kbps, 44.1 kHz stereo). |
| `auditions/*.ogg` | Processed one-shots (mono), footstep sheets (mono) and wind loops (stereo): gapless Ogg Vorbis, 44.1 kHz. |
| `auditions/steps/` | The 23 single footsteps cut from the sheets. |
| `auditions/manifest.csv` | One row per file: every measurement below, plus the source, generation id and sha256. |
| `auditions/metrics.json` | Everything in the manifest, plus each footstep take's step list and the reason for every dropped step. |
| `scripts/process_auditions.py` | The processing script. Section 11 has the command. |

**Next to generate (14 Dec reset):** [PROMPT_SHEETS.md](PROMPT_SHEETS.md) holds the ready prompts for hits per weapon, enemy and guard sounds, boss voices and the remaining coverage gaps.

## 1. Budget

- **Account.** ElevenLabs Starter, the account with a commercial licence (see `outputs/research/asuras-path-development/audio.md` section 8).
- **Usage.** I read the usage before and after the run. The counter went from 11,533 to 11,759 of 40,000, so this set cost **226 credits**. The estimate had said 687.
- **Opening-voice reconciliation.** The opening-voice record (`outputs/research/opening-voice/OPENING_VO.md:84`) reads 11,129 before and 11,759 after, and it cannot place a 226-credit gap. My before-reading, 11,533, is its 11,129 plus its listed 404. So that gap is this set, not an under-count.
- **Overage.** $0. The quota resets about 14 Dec 2026, 21:18 AEDT.
- **Rate.** About 3.3 credits per second of audio, so a 1 s take costs 3 credits and a 10 s loop costs 33.
- **Free tier.** I did not use the free-tier connector.

## 2. Audit and gap list

I audited these before generating anything:
- `outputs/research/asuras-path-development/audio/` (sfx, ambience, auditions, normalised);
- the audio registries (`assets/OVERWORLD_AUDIO_UPLOADED.json`, `assets/RD_SLICE_AUDIO_UPLOADED.json`);
- `src/shared/PresentationAssets.luau` (124 `Audio` keys) and every `Audio.play` / `Audio.at` / `playSlice` site.

| # | Gap | Today in game | Priority |
|---|---|---|---|
| 1 | Deflect variety | One clip, `Deflect`, plays on every parry (`GameFeelController.luau:211`) | P0 |
| 2 | Guard break | Reuses the block clip `BladeClash` (`GameFeelController.luau:31`) | P0 |
| 3 | Footsteps on stone | No footstep sound anywhere in `src/` | P0 |
| 4 | Footsteps on snow | Same | P0 |
| 5 | Deathblow | Counts as damage, so it gets the generic hit under the DEATHBLOW callout (`GameFeelController.luau:185`) | P1 |
| 6 | Heavy boss impact | A pitched CC0 `GithubHeavyImpact` (`GameFeelController.luau:275`) | P1 |
| 7–9 | Telegraph cues | The three threat marks borrow world sounds: `Bell`, `ShenJadeChime`, `BasinGong` (`ThreatCode.luau:22-24`) | P1 |
| 10 | Storm-height wind | `MountainAscent` uses `AshenStairWind` (`SoundscapeController.luau:49`) | P2 |

**Do not regenerate.** These exist already:
- the S-01 thunder, crow caw and draught (v1–v4);
- both ossuary bells (great bell v3b, and the mourning bell derived from it);
- `mountain_wind_loop` and the arid-basin beds.

The bells are made but not uploaded.

**Not in this round:**
- dodge, roll and landing (next wave);
- boss vocals (they border on voice, so they need an owner's call);
- UI cues (the UI rebuild owns them);
- townsfolk barks (the opening-voice chat).

**Side finding.** `default.project.json` overrides `VesperTimber` and `VesperRaven` with `rbxassetid://9120839010` and `rbxassetid://9118066014`. Neither id is in our registries. Not changed here.

## 3. Prompts and takes

All takes come from flow `R8vGrGIgua61WFlycjGH`, model `eleven_text_to_sound_v3`, generated 7 Dec 2026 between 12:16 and 12:17 UTC. Every prompt ends with a "no voices, no music" clause, so the model adds no speech or score.

| # | Sound | Prompt | Length, prompt influence | Takes (generation id) | Credits per take |
|---|---|---|---|---|---|
| 01 | Deflect pool | Sword parry: a steel blade glances off another steel blade, sharp bright metallic ting with a short clean ring, close-mic, dry. No voices, no music. | 1.0 s, 0.5 | a `p6uHdsBikDXJRJJXzzl0`, b `RLP0EtvXY3XK9GjnFOfD`, c `GscBU24dxO2wN60BHb1H` | 3 |
| 02 | Guard break | Heavy blow batters a raised sword aside: harsh steel crack, the blocking blade knocked away with a ringing wobble, a heavy thud underneath, close-mic, dry. No voices, no music. | 1.5 s, 0.5 | a `GP4JW73w0GfbsS7mgr0q`, b `DK9Vxkz4AHzuWV45IfJu`, c `8PrvBXZZLNRpIaYttRbL` | 5 |
| 03 | Footsteps, stone | Footsteps of one person in leather boots walking on stone flagstones, six evenly spaced steps, steady pace, close-mic, dry. No voices, no music. | 4 s, 0.6 | a `HOOhw3jHgQwbrBXJsZY8`, b `sZrfoaL2Kb2XvXhSPraH` | 13 |
| 04 | Footsteps, snow | Footsteps of one person in leather boots walking through fresh snow, crisp crunch on each step, six evenly spaced steps, steady pace, close-mic, dry. No wind, no voices, no music. | 4 s, 0.6 | a `W8mp6svbljBvsGLLKT35`, b `tBq70CkrsJK8Ek8lv6vi` | 13 |
| 05 | Deathblow | Finishing sword thrust driven through armour into a body: sharp steel stab, wet flesh, armour crunch, deep heavy boom, short tail, close-mic. No voices, no screams, no music. | 2 s, 0.5 | a `dg9R3ftuu5HbwVeHsXjx`, b `24k20Y8c2XAP1GTVyDog`, c `i92IVilIjXyB8nQfrJaE` | 7 |
| 06 | Boss heavy slam | Colossal stone fist slams into rocky ground: deep sub-bass boom, cracking rock, gravel and debris scattering, short low rumble tail, dry. No voices, no music. | 3 s, 0.5 | a `h78eQ2lKMGAdnD9SatCh`, b `9THftAPYQ4r2Q3LPI6aD`, c `qk7T5mouAIexZQP7VSJ5` | 10 |
| 07 | Telegraph: deflect | Single quick blade shing: one clean bright metallic ring, high and short, light shimmer tail, dry. No voices, no music. | 1.0 s, 0.5 | a `U0666UkcILJHSUUCWquZ`, b `4sgfHlSg3ZedsYBVZPPF`, c `bNmKsJfBMLM4E1PZZH77` | 3 |
| 08 | Telegraph: perilous (the Dodge mark) | Urgent warning hit: a sharp struck bronze plate with a fast rising dissonant metallic screech, tense, one hit, dry. No voices, no music. | 1.2 s, 0.5 | a `wNqTMfAucPMrWOl5SvnS`, b `bCLkP0jklYVwdPc1HIeg`, c `mH1cVg7MwUPRX76VkaDz` | 4 |
| 09 | Telegraph: clear | Deep low warning thrum: one heavy war drum hit with a swelling sub-bass rumble beneath, ominous, dry. No voices, no music. | 1.2 s, 0.5 | a `lZdZ82b39m2PVAZWckt7`, b `3jFFpPuvThL18QsOFCUt`, c `lwSXsKETm9abGL4l9oVU` | 4 |
| 10 | Storm-height wind loop | Howling high-altitude storm wind over a bare mountain summit, strong steady gale with slow surging gusts and a low moaning whistle. No rain, no thunder, no voices, no music. | 10 s, 0.4, loop on | a `nqTvC0l5rn73lCXa7kLX`, b `AmUg8jnVgLjq2mdBLZ4U` | 33 |

## 4. Processing

The script is `scripts/process_auditions.py`. Its levels follow `audio.md` section 7, the same rules the 2 Dec uploads followed.

- **Combat hits and telegraphs:**
  - a 30 Hz high-pass;
  - mono;
  - trimmed: 5 ms before the onset, to where the tail reaches -60 dB, with a 1–2 ms fade in;
  - **-18 LUFS integrated**, true peak at or under **-3 dBTP**.
- **Footsteps:**
  - an 80 Hz high-pass;
  - cut into single steps at the envelope low point between steps;
  - every footstep set shares one level, set by gain alone: **-28.8 LUFS momentary max**, the loudest level the peakiest kept step reaches under -3 dBTP.
- **Wind:**
  - stereo;
  - a 1 s equal-power crossfade loop;
  - **-28 LUFS integrated**, true peak at or under **-6 dBTP**.
- **Limiter.** Gain comes first. A look-ahead limiter may take up to 3 dB off the peaks, and no more. When a take needs more than that to reach -18 LUFS, it stops short, and the shortfall is listed below.

  An earlier pass let the limiter win the loudness back. It took up to 16 dB off parry transients, which flattens them. That pass was discarded.
- **Mono.** A positional sound goes mono as (L+R)/2. When that sum cancels more than 1.5 dB of the channels' energy, the louder channel is used alone. 8 takes are wide or partly out of phase this way: deflect a, b; guard break a, b, c; perilous a, b, c.
- **Measurement.**
  - Loudness is ITU-R BS.1770-4 (pyloudnorm).
  - True peak is 4× oversampled.
  - "M max" is the loudest 400 ms window.
  - "Small speaker" is the integrated loudness after a 300 Hz high-pass, a rough stand-in for phone and laptop speakers.
- **Gapless check.** Every output was decoded back and re-measured. Each one has exactly its input's frame count, so no file gained padding.

**Today's in-game references, measured the same way:**

| File | LUFS-I | M max | True peak |
|---|---|---|---|
| `Deflect` | -18.2 | -17.0 | -4.6 dBTP |
| `BladeClash` | -19.1 | -14.2 | -3.7 dBTP |
| `HeavyImpactArmour` | -18.0 | -15.6 | -6.1 dBTP |
| `StanceBreak` | -18.2 | -14.6 | -4.5 dBTP |

## 5. Results per sound

Units:
- seconds;
- LUFS for loudness (LUFS-I, M max, small speaker);
- dBTP for true peak;
- dB for "Limiter", LU for "Short".

"Short" is how far a take stayed under -18 LUFS. A take that "rings to the end" is still sounding where the generator's clip stops, so it gets a 300–360 ms fade.

**The picks are provisional, from measurements only.**

### Deflect pool (01)

The three raw takes are very quiet: -34 to -46 LUFS, peaks -19 to -28 dBTP. They needed +20 to +28 dB of gain, so listen for hiss or codec grain.

| Take | Sec | LUFS-I | M max | True peak | Small speaker | Limiter / short | Mono | Notes |
|---|---|---|---|---|---|---|---|---|
| a | 1.00 | -21.4 | -17.0 | -3.2 | -21.4 | 3.3 / 3.3 | left only (sum lost 1.9 dB) | Starts at full level. Rings to the end. 93 % of energy in 4–10 kHz. |
| b | 1.00 | -23.1 | -18.1 | -3.1 | -22.0 | 3.2 / 4.9 | left only (2.3 dB) | Attack at 18 ms. Rings to the end. |
| c | 1.00 | -18.7 | -15.6 | -3.6 | -18.7 | 1.9 / 0.6 | sum | Two attacks, at 17 and 229 ms: listen for a double ting. 16 % of the raw energy was under 30 Hz (removed). |

By momentary loudness the takes match the in-game `Deflect` (M max -17.0): a matches it, b is 1.1 dB under, c 1.4 dB over.

**Provisional pick:** a and b, joining today's `Deflect` in a three-clip pool. c joins too if its second attack sounds like ring, not a second hit.

### Guard break (02)

| Take | Sec | LUFS-I | M max | True peak | Small speaker | Limiter / short | Mono | Notes |
|---|---|---|---|---|---|---|---|---|
| a | 1.39 | -21.6 | -16.9 | -3.4 | -21.6 | 3.7 / 3.4 | right only (2.6 dB) | Two attacks, at 50 and 285 ms: crack, then the blade knocked away? |
| b | 1.37 | -19.9 | -16.0 | -3.2 | -19.9 | 2.2 / 1.5 | left only (3.6 dB) | Starts at full level. |
| c | 1.11 | -18.3 | -15.9 | -5.4 | -18.3 | 0 / 0 | right only (2.5 dB) | One attack at 22 ms. The raw take overshot to +1.3 dBTP (1 clipped sample). |

**Provisional pick:** c. It is the only take that reached the target with no limiting.

### Deathblow (05)

| Take | Sec | LUFS-I | M max | True peak | Small speaker | Limiter / short | Mono | Notes |
|---|---|---|---|---|---|---|---|---|
| a | 1.55 | -18.2 | -15.9 | -4.3 | -18.3 | 0 / 0 | sum | Starts at full level. |
| b | 1.42 | -18.2 | -16.3 | -4.7 | -18.3 | 0 / 0 | sum | Attack at 30 ms. |
| c | 1.47 | -18.2 | -15.4 | -3.4 | -18.3 | 0.2 / 0.1 | sum | Attack at 50 ms. Punchiest by M max. |

All three are full range (energy spread from 250 Hz to 10 kHz), and none needed limiting.

**Provisional pick:** c, with a as the spare.

### Boss heavy slam (06)

| Take | Sec | LUFS-I | M max | True peak | Small speaker | Limiter / short | Mono | Notes |
|---|---|---|---|---|---|---|---|---|
| a | 2.78 | -20.0 | -16.0 | -3.1 | **-41.3** | 3.2 / 2.0 | sum | 74 % of energy under 60 Hz. 15 debris attacks over 1.7 s. |
| b | 2.78 | -20.5 | -15.1 | -3.1 | **-47.4** | 3.2 / 2.6 | sum | 74 % under 60 Hz. |
| c | 2.68 | -21.1 | -16.8 | -3.0 | **-31.3** | 3.2 / 3.1 | sum | 69 % under 60 Hz. The only take with some upper content. |

The prompt asked for cracking rock and debris, but the model gave almost pure sub-bass. Through a 300 Hz high-pass, a and b drop 21–27 dB, so on a phone they are close to silent.

**Provisional pick:** c, layered over today's `GithubHeavyImpact` (its crack) until a take with an upper layer exists (see section 10).

### Telegraph: deflect (07)

The Deflect mark (gold closed ring) plays it.

| Take | Sec | LUFS-I | M max | True peak | Small speaker | Limiter / short | Mono | Notes |
|---|---|---|---|---|---|---|---|---|
| a | 0.99 | -19.6 | -15.9 | -3.1 | -19.6 | 2.3 / 1.5 | sum | Starts at full level. 23 % of energy above 10 kHz. |
| b | 0.95 | -19.5 | -16.5 | -3.6 | -19.5 | 3.5 / 1.5 | sum | Starts at full level. |
| c | 1.00 | -18.1 | -15.3 | -3.8 | -18.1 | 0 / 0 | sum | Rises to its loudest at 82 ms. Rings to the end. The raw take was quiet (+17.4 dB of gain). |

**Provisional pick:** a. Its attack lands on the first frame, which suits a timing cue. c is the option if a fuller tone matters more than a crisp onset.

### Telegraph: perilous (08)

The Dodge mark (white broken ring) plays it.

| Take | Sec | LUFS-I | M max | True peak | Small speaker | Limiter / short | Mono | Notes |
|---|---|---|---|---|---|---|---|---|
| a | 1.16 | -21.9 | -17.3 | -3.1 | -21.9 | 3.2 / 3.7 | left only (4.3 dB) | 81 % of energy in 1–4 kHz. |
| b | 1.20 | -18.2 | -14.6 | -4.1 | -18.2 | 0 / 0 | left only (2.7 dB) | Loudest by M max. Rings to the end. |
| c | 1.16 | -21.0 | -16.1 | -3.1 | -21.0 | 3.2 / 2.9 | right only (2.8 dB) | A second hit at 497–586 ms. |

All three sit in the 1–4 kHz band, so they will cut through on every device.

**Provisional pick:** b.

### Telegraph: clear (09)

The Clear mark (grey barred ring) plays it.

| Take | Sec | LUFS-I | M max | True peak | Small speaker | Limiter / short | Mono | Notes |
|---|---|---|---|---|---|---|---|---|
| a | 1.20 | -18.8 | -15.0 | -3.2 | **-33.8** | 3.1 / 0.8 | sum | 86 % of energy in 60–250 Hz. |
| b | 1.20 | -19.4 | -15.9 | -3.1 | **-38.7** | 3.2 / 1.4 | sum | 49 % under 60 Hz. |
| c | 1.15 | -19.2 | -14.9 | -3.1 | **-40.3** | 2.7 / 1.3 | sum | |

This is a gameplay cue that has to be heard. All three lose 15–21 dB through the small-speaker filter.

**Provisional pick:** none on its own. Use a as a low layer under today's `BasinGong`, or regenerate with an upper attack (section 10).

### Footsteps (03, 04)

Each sheet keeps the usable steps of one take, 0.25 s apart. One upload per sheet; the game picks a step with `Sound.PlaybackRegion`.

| Sheet | Sec | Steps kept | Regions (s) | Step spacing in the take | Dropped |
|---|---|---|---|---|---|
| `steps_stone_a_sheet.ogg` | 3.12 | 6 of 8 | 0.000-0.306, 0.556-0.967, 1.217-1.518, 1.768-2.062, 2.312-2.560, 2.810-3.121 | 0.52 s | 25 ms (cut off at the clip start, 6.8 dB weak); 1452 ms (centroid 1055 Hz against 437: a scuff) |
| `steps_stone_b_sheet.ogg` | 3.23 | 5 of 8 | 0.000-0.373, 0.623-1.050, 1.300-1.653, 1.903-2.381, 2.631-3.227 | 0.51 s | 2400 and 2834 ms (bright scuffs); 3876 ms (cut off at the clip end) |
| `steps_snow_a_sheet.ogg` | 5.12 | 7 of 7 | 0.000-0.534, 0.784-1.258, 1.508-2.081, 2.331-2.930, 3.180-3.574, 3.824-4.433, 4.683-5.122 | 0.53 s | none |
| `steps_snow_b_sheet.ogg` | 3.88 | 5 of 7 | 0.000-0.634, 0.884-1.483, 1.733-2.296, 2.546-3.104, 3.354-3.879 | 0.54 s | 55 ms (cut off at the clip start); 1427 ms (shorter than 150 ms) |

How the takes compare:
- **Stone.** Each step is a heel strike and a toe about 80–110 ms later.
- **Snow.** Each step is a 0.4–0.6 s crunch with 2–3 grains in it.
- **Infrasonic rumble.** The raw snow takes carried about 70 % of their energy under 30 Hz, and the raw files a DC offset. The 80 Hz high-pass removes both.
- **Levels.** Every step of all four sets measures -28.8 LUFS M max (±0.2). Sheet true peaks are -3.1 to -8.2 dBTP, small speaker -31.6 to -32.3 LUFS.
- **Walking pace.** All takes step every 0.51–0.54 s.

**Provisional pick:** stone a and snow a. Stone b is the spare.

## 6. Storm-height wind: loop seams (10)

Seam measures, taken at the point where the file wraps from its last sample to its first:
- **Jump:** loudness of the first 50 ms minus the last 50 ms.
- **Click:** energy above 4 kHz in the 10 ms around the wrap, against the file's median 10 ms frame. 0 is typical; above +6 would be an audible tick.
- **Match:** correlation of the last and first 250 ms spectra (1.0 = identical).

| File | Sec | LUFS-I | M max | True peak | Small speaker | Seam jump / click / match | Gust swell / LRA | Raw take's own seam |
|---|---|---|---|---|---|---|---|---|
| `wind_storm_a_loop.ogg` | 9.0 | -28.1 | -25.5 | -15.0 | -29.0 | 0.22 dB / -9.1 dB / 0.977 | 6.9 dB / 4.0 LU | jump -1.72 dB, click -5.9 dB |
| `wind_storm_b_loop.ogg` | 9.0 | -28.0 | -22.0 | -14.4 | -28.3 | 0.91 dB / -0.1 dB / 0.967 | 12.1 dB / 5.6 LU | jump +0.45 dB, click +1.5 dB |
| `wind_storm_ab_loop.ogg` | 18.0 | -28.1 | -22.0 | -14.6 | -28.7 | 0.20 dB / -7.7 dB / 0.975 | 10.6 dB / 5.5 LU | both takes matched to -28 LUFS first; spectra match 0.983 |

- **Raw takes.** Both came back with the loop flag on and no leading or trailing silence after decoding. Even untouched they wrap with no click. The 1 s crossfade makes the wrap smoother still.
- **Chain loop.** The A+B loop plays A, then B, then back to A, with a crossfade at each joint. That doubles the period to 18 s, so the gust pattern repeats half as often.
- **Stereo.** The wind is wide (L/R correlation about 0, and a mono sum would lose about 3 dB), which suits a 2D bed. Do not play it positionally.

**Provisional pick:** `wind_storm_ab_loop.ogg`.

## 7. In-game settings (proposal)

Today `SpatialAudio.play` gives every sound:
- `InverseTapered` rolloff, min 7 and max 120 studs (`SpatialAudio.luau:121`);
- volume clamped to 0–1.4;
- pitch jitter of 0.95–1.05 unless a pitch is passed or the sound loops.

`playSlice` drops a repeat of the same key within 0.08 s (`GameFeelController.luau:50`). The pool holds 32 voices (`Assets.Limits.Voices`). When it is full it frees its oldest effect. Only another line of speech may cut speech, and a looped bed is never cut.

| Sound | Key (proposed) | Plays from | Wire at | Group | Rolloff min / max (studs) | Volume | Max at once | Repeat and cooldown |
|---|---|---|---|---|---|---|---|---|
| Deflect | `Deflect` (today) + `Deflect2`, `Deflect3` | contact point | `GameFeelController.luau:211` and CUES `:27` | Effects | 8 / 100 | 0.85 (unchanged) | 4 | Random pick from the pool, never the same take twice running. Apply the 0.08 s drop to the pool, not per key. Keep the `ParryBass` layer. |
| Guard break | `GuardBreak` | contact point | CUES `:31` (`Slice = "BladeClash"` today) and `:216` | Effects | 10 / 120 | 0.9 | 2 | One per target per 0.5 s. |
| Deathblow | `Deathblow` | contact point | `GameFeelController.luau:185`: play `Deathblow` instead of the generic hit | Effects | 10 / 140 | 1.0 | 2 | One per `Deathblow` event; do not wait for `KO` (a boss can survive it). |
| Boss slam | `BossSlam` | impact point | `GameFeelController.luau:275` (shockwave rupture) and the boss chats' own slam attacks | Effects | 30 / 300 | 1.0, with `GithubHeavyImpact` at 0.6 on top for the crack | 2 (twin bosses) | One per boss per 0.25 s. |
| Telegraph, Deflect mark | `TelegraphDeflect` | enemy root | `ThreatCode.luau:22` (`"Bell"` today); played by `ThreatMarks.luau:198` at 0.45, pitch 1, 2 s lifetime | Effects | 20 / 150 | 0.45, then tune in Studio | 1 per enemy | Already one per mark shown. Add 0.3 s per enemy and answer, so a flickering mark does not stutter. |
| Telegraph, Dodge mark | `TelegraphPerilous` | enemy root | `ThreatCode.luau:23` (`"ShenJadeChime"` today) | Effects | 20 / 150 | 0.45, then tune | 1 per enemy | Same. |
| Telegraph, Clear mark | `TelegraphClear` (only as a layer, see section 5) | enemy root | `ThreatCode.luau:24` (`"BasinGong"` today) | Effects | 20 / 150 | 0.45 | 1 per enemy | Same. |
| Footsteps, stone | `StepsStone` (sheet + region table) | the character's root | new client footstep controller | Effects | 4 / 45 | 0.8 own, 0.5 others | 2 per character, 8 in all | One region per foot contact, never the same region twice running. Pitch 0.93–1.07. Only characters within 45 studs. |
| Footsteps, snow | `StepsSnow` | same | same; surface from the region or floor material | Effects | 4 / 45 | same | same | Same. |
| Storm wind | `StormHeightWind` | 2D (SoundService) | `SoundscapeController.luau:49` (`MountainAscent`) or the Storm Crown summit zone | Ambience via `Audio.group` | none (2D) | 0.30 (the default bed gain) | 1 | Fade in and out over 2–3 s at the zone edge. |

**Combat Systems' timing answers (8 Dec 2026).** These settle the questions above; nothing moves into Combat Systems' files.
1. **One outcome stream.** Contact sounds come only from the server's combat event batch, read in `GameFeelController.OnEvent`. Inside it, `present()` handles authored moves (today only `Jian_Heavy`) and returns before the stock branch, so each event takes one path. `OnCue` carries boss cues such as `Shockwave`, never a contact outcome. The client predicts no contact, so no sound can lead the event. For a player defender the event can land up to 100 ms after the geometric contact (half the ping plus one tick, capped at 0.1 s).
   - **Dedupe.** There is no outcome id. Authored moves key on `event.Presentation.Key` (attacker:start:defender); attacker and start alone would drop a second defender. Other events, including every boss contact, key on kind + source + target within about 0.1 s.
   - **Deflect pool.** One Guard press can deflect two attackers in one tick (two `DeflectSpark` events, same source). Cap the pool by deflector (source) for one Deflect clip per press.
2. **Hit-stop.** The 0.04 s `HitStop` is client presentation only; the simulation has no pause, and TIMING_CONTRACT section 8 freezes only the action layer and trail. Start impact sounds when the event arrives, before `HitStop`, as `present()` does now.
3. **Deathblow.** One `Deathblow` event per execution (source attacker, target victim). It is not always a kill: `KO` follows only at zero health, about 1.6 s later. No `Hit` comes with it; the generic hit heard today comes from the damage branch counting `Deathblow` as damage. Play `Deathblow` on that event alone and drop the generic hit for it.
4. **Breaks.** A guarded contact emits exactly one of `Block`, `GuardBreak`, `StanceBreak` or `KO` on the defender, so `Block` never meets a break. A perilous strike through a guard can bring `GuardBreak` then `Hit`, `CounterHit` or `Armored` on the same target, plus `StanceBreak` if the posture filled. A deflect brings `DeflectSpark` (source deflector, target attacker), plus `StanceBreak` on the attacker if its posture filled. Priority for one target in one batch: `StanceBreak`, then `GuardBreak`, then `Hit`. One per target per 0.5 s is safe (`GuardBroken` lasts 1.4 s, `StanceBroken` 2.5 s).
5. **Threat-mark lead.** Not fixed, and not yet in the contract (Combat Systems will add a row). The mark is the `ThreatAnswer` attribute set by `AIService.syncThreat`, an ordinary replicated attribute with no timestamp. Lead to contact: mobs, the queue delay plus the move's startup; bosses' perilous melee, the startup only; shockwaves, the windup (0.9–1.8 s in data, never under 0.65 s, `BossEncounterRules.MinimumWarning`).
   - Inside one windup the attribute stays set, and a one-tick drop restores the same mark without a second `Audio.play` (retire fade 0.35 s). A second play needs a new windup or a changed answer. The 0.3 s guard per enemy stands.
   - `remove()` calls `Audio.stop` on the mark's sound, so a cue longer than its mark is cut when the mark goes. Keep telegraph takes inside the shortest mark (0.985 s `TelegraphDeflect` against a 0.65 s minimum windup can be cut; check in Studio).
   - The sound plays when the mark is built, before the luminance cap admits it, so a mark that is never shown can still sound. Flag this to the `ThreatMarks` holder; it is not a sound-file fix.

**Code changes the wiring needs:**
- **Per-sound rolloff.** Either a small optional rolloff argument (or a per-key table) in `SpatialAudio.play`, or set on the returned `Sound` at each call site.
- **Footstep regions.** Footsteps need `Sound.PlaybackRegionsEnabled` and `Sound.PlaybackRegion`. Confirm both in the Studio check. If regions misbehave, upload the 23 single steps instead.
- **Default footsteps.** Roblox's default character sounds may already play a running loop. The footstep work must check this and silence it, or the two will double.

**Who wires what (proposal; the orchestrator decides):**
- **elevenlabs-sfx:**
  - uploads, the ledger and the `PresentationAssets.Audio` keys;
  - the footstep controller (new code);
  - the slice and SoundKey swaps in `GameFeelController` and `ThreatCode`, after asking those files' holders. Combat Systems is told about the telegraph and contact changes, so they stay on its timing (roster cross-link).
- **Boss chats (Titan, Wyrm, Wu/Twins):** `BossSlam` in their own attack code.
- **The holder of `SoundscapeController`, or the Wyrm chat for the Storm Crown zone:** the storm wind.

### 7.1 Wired (8 Dec 2026)

The creator said "Wire them now" before the listening ranking, so the five uploads are in the game. The ranking still decides the deflect pool, guard break, perilous and clear telegraphs and the boss slam; none of those is wired.

- **Rules in one place.** `src/shared/SfxCues.luau` holds the footstep regions, surface table, step choice, landing test, crown zone and the mark gap. `tools/test_sfx_cues.luau` (100 checks) pins each id to the ledger, each slice to the measured regions, the landing test on `FootStep` itself, and each trigger in the source.
- **Deathblow.** `GameFeelController` plays `Deathblow` (volume 1.0) on the `Deathblow` event and skips the generic hit for it. It uses `playSlice`, so rolloff stays at the default 7 / 120; the branch already drops events beyond 70 studs. An authored move (`present()`) keeps its own cues.
- **Telegraph, Deflect mark.** `ThreatCode.Marks.Deflect.SoundKey` is `TelegraphDeflect`. `ThreatMarks` sounds a mark at most once per enemy in 0.3 s (`SfxCues.MarkGap`). The mark still sounds when it is built, before the luminance cap admits it, and `remove()` can still cut the 0.985 s clip: both are for the Studio listen. Combat Systems (12:45): windups run from 0.28 s (the monk's elbow) to 1.10 s (the Hanging Palm), so on short moves the clip can ring past contact; if the listen finds that, cut it at the mark's `remove()`. Its rule for the footstep hook: client-side and read-only, writing nothing to the fighter, root or pose, and no server code waits on it. The only write is the volume of Roblox's own `Running` sound, local to the client. Combat Systems ruled it allowed (12:50) on two conditions, both met: `Footsteps.stop()` restores every muted volume, and a respawned character brings a fresh `Running` sound at its default volume (the old one goes with the old body); only client code touches it.
- **Footsteps.** `ActorPose.ApplyFeet` calls `Pose.OnPlant` when a foot lands from a swing (seated on its target); releases, teleports and knockback re-seats are not landings. `Footsteps.luau` raycasts the floor under the foot, plays one slice on the fighter's root through a new `region` argument to `SpatialAudio.play` (`PlaybackRegion`), at 0.8 for your own steps and 0.5 for others, rolloff 4 / 45, pitch 0.93–1.07, at most 2 per fighter and 8 in all, and only within 45 studs of the camera. On stone and snow it mutes the default `Running` sound on the root and restores it on any other floor. Only fighters ActorPose drives (near R15 fighters) step. `SoundscapeController` starts and stops it.
- **Storm wind.** `SoundscapeController.crownWind` layers `StormHeightWind` (2D, Ambience bus) over the region bed within 262 studs of the Storm Crown's centre and no more than 20 studs under its floor, fading in and out over 2.5 s.

## 8. Uploads

The creator approved uploading the chosen sounds on 8 Dec (about 01:23 AEDT, in the orchestrator's chat). Picks with an open listening question (section 10, risks 1–4) wait for the ranking, so no upload is wasted on a take the ranking drops.

**Uploaded 8 Dec 2026, 01:34–01:35 AEDT** (Open Cloud assets/v1 through the Studio MCP; ledger `assets/SFX_AUDITIONS_UPLOADED.json`):

| Key | File | Asset id | Moderation (01:47 readback) |
|---|---|---|---|
| `Deathblow` | `deathblow_c.ogg` | 128601330262161 | Approved |
| `TelegraphDeflect` | `tele_deflect_a.ogg` | 125898685756737 | Approved |
| `StepsStone` | `steps_stone_a_sheet.ogg` | 107554569132087 | Approved |
| `StepsSnow` | `steps_snow_a_sheet.ogg` | 86235133380319 | Approved |
| `StormHeightWind` | `wind_storm_ab_loop.ogg` | 126507864916852 | Approved |

**After the listening ranking (up to 6 more):**
- the deflect pool (`deflect_a`, `deflect_b`, maybe `deflect_c`): single-channel mono and +26 to +28 dB of gain;
- `guardbreak_c` and `tele_perilous_b`: single-channel mono;
- `bossslam_c` and `tele_clear_a`: faint on phone speakers, so layer or regenerate first.

Each upload counts against the account's audio upload allowance.

## 9. Roblox import and verification path

1. **Approval.** Given 8 Dec 2026 for the chosen set, through the orchestrator (section 8).
2. **Upload.** Use the route the 2 Dec audio and `tools/assets/upload_batch.py` used: the Studio MCP's `open_cloud_invoke`, `POST /assets/v1/assets`.
   - The `request` part: `assetType` `"Audio"`, a `displayName` such as `AP SFX GuardBreak`, and `creationContext.creator.userId` (the creator's id, as in `upload_batch.py`).
   - The `fileContent` part: the OGG, content type `audio/ogg`.

   If the roblox-studio MCP fails with "protocol 2026-07-28 not supported", drive it through `tools/run_studiomcp.py` over stdio, as `tools/assets/upload_batch.py` does: `initialize` with protocolVersion `2025-06-18`, and set `PYTHONUTF8=1` on Windows. On 8 Dec it connected directly.
3. **Moderation.** Poll `GET /assets/v1/operations/{operationId}` until `done`. Record `assetId` and `moderationResult.moderationState`, then re-read `GET /assets/v1/assets/{id}?readMask=moderationResult` until the state is Approved.
4. **Ledger.** Write a new `assets/SFX_AUDITIONS_UPLOADED.json` with the same row fields as the slice ledger:
   - `cueKey`, `assetId`, `operationId`, `source`, `sha256`, `seconds`, `uploaded`, `moderationState`, `moderationChecked`;
   - plus `loop`, and `regions` for the sheets.

   Do not add the rows to `assets/RD_SLICE_AUDIO_UPLOADED.json`: `tools/test_slice_audio_hooks.luau:376-388` checks that it holds exactly 35 rows.
5. **Keys.** Only Approved ids go into `PresentationAssets.Audio`; Reviewing rows stay blank, the slice ledger's rule. A Lune check, like the one in `test_slice_audio_hooks.luau`, keeps the new ledger and the keys in step.
   - Put the keys in a block of their own. opening-voice's `Voice_Opening_1..4` block, after the comment "-- The prologue, read by Lin", sits uncommitted at the end of the `Audio` table. Patch HEAD's copy of `src/shared/PresentationAssets.luau` with only this block, never the working-tree file.
   - The Lune shim copies only `src/`, `tools/`, `assets/*.md` and a fixed list in `tools/lune_compat.py` (from line 59). Add `assets/SFX_AUDITIONS_UPLOADED.json` to that list on a line of its own, patched onto HEAD's copy. opening-voice's uncommitted `OPENING_VO_UPLOADED.json` entry is on line 60.
   - Swap the `ThreatCode` SoundKeys only after their keys hold Approved ids: `tools/test_threat_code.luau:53` requires `Audio[SoundKey]` to exist.
   - Add the ElevenLabs line to `assets/CREDITS.md` in the same change.
6. **Wire.** Follow section 7. Effects go to the Effects group by default; the wind goes to Ambience through `Audio.group(s, "Ambience")`.
7. **Verify.**
   - **verify_all.** `ASURA_BUILD_OUTPUT=work/verify.rbxlx bash tools/verify_all.sh`.
   - **Studio queue.** Take a slot in `work/STUDIO_QUEUE.md`, and sync and digest as the roster says.
   - **Single-client Play:**
     - trigger a parry, a guard break, a deathblow, a boss slam and all three marks;
     - walk on stone and on snow;
     - stand in the summit zone for 2 minutes and listen for the loop seam;
     - in Explorer, each `Sound` loads, its `TimeLength` matches the manifest, and its `SoundGroup` and rolloff are as in section 7;
     - A/B the new hits against `Deflect` and `BladeClash` at the same volume;
     - only one footstep sound plays per step.
   - **Two players, recorded apart from the single-client run:**
     - the other player's parries and footsteps are heard at the expected distances;
     - `Audio.stats().Voices` stays at or under 32 in a group fight.
   - **Phone speakers:** the telegraphs and the slam are still heard.
   - **Save.** Save to Roblox (Development, place 118614906972571) only from a commit whose digest matches the tested one. Never Publish.

## 10. Risks and open questions

1. **Small speakers.** Boss slam a and b and all three "clear" telegraphs lose 15–27 dB through a 300 Hz high-pass, so on phones they will be faint or gone. Two fixes:
   - layer them over today's sounds, as in section 7;
   - regenerate with an upper attack, about 4 credits per 1.2 s take. Example prompt for the clear cue: *"one heavy war drum hit with a sharp wooden stick crack on top and a low brass swell beneath"*. Example for the slam: *"sharp rock crack and gravel spray over a deep boom"*.

   Ask before spending.
2. **Single-channel mono.** 8 takes use one channel, because their L+R sum cancelled 1.9–4.3 dB. Listen for anything that lived only in the other channel.
3. **Quiet raw takes.** The deflects took +20 to +28 dB of gain and telegraph-deflect c +17 dB, so check them for hiss.
4. **Double attacks.** Deflect c and perilous c each have a second attack. They may be intended ring or rebound; listen.
5. **Mono against stereo references.** The new mono files are measured as one channel, and the old references as stereo. With constant-power panning, a centred mono source plays at its measured loudness. The Studio A/B in step 9 confirms the match.
6. **Licence.** ElevenLabs output from the Starter plan; see `audio.md` section 8. The credit line in `assets/CREDITS.md` goes in with the upload (step 5), since nothing here ships yet.
7. **Agent listening.** The agy-worker ranking is still to come. Its quota returns about 22:00 on 8 Dec, and it runs in whichever agy slot is free then.

## 11. Re-run

```
python -I outputs/research/sfx-auditions-2026-12/scripts/process_auditions.py --libs <dir with soundfile numpy scipy pyloudnorm> --raw outputs/research/sfx-auditions-2026-12/raw --out outputs/research/sfx-auditions-2026-12/auditions
```

- **Before re-running:** delete `auditions/steps/*.ogg`, since step names follow the kept-step count.
- **Same audio, new bytes.** A re-run rebuilds `auditions/` from `raw/`. libsndfile gives every OGG a random stream serial, so the file bytes and the `sha256` column change from run to run.
- **libsndfile bug:** libsndfile 1.2.2's Vorbis writer overflows the stack when one call carries about 18 s of stereo, so the script writes in 16,384-frame blocks.
- **Run time:** about 40 s on the Windows PC.

## 12. Skarn, the Azure Wyrm (8 Dec 2026)

Asked for by the orchestrator at 03:30 on 8 Dec, from the design notes in `outputs/research/skarn-placidusax/STUDY.md` section 6 (commit `29fadff`). These are auditions only. Uploads follow the listening ranking under the creator's yes for chosen SFX. Wiring goes through the Wyrm chat (its kit) and Combat Systems (timing).

**Spend.** 153 credits. The counter read 12,199 before and 12,352 after, with no overage. The run's estimate said 461, but each take billed at the usual rate, about 3.3 credits a second.

**Takes.** All are from flow `R8vGrGIgua61WFlycjGH`, model `eleven_text_to_sound_v3`, generated 8 Dec 2026 at about 03:26 AEDT. The processed files are in `auditions/skarn/`, with a listening page at `auditions/skarn/index.html`.

| # | Sound | Prompt | Length, influence | Takes (generation id) | Credits per take |
|---|---|---|---|---|---|
| 11 | Wing whump | Enormous leathery dragon wing downstroke: one deep heavy whump of displaced air, low sub-bass thud with a soft heavy membrane flap, felt more than heard, outdoors, dry. No voices, no roar, no music. | 1.5 s, 0.5 | a `7hb3YYDMOqBCX2KBfe8u`, b `BI9ofpBD9TrZ3qprHI8W`, c `7ffdud2gAR9thciYTYlB` | 5 |
| 12 | Bolt crack and roll | Close lightning strike: an instant sharp electric crack that splits the air, then a deep rolling thunder rumble fading away across a mountain. No rain, no voices, no music. | 3 s, 0.5 | a `j4Fsd9k5VbE7Y7gtkj0z`, b `TkunWreOgj6PJXZkgkiD`, c `6DYqIGiQUC7LNIvXjHLy` | 10 |
| 13 | Ring hiss | Rising electric hiss: crackling static charge building fast in the air, sizzling and rising in pitch and loudness, cut off sharply at its peak. No thunder, no voices, no music. | 1.2 s, 0.5 | a `Mm2moBrpRiJ3zJA21seG`, b `ct9jcvQ7P9COXa0WgT3m`, c `chhdW0OnEIIPHm7Z53UP` | 4 |
| 14 | Roar | Huge ancient serpent dragon roar: a deep resonant bellow with a rasping throat growl and a long reverberant tail, an enormous creature, not a lion and not human. No speech, no music. | 3 s, 0.5 | a `FTSgndvMSccOm9woQ0M5`, b `OZnOH0lT4qoUw7Ir7qD9`, c `6IlwltYwQrPPD1oUFRop` | 10 |
| 15 | Storm-bed rumble | Low distant storm rumble: continuous deep thunder rolling far off inside heavy clouds, a slow sub-bass drone with faint static crackles. No rain, no howling wind, no close strike, no voices, no music. | 10 s, 0.4, loop on | a `xVLdlMMbJlsMiGe6p5JU`, b `xxPjlcuUOs9WyrY0jm7P` | 33 |

**Results.** Processing follows section 4: one-shots at -18 LUFS-I and at most -3 dBTP, with at most 3 dB of limiting; the bed at -28 LUFS-I and at most -6 dBTP, as a 1 s crossfade loop plus an A+B chain. "Small" is the 300 Hz high-passed loudness, a rough stand-in for phone speakers.

| File | Seconds | LUFS-I | True peak | Small | What the numbers show |
|---|---|---|---|---|---|
| `skarn_whump_a` | 1.09 | -21.6 | -3.2 | -34.5 | Sub-bass (centroid 106 Hz). 3.6 LU short of target under the 3 dB limiter rule. |
| `skarn_whump_b` | 1.24 | -21.2 | -3.3 | -32.2 | The lowest (65 Hz). Mono from the left channel; the sum cancelled. |
| `skarn_whump_c` | 1.20 | -22.5 | -3.4 | -32.8 | 84 Hz, two pulses 170 ms apart. 4.5 LU short. |
| `skarn_bolt_a` | 3.00 | -21.3 | -3.4 | -20.2 | Crack at the start, roll decays to the end, still ringing at the clip end. 3.2 LU short. |
| `skarn_bolt_b` | 2.95 | -19.0 | -3.2 | -21.6 | Crack at 30 ms, then a second wave of cracks about 0.5 s later. Busiest roll. |
| `skarn_bolt_c` | 3.00 | -20.2 | -3.5 | -20.7 | Crack at the start, the brightest (1.8 kHz). Cleanest single strike. |
| `skarn_hiss_a` | 1.20 | -18.2 | -4.6 | -18.6 | Rises about 11 dB to 0.8 s, then falls away. Mono from the right channel. |
| `skarn_hiss_b` | 1.07 | -19.5 | -3.5 | -19.6 | Rises steadily, about 13 dB, and ends at its peak, as asked. |
| `skarn_hiss_c` | 1.20 | -19.0 | -3.2 | -19.0 | Rises about 9 dB in 0.3 s, then holds and fades. |
| `skarn_roar_a` | 2.89 | -18.1 | -3.2 | -18.3 | Swells to a peak at 0.6–0.9 s, long tail. Mono from the left channel. |
| `skarn_roar_b` | 2.86 | -18.1 | -3.4 | -18.4 | Two-part roar, peaking again at 1.2–1.7 s. |
| `skarn_roar_c` | 2.87 | -18.1 | -3.1 | -21.0 | Deepest (449 Hz), single hard peak at 0.7 s. |
| `skarn_storm_a_loop` | 9.00 | -28.1 | -13.9 | -39.6 | Not steady: about 2.5 s near silence, then a swell 25 dB up, then decay. Seam level jump 1.6 dB. |
| `skarn_storm_b_loop` | 9.00 | -28.0 | -12.0 | -41.1 | Same shape, swell at about 2 s. Seam clean (0.3 dB). |
| `skarn_storm_ab_loop` | 18.0 | -28.0 | -12.4 | -40.5 | Two swells per 18 s. |

**Provisional picks, for the ear ranking to confirm or overturn:**
- **Wing whump: b.** It is the lowest and softest-edged. None of the three reaches phone speakers (small -32 to -35). That suits "felt more than heard", but on phones the wingbeat will be silent. If it should read on phones, layer a soft membrane flap above 300 Hz, or regenerate with "with an audible leathery flap on top".
- **Bolt: c,** with a as the alternate. Both crack at frame 0, so the sound lands on the bolt with no offset. Take b's second wave of cracks reads as a second bolt.
- **Ring hiss: b.** Its rise ends at its peak, so it can be started 1.07 s before the bolt and end on it. The ring shows at least 0.8 s ahead, so the hiss should start at the ring and be cut at the bolt, or start 1.07 s before the bolt if the bolt time is known. The Wyrm chat and Combat Systems decide which.
- **Roar: c** for the landing flare (one hard peak) and **b** for the self-strike (two-part), or c for both.
- **Storm bed: neither, as it stands.** Both takes are a single swell, not a steady bed, so as a loop they pulse every 9 s, and they are silent on phone speakers (small about -40). Two choices:
  1. Use one take as a one-shot swell timed to the cloud tell. Its built-in swell then does the job the study describes.
  2. Regenerate a steady bed (about 33 credits a take): "steady constant distant thunder rumble, even level, no swells". Code then drives the swell. Ask before spending.

**Settings to propose to the Wyrm chat** (section 7 format; the Wyrm chat and Combat Systems decide):

| Sound | Plays from | Group | Rolloff min / max (studs) | Volume | Limits |
|---|---|---|---|---|---|
| Wing whump | Skarn's body | Effects | 40 / 400 | 0.8 | One per downstroke (2.4 s beat); never two at once. |
| Bolt crack and roll | the bolt's strike point | Effects | 30 / 500 | 1.0 | One per bolt, at most 3 at once. |
| Ring hiss | the floor ring's centre | Effects | 15 / 120 | 0.6 | One per ring; stop at the bolt. |
| Roar | Skarn's head | Effects | 60 / 600 | 1.0 | One per flare or self-strike, 3 s apart at least. |
| Storm swell or bed | 2D (SoundService) inside the arena | Ambience via `Audio.group` | none | 0.3, raised while vanished | One. |

Skarn is far larger than a player, so the rolloff distances are wide, and the Wyrm chat should tune them to his real scale.

### 12.1 Follow-up: storm swell, steady bed and the wingbeat on phones (8 Dec 2026, 03:40 orchestrator decisions)

**Spend.** 75 credits, inside the 200 cap. The counter read 12,352 before and 12,427 after, with no overage. The Skarn set has cost 228 in all.
- 2 takes of a steady storm bed (loop on, 10 s, influence 0.5), 33 each: a `HePRjhlHYGwQHfsjUNCC`, b `MfpkLa1qgqnqDHaYbi4X`. Prompt: *"Steady distant thunder rumble bed: constant low rolling thunder far away inside heavy storm clouds, the same even level from start to end, no swells, no sudden strikes, faint static crackle. No rain, no howling wind, no voices, no music."*
- 3 takes of a wing push (1 s, influence 0.5), 3 each: a `jl4QPinmZcw0Vw5Okhdo`, b `ITdSxAWWMqWBAJJ78Ut1`, c `1bjPamK9Z7vOZVzXcDYp`. Prompt: *"One huge leathery wing flap: a fast whoosh of air pushed through a heavy membrane, airy swish with a soft leathery snap at the end of the stroke, close, dry. No voices, no roar, no music."* The offline layer was built first. Whether it sounds artificial is a listening call this chat cannot make, so these 9 credits give the ranking a generated alternative to compare against.

**Storm swell, one-shot (no cost).** The storm takes, kept stereo for 2D play, with a 30 Hz high-pass, the near-silent lead cut, a 50 ms fade in and a 400 ms fade out, at -24 LUFS-I and at most -6 dBTP.
- `skarn_storm_a_swell` (5.91 s): its loudest 400 ms is centred at 1.24 s. Started 1.24 s before the cloud tell, it peaks on the tell. **Provisional pick.**
- `skarn_storm_b_swell` (10.0 s): it opens with a short rumble, falls quiet, and peaks at 4.04 s, so it needs a 4 s lead.

**Steady bed.** Both "steady" takes came back like the storm takes: about 3 s of near silence, then one swell (envelope range 24–26 dB). The model does not hold an even level from this prompt. `skarn_bed_steady_loop` (16.7 s) is built offline from the sustained parts of both takes, where the 250 ms envelope is within 14 dB of the peak. It chains 2.5 s grains from those parts with 0.8 s equal-power crossfades, from a fixed seed, and closes them into a loop at -28 LUFS-I. Its envelope range is 11 dB, LRA 2.9 LU, the seam jump 2.0 dB with no click. **Provisional pick**, under the swell while he is vanished. It is built from only two sustained runs, so the ranking should listen for repetition. The plain loops `skarn_bed_a_loop` and `skarn_bed_b_loop` are on the page for comparison.

**Wingbeat on phones.** Two kinds of upper layer, each mixed at the lowest level that lifts the whole whump to about -27 LUFS through the phone simulation, and never more than 3 LU under the whump itself:
- `skarn_whump_{a,b,c}_phone`, offline: soft saturation of the whump itself (tanh, with the new harmonics kept from 250 Hz to 2 kHz), plus noise band-passed to 1–3 kHz and shaped by the whump's own envelope, so the air push follows the stroke. The layer sits 5.5–6.5 LU under the whump.
- `skarn_whump_b_push_{a,b,c}`: whump b with generated push take a, b or c laid on at its onset, 7–8.5 LU under the whump.

**Provisional pick: `skarn_whump_b_push_b`**, a generated layer with no synthetic distortion risk. `skarn_whump_b_phone` is the free alternative. The pushes alone (`skarn_push_*`) are on the page too.

**Phone-speaker check.** A 4th-order 300 Hz high-pass, then a 4th-order 8 kHz low-pass, measured as integrated loudness ("Phone", also a column on the listening page).
- A one-shot survives at -30 LUFS or louder, within 12 LU of its -18 target.
- The 2D beds and the swell survive within 12 LU of their own targets: -40 for the -28 beds, -36 for the -24 swell.

| Pick | Phone LUFS | Survives |
|---|---|---|
| Whump b, plain | -32.2 | No: sub-bass only |
| **Whump b + push b** | -26.6 | Yes |
| Whump b, offline layer | -27.0 | Yes |
| **Bolt c** (a: -20.2) | -20.8 | Yes |
| **Ring hiss b** | -19.7 | Yes |
| **Roar c** (b: -18.4) | -21.0 | Yes |
| **Storm swell a** | -36.2 | Borderline: its rise is sub-bass, and only the static crackle carries on phones |
| Storm swell b | -37.2 | No |
| **Steady bed** | -38.9 | Yes, just (a 2D bed under the mix) |

All three whumps fail plain (-32 to -35) and pass with either layer. Every bolt, hiss and roar take passes. If the swell must also read on phones, the cloud tell's phone cue should come from the ring hiss and the bolt, or the same offline harmonic layer can be put on the swell at no cost. Decide after the ranking.

**Re-run** (the combat set is untouched by this):

```
python -I outputs/research/sfx-auditions-2026-12/scripts/process_auditions.py --set skarn --libs <dir> --raw outputs/research/sfx-auditions-2026-12/raw --out outputs/research/sfx-auditions-2026-12/auditions/skarn
```

The Skarn run also builds the swell one-shots, the steady bed and the whump layers. Their noise and grain choices use a fixed seed, so a re-run gives the same audio; only the OGG stream serials and hashes change.

## 13. Skarn_<Cue>, the Wyrm chat's v2 clips (10 Dec 2026)

**Brief.** The Wyrm chat's cue list (`skarn-sfx-cues.md` in the orchestrator's notes folder) asks for one sound per event in its v2 clips, named `Skarn_<Cue>`. Skarn is scale 5.8, about 55 studs: every sound is heavy, slow and low. The voice cues (Roar, BreathRoar, PostureGroan, DeathCry) follow sheet 6 of `docs/canon/BOSS_SHEETS.md`: storm-throated, ancient and lonely, never a stock dragon roar, dinosaur or lion. The death's last exhale is a tired, almost human sigh. Sheet 6's identity (torn leather in high wind, chain on jade, thunder ending on a metallic ring) adds two layers that are not on the cue list, ChainGrind and ThunderRing. No prompt names a bell or a gong; those are threat marks.

**Generation.** ElevenLabs flow `TtzipQdcuboFlKGs5hbp`, sound effects v3, prompt influence 0.5, durations set per cue. 21 sounds: 4 takes of WingBeat, 2 of everything else. **212 credits** (counter 32,926 to 33,138 of 40,000; overage 0; 1,962 above the 4,900 floor). Prompts and generation ids are in `scripts/process_auditions.py` (`--set skarn2`). Raw downloads: `raw/skarn_v2/`. Processed: `auditions/skarn2/` with a listening page (`index.html`).

**Processing.** As section 12: one-shots mono at -18 LUFS-I, true peak at most -3 dBTP, no more than 3 dB of limiting. Two quiet sounds (WingUpstroke, IdleBreath) sit at -24, the swell class. GlideWind is a bed: -28 LUFS, 1 s crossfade loops plus an A+B chain. Phone pass, as 12.1: -30 LUFS or louder for one-shots, -36 for the quiet class. Five takes failed on sub-bass alone (WingBeat b and d, TakeoffBeat a, WingSweepWhoosh a and b). Each also has a `_phone` version with 12.1's offline upper layer, and every one of those passes (-26.9 to -28.8).

**Provisional picks**, by measurement and the clips' timing marks. The ear ranking decides.

| Cue | Pick | Phone LUFS | Why |
|---|---|---|---|
| WingBeat (3 variants) | **a, c, b_phone** | -29.5, -26.7, -28.8 | a is one clean stroke (attacks at 204 and 359 ms). c is the lowest (centroid 180 Hz) but flutters. d_phone is the spare. |
| WingBeatCruise | **a** | -26.4 | Faster attack; both pass |
| WingUpstroke | **a** | -28.4 | b's L+R sum cancels (mono from the right channel) |
| GlideWind | **ab loop** (3.52 s) | -29.2 | Seam step ratio 2.5, against 5.2 and 9.6 on the raw loop-mode files |
| TakeoffCrouch | **b** | -21.1 | Claw scrape at 29 ms, weight creak at 318 ms |
| TakeoffBeat | **b** | -26.6 | a is a sub-bass thump only (centroid 72 Hz); a_phone is the heavier alternative |
| LandFlare | **b** | -24.1 | Brake swoosh at 20 ms |
| LandImpact | **a** | -23.4 | Two hits 123 ms apart (22 and 145 ms), against the clip's hind 0.08 s and fore 0.20 s (120 ms) |
| Roar (voice) | **a** | -23.4 | 1.83 s against the 1.6 s window (DescendingThunder 1.15–2.75); needs the ear test for "not stock" |
| BreathInhale | **b** | -18.7 | Throat (centroid 888 Hz); a is mostly hiss (4.2 kHz) |
| BreathRoar (voice) | **b** | -18.6 | Builds through 2.4 s. Set the clip offset so its blast meets the 2.0 s impact |
| WingSweepWhoosh | **a_phone** | -26.9 | Both plain takes fail on phones |
| TailWhip | **a** | -20.9 | Snap at 145 ms |
| DiveScream | **a** | -18.5 | Builds over five attacks; b is one swell |
| VanishWrap | **b** | -25.3 | 0.41 s against the 0.4 s cue |
| VanishArrive | **a** | -24.0 | Clap at 56 ms, lower and heavier (centroid 307 Hz) |
| Bite | **weak: a for now** | -30.0 | Both are thin bright clicks (centroid 4.9–5.4 kHz, 10–11 LU under target), not a heavy jaw. Regenerate (about 4 credits) if the ear agrees. |
| PostureGroan (voice) | **b** | -19.3 | Heaves at 772 and 1240 ms, against the clip's 0.7 and 1.25 s |
| DeathCry (voice) | **a** | -19.2 | Breaks at 1253 ms and lands at 1440 ms, against the 1.5 s collapse |
| IdleBreath | **a** | -34.1 | b is under the -36 quiet line through the phone simulation (-36.6) |
| ChainGrind (sheet layer) | **b** | -20.8 | Lower and heavier (2.7 kHz against a's 4.6 kHz) |
| ThunderRing (sheet layer) | **b** | -22.3 | Crack at 25 ms. Check by ear that the ring reads as iron plate, not bell |

**Follow-up, 15:36.** Three more voice sounds, 30 credits (counter to 33,168; overage 0):
- **PostureGroan v2** follows sheet 6's later note: a faint human chest sound under the heaves (`Skarn_PostureGroanV2`, 2 takes). Its events come early (a: 202 and 313 ms; b: 145 to 559 ms), so v1 b still has the better timing for the 0.7 and 1.25 s heaves. Pick by ear whether the human trace is worth a clip offset.
- **HitGrunt** is the Wyrm chat's 4 variants for HitLight (0.08 s, 0.3 s). It is levelled at -24 LUFS, quieter than PostureGroan's -18; all four pass on phones (-26.4 to -27.5). Use a, b, c and d, trimmed to 0.3 s in the clip.
- **DeathblowCry** is for DeathblowVictim: cry 0.12 to 0.6 s, slam 0.95 s, bounce 1.1 s. **b**: its slam lands at 0.79 s, so start it 0.16 s late and the slam meets 0.95 s. a's slam lands 0.29 s early.
- **Bank wingbeats** (FlyBankLeft and FlyBankRight) reuse the WingBeat picks, panned toward the outer wing. No new sound.

**Status.** Nothing is uploaded. Uploading needs the creator's yes for this batch, and the audio quota is tight: 94 of 100 uploads in the 30 days to 10 Dec (83 before the 11 music loops), so the roughly 26 Skarn files will not fit until the window rolls or the account is ID-verified (2,000 a month). After the yes and the upload, the ids go to the Wyrm chat, which wires them.

**Re-run:**

```
python -I outputs/research/sfx-auditions-2026-12/scripts/process_auditions.py --set skarn2 --libs <dir> --raw outputs/research/sfx-auditions-2026-12/raw/skarn_v2 --out outputs/research/sfx-auditions-2026-12/auditions/skarn2
```

## 14. Hester's blink, SovereignWu (10 Dec 2026)

**Brief.** The Wu session's cue note, 15:40. The creator wants a sound on each vanish and arrival. The sound identity comes from BOSS_SHEETS.md section 5: five glass chimes tuned against each other, never the ShenJadeChime threat mark. Times run from the server's gather cue, t0. The 0.5 s gather is proposed to Combat but not yet confirmed.

**Generation.** Flow `tVW1WBRajhUavM1PFZns`, `eleven_text_to_sound_v3`, prompt influence 0.5. Six cues, two takes each, 28 credits. The counter went from 33,168 to 33,196 of 40,000, with overage 0. Raw files are in `raw/wu_blink/`; the processed oggs, metrics and an index.html are in `auditions/wublink/`.

| Cue | When | Takes | Lead on measurement (pick by ear) |
|---|---|---|---|
| WuTeleportGather | t0 to 0.5 s; inhale under rising chimes | a 0.59 s, b 0.53 s | **b**. Trim both to 0.50 s with a 20 ms fade, so it ends cleanly at 0.5. |
| WuVanish | t0+0.5 s, about 0.25 s | a 0.40 s, b 0.44 s | **a**: one attack at 23 ms and no tail. b has three events. |
| WuArrive | t0+0.5 s at the destination, about 0.6 s | a 0.84 s, b 0.72 s | **b** is nearer 0.6 s. a has the longer chime tail. |
| WuTeleportGather_P2 | as Gather, with a dry high bloodflame hiss | a, b (0.6 s) | Either; trim to 0.50 s. |
| WuVanish_P2 | as Vanish, with the hiss | a, b (0.48 s) | **b** is stronger on phones (-21.7 against -24.3). |
| WuArrive_P2 | as Arrive, with the hiss | a 0.88 s, b 0.79 s | **b**. |

All twelve takes pass the phone check, at -18.5 to -24.3 LUFS. The P2 takes are bright, with a centroid of 3 to 11 kHz, against 0.3 to 3 kHz for P1. That is the hiss the brief asked for. If it reads as harsh in game, take the level down rather than regenerating.

**Status.** Nothing is uploaded. Uploading needs the creator's yes, and the audio quota has about 6 uploads left this 30-day window, shared with Skarn's set.

**Re-run:**

```
python -I outputs/research/sfx-auditions-2026-12/scripts/process_auditions.py --set wublink --libs <dir> --raw outputs/research/sfx-auditions-2026-12/raw/wu_blink --out outputs/research/sfx-auditions-2026-12/auditions/wublink
```

## 15. Drust, VenerableBaize: voice and SFX (10 Dec 2026)

**Brief.** The cue names and times come from the Titan session's TITAN_BAIZE_CUES.md (10 Dec); his 30 clips are live. His character comes from BOSS_SHEETS.md section 3: starved, hoarse and devoted, and never a wolf howl, a stock lion or a dragon. He has no markers yet, so each cue's time is the clip contact.

**Generation.** Flow `8EATtX8W7uJnrc0b7u2N`, `eleven_text_to_sound_v3`, prompt influence 0.5. Ten cues, two takes each except Paw, which has four: 122 credits. The counter went from 33,196 to 33,318 of 40,000, with overage 0. Raw files are in `raw/drust/`; the processed files are in `auditions/drust/`.

| Cue | Use | Lead on measurement (pick by ear) |
|---|---|---|
| Drust.Breath | idle loop | **ab loop** (6 s, -28 LUFS) |
| Drust.Roar.Wake | his first sound | **a**: it breaks at 0.45 s and opens by 0.9 s, the cracked-then-full shape. b's events come late, at 1.9 s. |
| Drust.Roar.Crimson | Transform, 45% | **b**: lower, with crystal events from 0.88 to 1.78 s that rise toward 1.55 s |
| Drust.Transform (SFX) | Transform: ice crack, then crimson crystal | **b**: the crack lands at 0.15 s, and it is 4 LU louder than a |
| Drust.Huff | circling | **a**: two huffs, at 49 and 611 ms |
| Drust.Rumble | circling | **a** |
| Drust.Click | circling | **b**, stronger on phones |
| Drust.Hiss | hit | **a**: 0.42 s and cut short |
| Drust.Call | Death, after 1.7 s | **a**. b sits at -33 LUFS on phones, too low and dark to carry. |
| Drust.Paw | 4 per walk cycle | **a, b, d** in rotation. c is the weakest on phones. |

The circling sounds and the Call are levelled at -24 LUFS, the quiet class, and the roars, Transform and Hiss at -18. Every take passes the phone check.

**Not made.** His Mourning Bell toll belongs with the bell build (C15). Victory has no sound: he turns back to her and breathes, which the Breath loop covers.

**Status.** Nothing is uploaded. Uploading needs the creator's yes, and the audio quota is shared with Skarn's and Hester's sets.

**Re-run:**

```
python -I outputs/research/sfx-auditions-2026-12/scripts/process_auditions.py --set drust --libs <dir> --raw outputs/research/sfx-auditions-2026-12/raw/drust --out outputs/research/sfx-auditions-2026-12/auditions/drust
```

## 16. Boss footfalls: Cairn's step, and the Footfall marker hook (10 Dec 2026)

**What it is for.** The orchestrator's brief, from the creator's call that the Titan's "steps should be heavy". `Footsteps.luau` now listens for each boss clip's `Footfall` marker (value `L` or `R`). On each marker it plays that boss's step at the foot through SpatialAudio, using `SfxCues.BossStep`:
- `CairnFootfall` for the Titan.
- `DrustPaw` for Baize. Its takes are in section 15.

Each key plays nothing until its take is uploaded.

**Generation.** Flow `jts9ynV1rvu0cio9FnyU`, 3 takes each of a walk step and a run step, 18 credits. The counter went from 33,318 to 33,336, with overage 0. Raw files are in `raw/cairn_steps/`; the processed files are in `auditions/cairnsteps/`.

| Take | Length | Phone (LUFS) | Note |
|---|---|---|---|
| Cairn_Footfall a, b, c | 0.42 to 0.46 s | -25.1, -27.0, -24.9 | **c**, then **a**. Each is one deep knock (centroid 120 to 240 Hz). None has the heel-then-settle gap the sheet asks for, so the ear decides whether one knock reads as a headstone. |
| Cairn_FootfallRun a, b, c | 0.59 to 0.67 s | -32.6, -36.1, -32.1 | All three fail the phone check (-30). The game wires one step per boss, so the run variant is not used. If it is wanted, run `phone_layer` on these rather than regenerating. |

**Status.** Nothing is uploaded. Uploading CairnFootfall and DrustPaw needs the creator's yes.

**Re-run:**

```
python -I outputs/research/sfx-auditions-2026-12/scripts/process_auditions.py --set cairnsteps --libs <dir> --raw outputs/research/sfx-auditions-2026-12/raw/cairn_steps --out outputs/research/sfx-auditions-2026-12/auditions/cairnsteps
```

## 17. Effect recipes and the measure gate (10 Dec 2026)

From the creator's reference videos (`docs/reference/creator-videos-2026-12-10/04_vfx_sfx_reverse.md`, sections 2a and 4, items 1 and 5).

**Recipe format.** Each effect gets one JSON file in `recipes/`, holding:
- `beats` (seconds from contact);
- `targets`;
- a master `mix_chain`;
- one entry per layer: `name`, `role`, `at`, `gain_db`, `jitter_ms`, `beat` (for the hit the gate times), `chain`, and a `source` with `file`, `start`, `dur`, `sha256`, `licence`, `credit` and the generation id.

The first recipe is `recipes/colossal_hammer_slam.json`. It restates the v9 slam mix as data: 11 layers, 10 ElevenLabs takes and the CC0 `impact_big.wav`.

**Gate.** `scripts/sfx_gate.py` checks:
- **Recipe:** every field is present, each file matches its sha256, and each licence is ElevenLabs, CC0 or CC-BY with a credit.
- **Threat marks:** no layer reuses Bell, ShenJadeChime, BasinGong or the deflect mark.
- **Loudness:** integrated LUFS within 2 of -18.
- **Peak:** true peak at or under -3 dBTP.
- **Onset:** each beat-tagged hit within 17 ms of its beat.

It prints PASS or FAIL per check and exits 1 on any failure. Every stem must pass before an upload ask.

**Results:**
- `slam_v9.wav` fails the peak check: it was normalised to -1 dBFS before these targets existed.
- `mix_slam.py` gained `--peak-db`. The default of -1 still reproduces v9 sample for sample.
- `slam_v10.wav` is v9 with the master peak at -3.1 dBFS. It passes 5 of 5: -18.6 LUFS, -3.09 dBTP, and the crack onset 1 ms ahead of contact.
- A recipe with faults injected (wrong sha, CC-BY-NC, a missing field, a BasinGong cue, contact 66 ms off) fails 3 of the 5 checks.

**Not checked:**
- Nobody has listened to v10. It is v9 2.1 dB quieter, with no other change.
- The onset check times only the beat-tagged contact. The other layers' starts come from the recipe, not from measurement.

**Commands:**

```
python -I outputs/research/sfx-auditions-2026-12/scripts/sfx_gate.py --libs <dir> outputs/research/sfx-auditions-2026-12/recipes/colossal_hammer_slam.json outputs/research/sfx-auditions-2026-12/vfx/colossal_hammer/slam_v10.wav --impact-s 2.434
```

To render v10, give the slam folder plus `batch4c/F13_rock_scree_scatter_a.mp3` together as `--raw`:

```
mix_slam.py --beats work/styl-vfx/video/ink_slam_v8.beats.json --length 8.148 --grind --peak-db -3.1
```

## 18. Cairn's rock magic: SlabSweep, CairnMaul, HeaveStone (10 Dec 2026)

**What it is for.** The creator asked: "his arm can extend to become a sword or hammer, he can hurl boulders". The orchestrator approved the moveset: the Titan session's `TITAN_ROCK_MAGIC_DRAFT.md`, as ruled at 16:37. There are four sounds and no voice. They are heavy and slow, for his 5.8-scale body.

**Generation.** Flow `mIxKkBhBaX4uAWno2lWs`, 3 takes for each sound, 75 credits; usage went from 33,336 to 33,411 with overage 0. Raw files are in `raw/cairn_rock/`, processed files in `auditions/cairnrock/` (listening page `index.html`).

| Sound | Plays on | Takes (phone LUFS) | Pick by measurement |
|---|---|---|---|
| Cairn_RockGrow | The marker `RockGrow1`, as the blade or hammer grows (0.2 to 1.2 s) | a -26.5, b -29.9, c -28.3 | **a**: the brightest (centroid 551 Hz) and the most crack attacks, so the cracks read on a phone. Runner-up c. |
| Cairn_RipHeave | HeaveStone, ripping the boulder up and lifting it (0 to 2.4 s) | a -26.8, b -26.7, c -27.3 | **b**: the tear starts at 19 ms, then a long grind. a is nearly the same. |
| Cairn_BoulderBurst | HeaveStone landing, or the pillar burst | a -34.1, b -29.5, c -28.2 | **c**: a fails the phone check (all sub, 99 Hz), and b only just passes. |
| Cairn_HammerBite | CairnMaul impact at 2.6 s, then the wrench free (to 4.6 s) | a -23.7 I, b -22.5 I, c -26.8 I | **b**: 2.07 s with a clear impact, a gap, and the grind (attacks at 29, 177, 382 and 472 ms). |

**What I did not check:**
- Nobody has listened to these, and the picks come from measurements alone. Final picks are agreed with the Titan session.
- The takes are not cut to the clip markers yet: the clips don't exist.
- There is no Blade sound for SlabSweep's sweep itself. The draft asks for 4 sounds at most, so the sweep shares RockGrow for the growth, and its swing is the existing heavy whoosh family.

**Status.** Nothing is uploaded. The 4 uploads wait for the creator's yes, asked together with the boss voice batch (BOSS_VOICE_SFX section 3, update of 16:45).

**Picks and anchors agreed with the Titan session (16:50).**
- Picks: RockGrow a, RipHeave b, BoulderBurst c, HammerBite b.
- Marker names are fixed: `RockGrow1`, `RockGrow2` and `RockGrow3` (about 0.2, 0.55 and 0.9 s), `Impact` (SlabSweep 2.3, CairnMaul 2.6), `Release` (HeaveStone 3.0) and `Crumble` (SlabSweep 3.6, CairnMaul 4.0).
- RockGrow starts on `RockGrow1`, and its cracks fall at about 0.35 to 1.4 s.
- RipHeave starts at the clip's start, so its grind from 1.8 s rides the lift (1.3 to 2.4).
- HammerBite starts on `Impact`, so its 2.1 s fills the wrench-free window (2.6 to 4.6).
- BoulderBurst plays at landing, on the server's cue (timed by Combat).
- `Crumble` stays silent for now. If it gets a sound, the candidate is `vfx/colossal_hammer/slam_settle_c.mp3` (dust with cooling ember ticks, cut short), which would take one more upload.
- The times are draft values until the clips are baked.

**agy's listening audit and a v2 attempt (16:55).**
- agy listened to the takes (the report is in the orchestrator's notes folder, `CAIRN_ROCK_SFX_AGY_AUDIT.txt`) and ranked all four of my picks first.
  - It called HammerBite b and BoulderBurst c ready to ship. HammerBite's wrench grind should come up 2 to 3 dB when it is cut.
  - It asked for RockGrow and RipHeave to be regenerated:
    - RockGrow should have three distinct locks with root creak.
    - RipHeave should hold a rising strain through the lift (1.3 to 2.4 s).
- The v2 prompts (nodes `Cairn_RockGrow2` and `Cairn_RipHeave2`, 3 takes each, 39 credits) measure no better:
  - RockGrow2: all three fail the phone check (-31.5 to -33.3), with two or three attacks over about 1.1 s. That is not three locks.
  - RipHeave2: all three are down 20 to 25 dB by 1.8 s and silent by 2.2 s, so there is no rising strain.
- No v2 take replaces a v1 pick. Since generation does not follow these asks, the fix is to build each sound from layers when the clips are baked, using the recipe format in section 17 and cutting to the real marker times:
  - RockGrow: three crack-and-scrape hits cut from the v1 takes and placed on `RockGrow1`, `RockGrow2` and `RockGrow3`.
  - RipHeave: b's tear, then a low-passed grind (from HammerBite b's tail, or `slam_wave_c`) swelling under it from 1.3 to 2.4 s.
- I did not send v2 to agy. The measurements already rule it out.

## 19. Blood Moon domain cast, for styl-vfx (10 Dec 2026)

**Brief.** From the STYL VFX chat (the orchestrator relayed the creator's request), with the beat sheet in `outputs/research/styl-vfx/BLOOD_MOON.md`, section "Ours: beat sheet". It asks for 12 keys across a 15 s arena-wide cast, each with a start time and length. Its provisional home is Hester's phase-two opening, which is not wired yet.

**One key added.** The sheet says the drone "carries on" through the hold (7.6 to 9.2 s), and Eclipse chokes it off at 9.2. Rise lasts only 2.4 s, though, so it ends at 4.8, and no key covers 4.8 to 9.2. I added `BloodMoonDrone`, a loop, to fill that gap and told styl-vfx.

**Generation.** ElevenLabs flow `qycu8mpPFsFEAvcaqPqo`, sound effects v3, prompt influence 0.5. Each length is the brief's plus about 0.2 s, so the takes can be trimmed.
- Two takes per key, three for Pillar, 159 credits.
- Eclipse v2: three takes at influence 0.6, 9 credits.
- The counter went from 33,450 to 33,618 of 40,000. Overage stayed at 0, and 1,482 credits remain above the 4,900 floor.
- Raw files are in `raw/blood_moon/`, processed files in `auditions/bloodmoon/`. Run with `process_auditions.py --set bloodmoon`.

**agy's listening pass.** agy said it heard all the files and ranked every key; its report is quoted below. Its picks match the measurements: the darker takes have the lower spectral centroids.

| Key | Pick | Note |
|---|---|---|
| BloodMoonPool | a | Viscous swell with sub weight, no splash. b is lighter and bubbly. |
| BloodMoonFlood | b, trimmed to 0.8 s | The bronze ring at the end is soft. Lift its tail when cutting. a's ring is barely there. |
| BloodMoonDrop | a | Clean sub drop and duck. |
| BloodMoonRise | a | Dark wordless swell that peaks at the end. b is brighter and more musical. |
| BloodMoonDrone | a_loop | Steady, with a clean loop. The a+b chain jumps at the 4 s join, so do not use it. |
| BloodMoonPillar | a and b, rotated | c is brighter and thinner; use it only with its highs tamed. |
| BloodMoonRing | b | Warm bronze scrape. a screeches like a sword. |
| BloodMoonLock | a | Tight clank with a dark bronze ring. |
| BloodMoonEclipse | Eclipse2 a | Both v1 takes sound like a human gasp. v2 a is clean (below). |
| BloodMoonCollapse | a | 0.73 s, cuts to near silence. b is half length and thin. |
| BloodMoonBurst | a | Muffled boom, long tail, no crack. b opens with a snap, which breaks the brief. |
| BloodMoonSky | a | Sub rumble under dark wind. |
| BloodMoonRecede | a, short | The processing trim cut the quiet start, leaving 0.97 s against a 1.6 s brief. Re-cut from the raw 1.76 s rather than stretching it. b is too short. |

agy's verdict on the whole set: "only `BloodMoonEclipse` breaks immersion". Every other pick sits together as one spell.

**Eclipse v2.** The prompt names a non-human vacuum air-suck and bans breath, gasp and inhale. The takes are `BloodMoonEclipse2_a/b/c`, 0.62 to 0.68 s, at -24.2 LUFS. agy heard them and picked **a**: no breath or voice; cold inward suction as the drone chokes off; a crisp end transient. b has a faint throat-like formant, and c a whispered-inhale hiss. Pick a.

**Uploads.** None yet. These go into the creator's yes together with the boss voice batch and Cairn's rock magic.

## 20. Skarn's storm effects, for styl-vfx's WyrmEffects (10 Dec 2026)

**Brief.** These 7 keys come from the STYL VFX chat, and `WyrmEffects.luau` already calls them through `SpatialAudio.at`. They are separate from Skarn's body sounds (section 13). The tone is dry, cracking, high-voltage real lightning with thunder weight: no sci-fi zaps, no synth whooshes. Everything sits under his roar and the player's hits. So every key is in the quiet one-shot class, -24 LUFS integrated and at most -6 dBTP, against the -18 used for hits.

**Generation.** ElevenLabs flow `Gr52gCkoHdXfjcl6Kme1`, sound effects v3, prompt influence 0.5. Three takes each of MarkCrackle and BoltStrike, two each of the rest: 94 credits. StormGather v2 was three takes at influence 0.65: 33 credits. Raw files are in `raw/skarn_fx/`, processed files in `auditions/skarnfx/`. Run with `process_auditions.py --set skarnfx`.

**agy's pass.** agy heard all 16 takes:

| Key | Pick | Edit or note |
|---|---|---|
| Skarn_MarkCrackle | b | Sparse dry sparks over a hum; stacks 7 deep cleanly. Tame the small peak at 0.46 s. a is flat with a steady top hiss; c opens hot. |
| Skarn_BoltStrike | b, then a | b: a dry crack on frame 1 (12 ms lead-in), a controlled roll and a clean hiss. a is heavier and needs a high-pass under 70 Hz on its tail. c double-cracks at 0.23 s, which clashes with the 0.24 s spacing, so drop it. |
| Skarn_GroundImpact | a | Ready as is. |
| Skarn_SweepGust | a | Ready as is. b is a tonal swoosh like a wing, the very thing the brief excludes. |
| Skarn_BreathStream | a | Trim to 3.2 s and dip 6 to 10 kHz. b is a 0.25 s puff, unusable. |
| Skarn_StormGather | v2 (below) | Both v1 takes put the thunder at 0.75 to 1.9 s and then fade. |
| Skarn_TailCrackle | a | Its snap lands at 0.92 s, so play it 0.13 s later (or pad it) to put the snap on 1.05 s. b peaks early and has no snap. |

agy on the set: the picks "share one cohesive, dry mountain-storm palette".

**StormGather v2.** Quarter-second RMS levels: c builds steadily to about 2.2 s and then eases off over the last half second; a rises and holds level; b is loudest in the first 0.5 s, which fails.
agy ranked the v2 takes c, a, b. b brings back the early thunder. c: soft rumbles at about 1.9 and 2.4 s, no harshness. **Pick: `Skarn_StormGather_pick.ogg`**, which is take c with a -9 to 0 dB ramp over 0–1 s and +3 dB from 2.0 to 2.7 s, renormalised to -24 LUFS. Its quarter-second RMS now climbs steadily from -36 to -19 dB at 2.2 s. Peak is -8.5 dBTP.

**Upload status.** No uploads yet. The 7 picks join the batch that waits for the creator's yes, together with the Blood Moon and voice batches.

## 21. Swipe whooshes and the tip glint (creator video 09, 10 Dec 2026)

**Brief.** This is elevenlabs-sfx items 1 and 3 in `docs/reference/creator-videos-2026-12-10/09_swipes_and_motion_rules.md`. Each swing class (light, heavy, art) gets a whoosh that rises from about 100 ms before contact and peaks at contact. Heavies and arts also get a tip-glint ting that starts with the glint.

**Generation.** ElevenLabs flow `9kTjwlueu9uFfmlcwNsQ`: 15 takes, 33 credits. The first heavy takes jumped to their peak in about 30 ms, so I regenerated them as `Heavy2` with "builds from quiet, swelling louder as the blade comes closer". Raw files are in `raw/swipes/`, processed files in `auditions/swipes/`.

**Alignment.** `scripts/align_swipes.py` cuts each whoosh so its loudest 20 ms window is centred at 100 ms, keeps 450 ms after the peak, and fades in over 10 ms and out over 80 ms. It normalises to -18 LUFS, peaks at most -3 dBFS. Glints are cut so they begin 2 ms in, at -24 LUFS. The `_pick.ogg` files were then rechecked: every whoosh peaks at 100 ms.

**Trigger rule** (for Combat Systems or GameFeel). Play the whoosh 0.100 s before the contact frame. Its peak then lands on contact, well inside the one-frame tolerance. Play the glint on the glint's first frame. Today `GameFeelController` plays the stock `GithubWhooshHeavy` on each authored swing's release beat, not at contact - 0.1 s, so the timing needs a new hook there.

**agy's pass** (all 12 candidates heard):

| Key | Pick | Rise into the peak (-20 dB to peak) | Notes |
|---|---|---|---|
| SwipeWhooshLight | `SwipeWhooshLight_pick.ogg` (take c) | 90 ms | "Crisp, fast thin-blade air slice." a is a steel clink and b a metallic scrape; both dropped. |
| SwipeWhooshHeavy | `SwipeWhooshHeavy_pick.ogg` (Heavy2 take a; c as the alternate) | 78 ms | "Dark, weighty polearm air-cut with heavy wake." |
| SwipeWhooshArt | `SwipeWhooshArt_pick.ogg` (take a, head trimmed 15 ms to put its peak on 100 ms; b as the alternate) | 96 ms | "Broad, forceful qi-wind slash." c has a whip-crack spike, so it is dropped. |
| TipGlint | `TipGlint_pick.ogg` (take b) | starts instantly, peaks at 25 ms | "Delicate tiny high-steel glint, not a bell or chime." |

agy says the three whooshes read as three distinct weights of one family. A slightly longer tail on Art would widen the gap.

**Upload status.** Not uploaded. These go in the batch waiting for the creator's yes. Hit-layer item 2 waits for the freeze length Combat Systems is piloting.

**Section 20 follow-up (styl-vfx, 10 Dec).** The tell before the arrival is only 1.6 s, so I cut `Skarn_StormGather_short_pick.ogg` from take c: 0.70 to 2.45 s of the take, ramped from -12 dB to 0 dB, at its loudest from 1.3 to 1.6 s, then out by 1.75 s. It is -24 LUFS and peaks at -9.4 dBTP. The second inner rumble lands just before the arrival. styl-vfx's timings:
- TailCrackle starts at the tell + 0.13 s.
- BreathStream fades out over 0.1 s and stops at 3.2 s.
- BoltStrike uses take b only.

**Section 19 follow-up (11 Dec): the Recede re-cut.** `BloodMoonRecede_pick.ogg` is take a with its near-silent first 0.16 s trimmed. It keeps the rise and the liquid close at 1.5 s, and is 1.60 s long. The automatic processing had cut it to 0.97 s. It sits at -26.9 LUFS, because the close's peak is held to -6 dBTP. It replaces take a in the Blood Moon upload batch. agy has not heard it: agy's sign-in had expired.

## 22. agy's ear pass on the held boss sets (11 Dec 2026)

agy heard all 101 takes in §13 (Skarn v2, 60 takes) and §14–16 (Hester's blink, Drust, Cairn's footfalls, 41 takes). Its full notes are in `agy/2026-12-11_bossB_skarn.md` and `agy/2026-12-11_bossA_drust_wu_cairn.md`.

**How picks were decided.** The measured pick stays when agy calls it usable. It changes when agy finds a fault in it that the other take doesn't have, unless the measured pick was chosen for timing that the other take lacks. In that case the pick stays and gets the edit agy names.

**Picks that change:**

| Cue | Was | Now | agy's reason |
|---|---|---|---|
| Skarn Roar | a | **b**, with edit | a opens as a stock dragon roar (agy: regenerate). b's metal grind is better. Edit: a short thunder lead-in, and cut 600 Hz–1.5 kHz. A regenerated take after the creator's answer is the better fix. |
| Skarn ChainGrind | b | **a** | b has a harsh high screech. This disagrees with the measured centroid (b 2.7 kHz, a 4.6 kHz); the ear wins. |
| Skarn ThunderRing | b | **a** | b ends on a gong-like ring, the exact risk §13 flagged. a ends in a dark iron ring. |
| Skarn BreathInhale | b | **a** | b rasps in the upper mids. agy hears a as a deep draw, not hiss. |
| Skarn WingBeat | a, c, b_phone | **a, c** | agy hears every `_phone` file as thin and boxy. Two variants are enough. c gets a 2–4 kHz lift. |
| Skarn HitGrunt | a, b, c, d | **a, b, c** | d is a drier, generic grunt |
| Drust Huff | a | **b** | a sounds small and light, like a human nose |
| Drust Hiss | a | **b** | a is thin, with harsh sibilance |
| Hester WuTeleportGather | b | **a**, trimmed to 0.50 s | b stops abruptly at its peak |
| Hester WuVanish | a | **b** | a is a cartoonish "bloop" (agy: regenerate). b is a cold whip snap. |
| Hester WuVanish_P2 | b | **a** | b is thin and hissy. a still passes the phone check (-24.3). |
| Hester WuTeleportGather_P2 | either | **a** | b's sizzle is harsh |

**Picks that stay, with agy's edit:**
- **Skarn:**
  - PostureGroan v1 b: carve the two heaves apart.
  - BreathRoar b: none needed.
  - DeathCry a: none needed.
  - TakeoffBeat b, LandFlare b, VanishWrap b and IdleBreath a: both takes are usable, and the measured reasons hold.
  - Bite a: agy hears a heavy clamp, so the planned regeneration is dropped.
- **Drust:**
  - Breath ab loop: crossfade the A/B splice.
  - RoarWake a: tame 3–5 kHz.
  - Transform b: tame the sharpest highs; it keeps the crack at 0.15 s.
  - Click b, Rumble a, Call a and Paw a, b, d: no edit.
- **Cairn:** Footfall c, then a. agy hears the heel-then-slab settle that the measurement could not see.

**Still open:**
- **The three Skarn voice takes held for upload** (HitGrunt a, PostureGroan V2, DeathblowCry b):
  - HitGrunt a: usable.
  - DeathblowCry b: usable once its growl tail is faded, which is the trim already planned.
  - PostureGroan V2: if the held take is a, agy calls it a whimpering yelp and wants it regenerated. V2 b is usable once its human layer is buried lower.

**Rulings (Orchestrator, 11 Dec):**
- **The 12 changes:** taken. Where the measurement and agy disagree on character (a stock dragon, a gong, a cartoon bloop, thinness), the ear wins. The "Was" column keeps each measured pick, so the Studio check can overturn one with evidence.
- **Roar:** `Skarn_Roar_b_edit.ogg`, made with `scripts/roar_b_edit.py`. 600 Hz–1.5 kHz is scooped 5 dB. ThunderRing a's thunder roll is low-passed at 400 Hz and swells in 0.15 s ahead of the roar, fading out by 0.7 s. ChainGrind a sits 16 dB down under the roar. It is 2.06 s long, at -18.0 LUFS with a -6.0 dBFS peak.
  - agy, pass 1: the unfiltered thunder sounded like a bright clap pasted on the front.
  - agy, pass 2: ranked first. The swell "rolls convincingly in his throat", with a slight seam where the voice enters. The grind is audible but buried. The roar still leads with the creature over the weather, which is the regenerated roar's job. That is longer than the 1.6 s DescendingThunder window (a was already 1.83 s), so the Wyrm chat sets its clip offset. A regenerated roar waits for the boss batch.
- **PostureGroan V2:** the held batch (`assets/SKARN_SFX_UPLOADED.json`, note) names no take, so it is **b** (`Skarn_PostureGroanV2_b.ogg`), with the human layer buried lower at upload time. No regeneration.
- **DeathblowCry b:** stands, with the tail fade.
- **WingSweepWhoosh: a_phone stays (live id 129394466913284).** The Wyrm chat recorded it in the w29j WingSweep (`Downloads/w29j/skarn_rebake_w29j_B_high_wingsweep.mp4`), played as the game plays it: volume 0.9, rolloff 30–320 studs.
  - **Near, about 70 studs:** it peaks at -28 dB RMS against about -40 dB of ambient. agy heard it pass, landing on the wing fold.
  - **Far, about 280 studs:** agy hears it as fainter but audible. The level shows no rise, but the camera was partly behind a snow ridge, near the edge of the rolloff.
  - Played in the scene, the thinness agy heard in isolation doesn't show, so a and b are not uploaded.

**New uploads that replace a live sound id** (each needs the creator's yes; every other §22 change is to sounds not yet uploaded):

| Key | Live id (take) | Replacement file | Size |
|---|---|---|---|
| `Skarn_Roar` | 108733711007851 (a) | `auditions/skarn2/Skarn_Roar_b_edit.ogg` | 19,975 B, 2.06 s |

`Skarn_WingBeatA` (take a) and `Skarn_WingSweepWhoosh` (a_phone, kept after the Studio check) are unchanged.

**Needs regenerating** (after the creator's answer; about 3 credits a second): Skarn Roar, Drust RoarWake b and Call b (neither is picked), Cairn Footfall b and FootfallRun b (not picked), and WuVanish a (replaced by b). Only the Roar matters; the rest are spare takes.

## 23. Skarn_ThunderRoll, for styl-vfx's Descending Thunder redo (11 Dec 2026)

This is the tail after the volley's seventh bolt, as the storm eye collapses. It starts 0.15 s after the last strike and plays once from the eye, about 46 studs above the court. It must start soft, already rolling, with no crack (the bolts carry those), swell for about the first third, then die away.

- **Generated:** 4 takes for 32 credits, out of the Orchestrator's 300-credit allowance for the Thunder redo. They came back 25 s long, because the length setting didn't take.
- **Cut:** `scripts/thunderroll_cut.py` takes a 2.45 s window from each, then shapes it: 30 Hz high-pass, a 60 ms entry, a 1.6 s die-away, -18 LUFS with the peak at or below -3 dBFS. Output is in `auditions/skarn_thunder/`. Takes a, b and d come out at -20 to -19.5 LUFS because the peak cap holds them down.
- **Pick: b** (`skarn_thunderroll_b.ogg`, 20,389 B, 2.45 s). It is agy's first pick, and the only one it heard as soft, already rolling, swelling, then receding like distant mountain thunder, with no click or abrupt cut-off.
- **Was c** on measurement: it swells the most, 13 dB in the first 0.4 s. agy hears that surge as too sudden, with a roar of rushing air that leans toward an explosion. c is the alternate.
- **Last two:** agy finds a too smooth, a sub-rumble near an engine hum that would sink under the rain. d starts with a noisy burst, carries rain-like hiss, and wobbles.
- **agy's ideas to push b further, not done:** a touch of 40–70 Hz sub, a dark valley reflection, or a longer secondary roll if the window can grow 0.8–1.2 s.
- **Upload:** held with the Skarn storm batch until the creator says yes. `Skarn_ThunderRoll` has no id yet, so it stays silent in game.

## 24. Skarn's storm-eye sounds, for the Descending Thunder redo (11 Dec 2026)

These are three new acts in the eye's second pass, asked for by styl-vfx. Times are seconds from the Telegraph cue. All three play at the eye, 64 studs over a 150-stud court.
- **Spend:** 4 takes each, 96 credits, so 128 of the Orchestrator's 300 are used. Each take came back 8–25 s long.
- **Cut:** `scripts/eye_cut.py` searches each take for the window that fits its shape, then shapes and levels it into `auditions/skarn_eye/`. Its rules are in the script's header.
- **Ear rule:** the ear wins on character, and "was" keeps the measured pick.

| Sound | Plays | Pick | File, size | Was | Alternate |
|---|---|---|---|---|---|
| `Skarn_EyeDrone` | 0–2.7 s, under StormGather; styl-vfx fades its hard end | **b** | `skarn_eyedrone_b.ogg`, 24,874 B, 3.0 s, -22 LUFS | b | a |
| `Skarn_EyeOpen` | 0.25–1.0 s | **a** | `skarn_eyeopen_a.ogg`, 10,415 B, 0.8 s, -20 LUFS | a | b |
| `Skarn_EyeFall` | 2.69 s, then the ThunderRoll at 2.79 s | **b** | `skarn_eyefall_b.ogg`, 16,655 B, 1.6 s, -19 LUFS | d | d |

- **EyeDrone b:** a dark sub-and-bass pressure rumble that gathers through the first 1.2 s into a steady bed. agy hears no transient. It has a small dip at 1.3–1.6 s and eases slightly before the cut.
- **EyeDrone, the others:** d is the deepest, but agy hears it as too fast to arrive, and its pumping makes it unsteady.
- **EyeOpen a:** an airy upward rush with a white-hot hiss of wind and static, and almost no low end. agy hears a small jump at 0.65 s.
- **EyeOpen, the others:** c is a dark roar that steps on the drone, and it cuts off hardest.
- **EyeFall b:** a heavy downward whump that peaks at about 0.33 s and washes outward. agy hears it handing over cleanly to the ThunderRoll.
- **EyeFall d:** measures least muddy against the roll, but agy hears it as a compact blast, not a court-wide wave.
- **EyeFall c:** agy hears a sag, then a surge, that piles 80–600 Hz onto the roll's peak. Don't use it.
- **EyeFall a:** fits no window (a sharp jump from near-silence) and isn't cut.
- **EyeFall against the roll, measured (b):** b sits 6 dB above the roll below 80 Hz, and 5–7 dB under it from 80 to 800 Hz. The two files summed peak at -1.5 dBFS. In game they play as separate Sounds.
- **agy's ideas, not done:**
  - EyeDrone: even out the 1.3–1.6 s dip and keep it climbing into the cut.
  - EyeOpen: smooth the jump at 0.65 s and give it a 0.15–0.25 s tail.
  - EyeFall: take 2–3 dB off 100–300 Hz after 0.5 s, and add a little 2–4 kHz dust grit.
- **Upload:** held with the Skarn storm batch until the creator says yes. These sounds have no ids, so they stay silent in game.

## 25. DrustPaw on stone (11 Dec 2026)

Drust fights in BambooPass on a Pillar court. CampaignTerrain puts rock under leafy grass there, and snow only above 96 studs, so the snow paw from §15 is on the wrong ground. The Orchestrator approved 4 stone takes for 32 credits, outside the Skarn allowance. Brief: one heavy padded paw set down on worn stone, low weight first, then a short dry claw click; no snow, no grit.

- **Cut and level:** set `drustpaw` in `scripts/process_auditions.py` writes `auditions/drustpaw/`. Every take keeps its single step, 0.50 to 0.54 s, levelled to -24.0 LUFS momentary max.
- **Blind test:** agy heard the four stone takes and snow take a under neutral names. Snow a was raised 0.9 dB to match the stone set's level.

| Rank | Take | agy hears |
|---|---|---|
| 1 | **stone a** | Heavy padded weight on bare stone, then a tight dry claw click about 60 ms later, with almost no tail. Stays crisp at 3–7 steps a second. Strong sub-bass may boom a little when two paws stack. |
| 2 | stone c | Very heavy thud. The click is weak and late, and a scuff at 220–320 ms would spill into the next step. |
| 3 | stone b | The sharpest claw click, but a double thump that sounds like a stutter, and a gritty tail. |
| 4 | stone d | Softer and hollower, with a wide "da-dum" and a gritty tail. |
| 5 | snow a | Snow or gravel crunch, no claw click: against the brief. |

- **Pick:** `DrustPaw` = `auditions/drustpaw/steps/Drust_PawStone_a_s1.ogg`, 0.50 s, one step.
- **Was:** stone b on measurement. It has the clearest thud-then-click attacks (22, 106 and 220 ms), but the ear hears those as a double step.
- **Fallback:** snow a stays the fallback only if Drust's court turns out to be snow.
- **Upload:** done 12 Dec on the creator's yes, with CairnFootfall (Footfall c). DrustPaw is 98580104323164 and CairnFootfall 118350916034375, both Approved; ledger `assets/BOSS_STEP_SFX_UPLOADED.json`, commit 7170d521.

## 26. The player's steps on dirt, grass, sand, mud, wood and water (12 Dec 2026)

The creator, 12 Dec 20:00: "everything ... needs its unique sfx, foot crunching on the ground". Only stone and snow had steps of ours. Every other floor played Roblox's stock `Running` loop for the player, and nothing at all for guards.

- **Generation:** flow `R8vGrGIgua61WFlycjGH`, 12 takes (2 per surface, about 4 s each), 96 credits. The wording is the same as for `steps_stone` and `steps_snow`, one surface each, at influence 0.3. Raw files are in `raw/ground_steps/`.
- **Cut and level:** set `groundsteps` in `scripts/process_auditions.py` writes `auditions/groundsteps/`. Each step is levelled to the live stone and snow level (-28.8 LUFS momentary max, read from `auditions/metrics.json`), so walking from stone onto grass doesn't jump in level. Every take kept 5 to 10 clean steps.
- **Blind test:** agy heard the twelve sheets under shuffled names, beside the live stone sheet.

| Surface | Pick | Measured pick | Why the pick |
|---|---|---|---|
| Dirt | **a** | a | Agreed. b has heel-toe double hits and uneven crunch. |
| Grass | **a** | b | agy: b is long broom-like swishes with little boot in them. a is tight and reads as grass and leaves, though a little light. |
| Sand | **b** | a | agy hears wind hiss and rumble under a. Measured, a's floor sits 2 dB higher (-17 against -19 dB under the step peak). |
| Mud | **a** | a | Agreed. b's suction pops stand out on fast repeats. |
| Wood | **a** | b | agy: b is cavernous, with plank creaks on some steps. Measured, b's last 20 ms is only 53 dB under its peak against a's 81, so its reverb is cut off. |
| Water | **a** | b | agy: b is sloshier, with plunge outliers and chopped tails. Measured, b's floor is 6 dB higher. |

- **Loudness:** agy hears grass a slightly quieter and water a slightly hotter than stone, at the same measured level. If that holds in game, set it per key in `SfxCues.Step`, not in the files.
- **Not measured:** consistency (step-to-step spread) picked b for grass, wood and water. It misses noise floors and cut tails, which the ear catches.
- **Wiring, on upload:** one `StepRegions` row per surface from the uploaded sheet, and the materials in `SfxCues.stepKey` (Grass/LeafyGrass, Ground, Sand, Mud, Wood/WoodPlanks, Water). Any floor still unmapped keeps Roblox's default, so nothing goes silent. Footsteps also reads a part's `AsuraStepSurface` attribute first (canon-world's stilled lake floor is Glass with `AsuraStepSurface = "Water"`).
- **Upload:** done on the creator's yes (12 Dec, "Yes, upload both"). Ids, regions and moderation are in `assets/GROUND_STEP_SFX_UPLOADED.json`; `SfxCues.StepRegions` and `stepKey` carry them. A part's `AsuraStepSurface` attribute wins over its material (`SfxCues.surfaceOf`), so the stilled lake's Glass floor plays water.

## 27. A swing whoosh for each weapon family (12 Dec 2026)

The creator, 12 Dec 20:00: "everything ... needs its unique sfx, ... sword swing". Only the Jian heavy had a swing of its own; every whiff played `GithubWhooshHeavy`. styl-vfx asked for one whoosh per weapon family (board, 20:31).

- **Generation:** flow `9kTjwlueu9uFfmlcwNsQ` (nodes copied from the section 21 swipe nodes for their short durations), 3 takes for each of 8 families, 93 credits. Durations: Unarmed 0.6 s, Dao 0.7, Odachi 1.0, TwinDaggers 0.6, ChainScythe 0.9, WarFan 0.7, Catalyst 0.8, Censer (Prayer of the Defiled) 0.9; influence 0.5. Raw files are in `raw/swings/`.
- **Cut:** `scripts/align_swipes.py` as in section 21: the loudest 20 ms sits at 100 ms and 450 ms are kept after it, at -18 LUFS. So each cue must start 0.1 s before contact. Generation ids and hashes are in `auditions/swings/manifest.csv`.
- **Jian and Guandao** keep the section 21 picks (`SwipeWhooshLight`, `SwipeWhooshHeavy`), which were played to agy beside these as references. Calamity Bone Cleaver takes the Odachi pick, because its animations already do. Heaven-Piercing Guandao takes the Guandao one.
- **Blind test:** agy heard the 24 takes under shuffled names.

| Family | Pick | Measured pick | Why the pick |
|---|---|---|---|
| Unarmed | **b** | b | Agreed. A dry sleeve snap. c is thin, and a sounds like a palm slap, which reads as a hit on a whiff. |
| Dao | **b** | a | agy: the cleanest broad saber cut. Measured, b swells for 121 ms before its peak and still sits 44 dB under it at the cut, so its start and end are clipped, but agy hears neither. |
| Odachi | **a** | c | agy: the heaviest arc with the least steel ring. c's ring ends abruptly. |
| TwinDaggers | **c** | c | Agreed. A clean one-two flick. |
| ChainScythe | **b** | b | Agreed. A whirr with a light chain rattle. a's clatter is denser and tires on repeat. |
| WarFan | **b** | b | Agreed. A rib snap opening into a papery sweep. c clicks when spammed. |
| Catalyst | **c** | a | agy: a wooden staff whoosh with a faint hum. b's hum is pitched and wears over hours. |
| Censer | **a** | c | agy: heavy, with a dull bronze lid-and-chain clink. b clanks. |

- **Measured:** the time from 20 dB under the peak to the peak, the fall after it, and the level at the cut. Unarmed rises in 25-31 ms and TwinDaggers in 45-50 ms; the rest in 75-100 ms.
- **Overlap:** agy hears the Catalyst pick close to the Guandao reference, both a deep wooden-pole whoosh. Revisit if they blur in a fight.
- **Timing, for Combat:** `Swing_<Weapon>` fires when the strike's active window opens. These peak 100 ms after they start, so either the window opens about 0.1 s before contact or the cue is played earlier. Raised on the board.
- **Wiring, on upload:** `Swing_<Weapon>_Light` and `Swing_<Weapon>_Heavy` in `PresentationAssets.Audio` (Combat's named-cue hook, `outputs/combat-system-2026-12-07/CUE_NAMES.md`). A weapon with no id keeps the stock cue, so nothing goes silent.
- **Upload:** done on the creator's yes (12 Dec). Ledger: `assets/ACTION_SFX_UPLOADED.json`. Each weapon's id sits under `Swing_<Weapon>` (every move kind; a named Swing also silences the stock whiff). They sound once Combat's named-cue branch merges; until then the stock whoosh plays.

## 28. Dodge, jump, landing, the flask, guard and stance breaks, and the grave robbers' dig (12 Dec 2026)

Silent or shared in the coverage audit, and asked for by styl-vfx (board, 20:26-20:36): the dodge, jump push-off and landing were silent; the flask had no sound; GuardBreak and StanceBreak shared the block sounds; the grave robbers' Dig marker had none.

- **Generation:** flow `9kTjwlueu9uFfmlcwNsQ`, 3 takes each of 8 sounds, 39 credits. Prompts, durations and generation ids are under set `actions` in `scripts/process_auditions.py`. Raw files are in `raw/actions/`.
- **Cut and level:** set `actions` writes `auditions/actions/` (one-shots: trimmed, high-passed, -18 to -27 LUFS momentary max, peaks at or under -3 dBTP).
- **Blind test:** agy heard the 24 takes under shuffled names.

| Sound | Pick | Measured pick | Length | Why the pick |
|---|---|---|---|---|
| Dodge_Player | **a** | b | 0.52 s | agy: the strongest sideways push and fullest cloth rush, and the most distinct from the jump. |
| Jump_Player | **b** | a | 0.48 s | agy: one compact push into a light lift. a's gravel crunch tires over dozens of jumps; c double-taps. Measured, b's tail floor is 36 dB under its peak, the highest of the three. |
| Land_Player | **c** | c | 0.52 s | Agreed. A two-boot thud. b has a metal clink that doesn't belong. |
| HealDrink | **a** | a | 1.60 s | Agreed. A clear cork pop and two gulps. b's wet throat finish tires. |
| HealLand | **b** | a | 1.12 s | agy: a warm shimmer that decays cleanly. c is a bright crystal arpeggio, too sparkly for the setting; a is faint and windy. |
| GuardBreak | **c** | b | 0.87 s | agy: a heavy smash, a torn-metal shriek and a clear stagger. b's stagger is weak and reads as an ordinary parry. |
| StanceBreak | **a** | b | 0.74 s | agy: a coarse skid into a weighty thud; b is the runner-up. c is close to a landing. a's thud comes at 0.46 s. |
| GraveDig | **b** | b | 1.25 s | Agreed. A shovel bite at 30 ms, then a dirt toss with an easy decay. a scrapes brightly and its tail cuts. |

- **Not measured:** attack position picked the earliest transient, which misses a sound that doesn't belong (a's crunch on the jump, b's clink on the landing), so agy's ear decides.
- **Overlap:** agy hears the dodge and jump close; the picks above are the pair that differs most.
- **Wiring, on upload:** `Dodge_Player`, `GuardBreak_<Actor>` and `StanceBreak_<Actor>` through Combat's named cues; jump, landing and the flask in their controllers; `GraveDig` on the robbers' Dig marker. Each keeps today's cue or silence until its id lands.
- **Upload:** done on the creator's yes (12 Dec). Ledger: `assets/ACTION_SFX_UPLOADED.json`. GuardBreak and StanceBreak are named after the defender, so `GuardBreakShatter` and `StanceBreakStumble` are listed under all 28 defenders (`GuardBreak_<Actor>`, `StanceBreak_<Actor>`); the stock `StanceBreak` stays as the fallback. Jump, landing (after 0.3 s airborne), the flask (the server's HealDrink, HealComplete and HealInterrupted cues) and the Dig marker play from `Footsteps.luau`.

## 29. Listen check in Play: steps, actions and swings in context (15 Dec 2026)

This in-Play check covers the uploaded sounds from §26-28.
- **Take:** `lt3` (two-lane take, 08:18-08:31), 60 fps, CPU 37%.
- **Videos:** three, each with its audio as a WAV, plus the captions: `A_steps_and_actions` (scripted, one sound after another), `B_swings` (scripted swings) and `R_real_walk_jump_attack` (real input).
- **Listener:** agy-worker. Claude also measured the RMS envelopes, of A and R only.

| Finding | Source | Action |
|---|---|---|
| `HealLand` (pick b) rings like a struck bell or chime in context. That breaks the rule that only bells ring. | agy, score 2/5 | Swap to take a, or regenerate with "no chime, no ring". This needs the creator's yes, since it means a new upload. |
| `Swing_ChainScythe` is loud against its neighbours, with a borderline metallic ping. | agy | Lower its in-game volume, or re-level it at upload. |
| `Swing_Odachi` sounds light for an odachi. | agy | Low priority. |
| 10 swings, all 6 surfaces of steps, plus jump, land, dodge and the flask drink all scored 4-5/5. | agy | Keep. |
| Take A ran 22.8 s, so `GuardBreakShatter`, `StanceBreakStumble` and `GraveDig` were not captured and `HealLand`'s tail was cut. | measured | Film those three in a shorter second take. video_capture keeps about 22 s. |
| R (real input): agy heard no footsteps, jump or landing; it heard a wind bed, one spoken line at about 14.5 s and a swing at about 16.5 s. The RMS envelope has an unexplained burst at 13.0 s. | agy and measured, not agreed | **Unproven in Studio, not failed** (orchestrator ruling, 15 Dec): footsteps, jump and landing don't run in Studio (R15 AnimationConstraint joints), so they need a live client. |

- agy's ranking is in the session's Downloads folder (`listen_lt3_1215/AGY_RANKING.md`), not in the repo.
- agy's onset times are perceptual estimates, about 1.5-1.9 s later than the captions. The RMS envelope does not confirm that offset.

### 29.1 Follow-up rulings (15 Dec)

- **HealLand candidate:** take **a** (`auditions/actions/HealLand_a.ogg`, 1.17 s). agy heard the three takes blind (X1=c, X2=a, X3=b, the live one):
  - a does not ring ("unpitched airy breath, soft whoosh, low-mid warmth"), fit 4/5;
  - b rings slightly (a high glassy overtone), 3/5;
  - c rings like a struck crystal, 2/5.
  - Measured, a is as loud as b (-23.4 against -24.0 LUFS-I, peak -12.1 dBTP), so it needs no re-level. The spectral meter rates all three takes tonal, so agy's ear decides.
  - Waiting on the creator's yes to upload a as `HealLand`. Uploading it is a new id.
- **ChainScythe and Odachi levels:** no change, because measured they already match the set.
  - Source files: ChainScythe and Odachi both peak at -16.8 LUFS momentary, against -16.2 to -18.0 for Jian, Dao, Guandao, WarFan and Catalyst.
  - In take B (onsets aligned on the envelope): ChainScythe -25.9, Odachi -25.7, against a median of -26.4 for the main swings.
  - A cut would leave them quieter than their neighbours. What agy hears as loud is ChainScythe's metallic ping (timbre), and Odachi's lightness is timbre too.
  - Retake C plays both beside Dao and Guandao for agy's re-rank. If the ping still stands out, ChainScythe joins the regenerate list for after the reconnect, and Odachi too if it still sounds light.
- **Retake C:** a single 17 s video of HealLand, GuardBreakShatter, StanceBreakStumble and GraveDig, then four swings, with capture started 2 s before the first sound (`work/sfx/listen/run_listen4.sh`).

### 29.2 Retake C (15 Dec, 14:20)

- **Take:** `lt5`, 60 fps. CPU was 96% at the first check; the recheck two minutes later read 63%, and 43% after the take. Recorded in `work/sfx/listen/takes_C.json`.
- **What was heard:** agy heard all 8 sounds. Onsets sit about 3.9 s into the capture.

| Sound | Fit | agy | Measured (momentary LUFS max) | Result |
|---|---|---|---|---|
| HealLand (live take b) | 3 | a soft bell-like shimmer tail | -25.5 | Confirms §29.1. Replace it with take a on the creator's yes. |
| GuardBreakShatter | 4 | heavy smash and torn-metal shriek, the loudest of the set; reads as scraping steel, not a bell | -18.2 | Keep. It is meant to be the loudest. |
| StanceBreakStumble | 4 | clear skid into a thud, but the thud is light | -26.1 | Optional regenerate (PROMPT_SHEETS F). |
| GraveDig | 5 | clear shovel bite and dirt toss | -23.3 | Keep. |
| Swing_Dao | 5 | clean | -26.7 | Keep. |
| Swing_ChainScythe | 2 | louder and harsher, with a metallic ping on both swings | -25.9 | Regenerate (F). The level matches Dao and Guandao, so the ping is what reads as loud. |
| Swing_Guandao | 5 | deep and weighty | -25.2 | Keep. |
| Swing_Odachi | 2 | thin, wispy and high, too light against the Guandao | -26.0 | Regenerate (F). |

agy's report is `listen_lt5_1215/AGY_RETAKE.md`, in the Downloads folder. Footsteps, jump and landing remain unproven in Studio.

### 29.3 HealLand take a live (16 Dec)

- **Upload:** creator's yes, 15 Dec ("Yes, upload"). Uploaded as `rbxassetid://71921761470433` (sha256 55bd0dba…); moderation Approved on 16 Dec. It replaces `87448160467372` (take b, which rang). Ledger: `assets/ACTION_SFX_UPLOADED.json`, with a `replaces` record. Commit f1268bdb.
- **Second listen:** agy, stated tool "native multimodal audio input": take a has no ring, 4/5; take b rings, 2/5. No human has listened yet.
- **Verify:** verify_all in a clean worktree at da618f3d plus the two files. Steps 1-13 passed; the place build passed after rojo was supplied to the worktree.
- **Play check:** Studio synced to f1268bdb. The player was wounded to 50/100 by a Play-only script and marked `AsuraPlaytestSeeded`. Pressing R:
  - HealDrink sounded 0.13 s after the press, and the new HealLand at 1.03 s, playing, parented to HumanoidRootPart at volume 0.70;
  - the gourd went from 3 to 2 charges;
  - measured TimeLength: new 1.172 s, old 1.115 s (+0.06 s tail).
- **Save:** DuplicateSiblingScan PASS (0 groups) and PreSaveAssetCheck PASS (56). Saved to Roblox as v720; not published.


## 30. Held batches A1, D, E and F generated (17 Dec 2026)

The creator's resume on 17 Dec unblocked the batches held since 14-16 Dec. The b76f1136 connector now passes array arguments: a read-only `get_generations` call with one id returned the take. The 59c33f38 connector is a free-tier account with 10,000 credits and was not used. Flow `7VAKuqokHXCaDSwnlj2C`, model `eleven_text_to_sound_v3`, influence 0.5, 12:25-12:50 UTC.

- **What:** 46 keys and 145 takes: A1 (36 keys, 3 takes each), D (Midnight Scythe swings and aura), E (Skarn steps, 4 takes each), F (Swing_ChainScythe, Swing_Odachi, StanceBreakStumble). Raw takes are in `raw/dec17/`; the levelled takes, `index.html` and `metrics.json` are in `auditions/dec17/` (`process_auditions.py --set dec17`).
- **Prompts:** as in PROMPT_SHEETS A1, D, E and F, with "Close and short, peaking at once. No voice, no music." added to every A1 row. Three block prompts lost their ring words so they cannot borrow the threat marks: Jian ("thin steel scrape, damped at once, no ring"), Odachi ("deep heavy steel clank, damped at once, no ring") and Catalyst ("faint jade hum, no ring").
- **Regenerated:** Hit_Guandao_Heavy and Hit_PrayerOfTheDefiled_Heavy. agy heard a bell or gong in all three first takes of each, so takes d-f use "dull, dead ... no ring, no bell, no gong" prompts at influence 0.6.
- **Cost:** 225 credits (213 for the batch, 12 for the regenerations). The account read 245 used of 35,894 after the main batch. No overage.
- **Ranking:** agy-worker listened in four slices (its stated tool: `read_file`, native audio). The measured order (`work/sfx/gen17/picks.json`) scores level miss, near-silent raw, peak later than 150 ms and decay to -30 dB. agy's pick wins where the two differ: it heard voices (Block_Guandao b, Hit_Odachi_Heavy b), chimes and pings that the meter cannot.
- **Scores:** 6 keys at 5/5, 33 at 4/5 and 7 at 3/5. The 3/5 keys are Block_Odachi, Block_TwinDaggers, Hit_HeavenPiercingGuandao, Block_HeavenPiercingGuandao, Swing_ChainScythe, Swing_Odachi and StanceBreakStumble.
- **Not done:** nothing is uploaded or wired. Each batch needs the creator's yes, and the keys need upload, registry and Play checks after it. Both regenerated keys got the same order from agy (e > d > f > c > a > b), which may be a lazy answer; the measurement prefers f for the censer.

| Key | agy order | agy pick | Measured first | Note |
|---|---|---|---|---|
| `Hit_Unarmed` | a > b > c | **a** (4/5) | b (differs) |  |
| `Hit_Unarmed_Heavy` | b > a > c | **b** (4/5) | b |  |
| `Block_Unarmed` | b > a > c | **b** (4/5) | b |  |
| `Hit_Jian` | a > b > c | **a** (4/5) | a |  |
| `Hit_Jian_Heavy` | b > a > c | **b** (4/5) | a (differs) | a has stray metal clink |
| `Block_Jian` | c > b > a | **c** (4/5) | c |  |
| `Hit_Dao` | b > a > c | **b** (4/5) | b |  |
| `Hit_Dao_Heavy` | b > a > c | **b** (4/5) | b |  |
| `Block_Dao` | c > a > b | **c** (4/5) | c | a and b ring slightly |
| `Hit_Guandao` | c > b > a | **c** (4/5) | c |  |
| `Hit_Guandao_Heavy` | e > d > f > c > a > b | **e** (4/5) | e | regenerated d-f; a-c gong-like |
| `Block_Guandao` | a > c > b | **a** (4/5) | b (differs) | b has a human grunt |
| `Hit_Odachi` | a > c > b | **a** (4/5) | a |  |
| `Hit_Odachi_Heavy` | a > b | **a** (4/5) | a | b has a human grunt |
| `Block_Odachi` | b > a > c | **b** (3/5) | a (differs) | a and c ring bell-like |
| `Hit_TwinDaggers` | b > c > a | **b** (4/5) | b |  |
| `Hit_TwinDaggers_Heavy` | b > a > c | **b** (4/5) | b |  |
| `Block_TwinDaggers` | a > c > b | **a** (3/5) | b (differs) | b chimes, c pings |
| `Hit_ChainScythe` | b > a > c | **b** (4/5) | b |  |
| `Hit_ChainScythe_Heavy` | a > b > c | **a** (5/5) | a |  |
| `Block_ChainScythe` | a > c > b | **a** (5/5) | a |  |
| `Hit_WarFan` | b > a > c | **b** (4/5) | b |  |
| `Hit_WarFan_Heavy` | b > c > a | **b** (4/5) | b | a rings like a chime |
| `Block_WarFan` | b > c > a | **b** (4/5) | b | a slight ping |
| `Hit_Catalyst` | b > a > c | **b** (4/5) | b |  |
| `Hit_Catalyst_Heavy` | a > c > b | **a** (4/5) | a |  |
| `Block_Catalyst` | a > b > c | **a** (5/5) | a |  |
| `Hit_PrayerOfTheDefiled` | a > c > b | **a** (4/5) | a |  |
| `Hit_PrayerOfTheDefiled_Heavy` | e > d > f > c > a > b | **e** (4/5) | a (differs) | regenerated d-f; a-c bell-like; agy gave both regen keys the same order, measured prefers f |
| `Block_PrayerOfTheDefiled` | b > c > a | **b** (4/5) | b |  |
| `Hit_CalamityBoneCleaver` | b > c > a | **b** (5/5) | b |  |
| `Hit_CalamityBoneCleaver_Heavy` | c > a > b | **c** (5/5) | c |  |
| `Block_CalamityBoneCleaver` | a > c > b | **a** (4/5) | a | b stray ping |
| `Hit_HeavenPiercingGuandao` | a > b > c | **a** (3/5) | b (differs) | b, c mostly buzz |
| `Hit_HeavenPiercingGuandao_Heavy` | a > c > b | **a** (5/5) | a |  |
| `Block_HeavenPiercingGuandao` | a > c > b | **a** (3/5) | c (differs) | b, c mostly static hiss |
| `Swing_MidnightScythe` | b > c > a | **b** (4/5) | b | unstruck hum, no strike; a thin metallic shing |
| `Swing_MidnightScythe_Heavy` | b > a > c | **b** (4/5) | b |  |
| `Aura_MidnightScythe` | a > b > ab | **a** (4/5) | a | b too loud/tonal, ab shifts mid-loop |
| `Swing_MidnightScythe_WeaponArt` | a > c > b | **a** (4/5) | a |  |
| `Skarn_Footfall` | d > a > b > c | **d** (4/5) | d | keep d a b c |
| `Skarn_LopeLand` | a > b > c > d | **a** (4/5) | c (differs) | keep a b |
| `Skarn_DiveBeat` | d > b > a > c | **d** (4/5) | d | keep d b a |
| `Swing_ChainScythe` | c > a > b | **c** (3/5) | b (differs) | no ping; b clinky |
| `Swing_Odachi` | c > b > a | **c** (3/5) | c | a rings |
| `StanceBreakStumble` | a > c > b | **a** (3/5) | c (differs) |  |

## 31. Final picks for the upload question (18 Dec 2026)

The Orchestrator measured the section 30 picks and sent five fixes before the creator sees them. This section is the result; `auditions/dec17/final_picks.html` plays the picks on a phone, and `auditions/dec17/final_picks.sha256` lists the 52 files in `auditions/dec17/final/` that an upload would send.

- **Late starts trimmed.** Every hit, block, Skarn footfall and landing now reaches 25% of its peak within 15 ms. `scripts/final_picks.py` cuts a later start to 3 ms before that point with a 3 ms fade-in and asserts the result. It trimmed 23 files: Hit_Unarmed_Heavy_b, Block_Unarmed_b, Block_Dao_c, Hit_Guandao_Heavy_f, Hit_Odachi_Heavy_a, Hit_TwinDaggers_b, Hit_TwinDaggers_Heavy_b, Block_TwinDaggers_a, Hit_ChainScythe_b, Hit_ChainScythe_Heavy_a, Block_ChainScythe_a, Hit_WarFan_b, Block_WarFan_b, Hit_Catalyst_b, Hit_Catalyst_Heavy_a, Block_Catalyst_a, Block_PrayerOfTheDefiled_b, Hit_CalamityBoneCleaver_b, Hit_CalamityBoneCleaver_Heavy_c, Block_CalamityBoneCleaver_a, Hit_HeavenPiercingGuandao_f, Block_HeavenPiercingGuandao_e, Skarn_Footfall_a. Untrimmed files are copied byte for byte, so the aura loop keeps its seam.
- **Retake round for the 3/5 group.** Block_Odachi, Block_TwinDaggers, Hit_HeavenPiercingGuandao, Block_HeavenPiercingGuandao, Swing_ChainScythe, Swing_Odachi and StanceBreakStumble each got 3 new takes (d-f) at influence 0.6, with prompts that name the fault heard (ring, chime, ping, buzz, thin). 21 credits.
- **Blind ranking.** agy re-ranked both regenerated heavy hits and then all seven retake keys from files with shuffled names (`work/sfx/gen17/shuffle_map*.json`). It picked take f for both heavy hits, not e as in the named run. In the seven-key run it flagged the same takes it had heard ring before (Block_Odachi c, Block_TwinDaggers b, Swing_Odachi a), which suggests it does hear the files. Every key reached 5/5, so none is left out.
- **Peak check.** Hit_HeavenPiercingGuandao's blind first choice (d) still peaked 107 ms after its start, so take f (5/5, peak at 47 ms) ships instead. The old a takes of both glaive sounds peaked at 420-450 ms and are out.
- **Still open.** 18 impacts reach 25% at once but have their loudest point more than 60 ms in: a quick transient, then the body. They are Hit_Unarmed_Heavy b, Hit_Jian a, Hit_Jian_Heavy b, Hit_Dao b, Block_Dao c, Hit_Guandao c, Hit_Odachi a, Hit_TwinDaggers b, Hit_TwinDaggers_Heavy b, Hit_ChainScythe b, Hit_ChainScythe_Heavy a, Block_ChainScythe a, Hit_Catalyst b, Hit_PrayerOfTheDefiled a, Block_PrayerOfTheDefiled b, Hit_CalamityBoneCleaver_Heavy c, Skarn_Footfall b and Skarn_LopeLand b (a double thud). agy rated them 4/5 by ear. If the creator hears them as soft, the next step is a transient-led retake, not more trimming.
- **Wiring.** `src/shared/PresentationAssets.luau` holds every key with an empty id, so each keeps today's cue until an upload fills it. Skarn's takes become `Skarn_Footfall_1-4` (d, a, b, c), `Skarn_LopeLand_1-2` (a, b) and `Skarn_DiveBeat_1-3` (d, b, a). Whoever plays them (the Wyrm session for `SfxCues.BossStep`, the Expansion session for the Midnight Scythe and its aura) adds the call.
- **Credits.** 21 this round. The account reads 278 used of 35,894, with no overage.

| Key | Take(s) shipped |
|---|---|
| `Hit_Unarmed` | a |
| `Hit_Unarmed_Heavy` | b |
| `Block_Unarmed` | b |
| `Hit_Jian` | a |
| `Hit_Jian_Heavy` | b |
| `Block_Jian` | c |
| `Hit_Dao` | b |
| `Hit_Dao_Heavy` | b |
| `Block_Dao` | c |
| `Hit_Guandao` | c |
| `Hit_Guandao_Heavy` | f |
| `Block_Guandao` | a |
| `Hit_Odachi` | a |
| `Hit_Odachi_Heavy` | a |
| `Block_Odachi` | f |
| `Hit_TwinDaggers` | b |
| `Hit_TwinDaggers_Heavy` | b |
| `Block_TwinDaggers` | a |
| `Hit_ChainScythe` | b |
| `Hit_ChainScythe_Heavy` | a |
| `Block_ChainScythe` | a |
| `Hit_WarFan` | b |
| `Hit_WarFan_Heavy` | b |
| `Block_WarFan` | b |
| `Hit_Catalyst` | b |
| `Hit_Catalyst_Heavy` | a |
| `Block_Catalyst` | a |
| `Hit_PrayerOfTheDefiled` | a |
| `Hit_PrayerOfTheDefiled_Heavy` | f |
| `Block_PrayerOfTheDefiled` | b |
| `Hit_CalamityBoneCleaver` | b |
| `Hit_CalamityBoneCleaver_Heavy` | c |
| `Block_CalamityBoneCleaver` | a |
| `Hit_HeavenPiercingGuandao` | f |
| `Hit_HeavenPiercingGuandao_Heavy` | a |
| `Block_HeavenPiercingGuandao` | e |
| `Swing_MidnightScythe` | b |
| `Swing_MidnightScythe_Heavy` | b |
| `Aura_MidnightScythe` | a_loop |
| `Swing_MidnightScythe_WeaponArt` | a |
| `Skarn_Footfall` | d, a, b, c |
| `Skarn_LopeLand` | a, b |
| `Skarn_DiveBeat` | d, b, a |
| `Swing_ChainScythe` | d |
| `Swing_Odachi` | e |
| `StanceBreakStumble` | f |

## 32. Upload and wiring of the 52 final picks (18 Dec 2026)

- **Yes.** The creator said "Yes, all three" on 18 Dec, about 02:40, relayed by the Orchestrator. Hashes matched the frozen list `work/sfx/final_picks_asked_2026-12-18.sha256`.
- **Quota.** The live remaining number could not be read: the built-in browser is not signed in to Roblox, and Open Cloud has no quota endpoint. Roblox gives an ID-verified account 2,000 audio uploads per 30 days, and every file was accepted.
- **Upload.** One upload per file, 02:46 to about 02:50 AEDT, through `scripts/upload_dec17.py` (Open Cloud assets/v1), in the Orchestrator's order: Skarn, then the Jian, Dao and Unarmed hits and blocks, the other weapons, the three retakes, and Midnight Scythe last. All 52 were Approved at the 02:52 readback; none was rejected. Ids are in `assets/SFX_DEC17_UPLOADED.json`.
- **Wiring.** `src/shared/PresentationAssets.luau` carries the 49 new keys. Swing_Odachi, Swing_ChainScythe and StanceBreakStumble take their retake ids everywhere the old ids were used, including Swing_CalamityBoneCleaver and every StanceBreak_<actor>. Their rows in `assets/ACTION_SFX_UPLOADED.json` now carry the new ids, with the old id under `replaces`, because `test_sfx_cues` pins each key to its ledger row.
- **Universe.** Universe 10777041159 belongs to the uploading user, so no permission grant is needed. All 52 ids fetched with status Success in the Development place (Edit, ContentProvider:PreloadAsync).
- **Verify.** Branch `sfx/dec17-ids-unverified`, not on mainline. The full verify_all run (03:03) failed in two suites. test_sfx_cues failed on the ledger rows, now fixed. test_slice_dressing failed on another session's staged SliceDressing edits. On a copy of HEAD plus these files, both suites pass (408/0 and 14811/0). verify_all stopped at the Lune step, so steps 11-14 did not run on this change.
- **Not checked:** play in a combat take, which the next combat take covers. Skarn's nine ids wait for the Wyrm session (SfxCues.BossStep) and the Midnight Scythe four for Expansion.

## 33. Opening cues, boss voices and the late-hit retakes (19 Dec 2026)

Creator's yes of 19 Dec covered the opening cues, the boss voices and Skarn's roar. The late-hit retakes are a separate question. Flow `RTnDntd0q830iTCUX94B` (Starter); usage stayed inside the included characters, at about 2.9k of 35.9k, with no overage. agy-worker heard every set (its tool: `read_file`, native ogg).

- **Opening cues and boss vocal SFX** (`--set dec19`, 15 keys × 3 takes). Picks, all rated 5/5 by agy:
  - Opening_Cutscene a, Fall c, Thread a, Wake c.
  - Cairn HitGroan a, WakingBreath a.
  - Bulwark HelmSnort a, FurnaceOut c, ShieldBite b, ChainDrag a.
  - Hester HitBreath a, HitHiss a.
  - Skarn Rumble c, RainSteam b, StormFall b.
  - Fails: Thread c (chime sparkles), FurnaceOut b and ShieldBite a (pitched ring).
- **Skarn roar.** In a blind test the live `Skarn_Roar_a` (108733711007851) beat the redone `Skarn_Roar_b_edit` (5/5 against 4/5; the redo is deeper but muddier). The live roar stays; nothing is uploaded.
- **Boss voices.** Five voices made with Voice Design (`eleven_ttv_v4`) and saved to the account library:
  - AP Anselm (Fallen Abbot), `biOL2hnIjTLM6vtsxQPL`
  - AP Marshal Voss, `XqiJTvAU68RLBLtydcef`
  - AP Horned Bulwark, `zqPG0On1PeiUTsyJEvJp`
  - AP Hester (Starless Oracle), `wv239rDntlmkBegvDaf9`
  - AP Cairn (Unwoken Colossus), `xz4HvdPYhXZBMnoRegxK`
- **Boss lines** (`--set dec19v`): 31 lines in `eleven_v4`, 3 takes each, levelled with the swell class. The text comes from canon BOSS_SHEETS.
  - agy picked 30, rating each 4-5/5. The overall voice fit was Anselm, Bulwark and Cairn 5/5, Voss and Hester 4/5.
  - Hester Phase needed a retake (d): takes a-c repeated "Still".
  - Voss Hit has no pick. All six takes ("Hah." a-c, "Ngh." d-f) laugh, so it is left unvoiced.
  - The Host (six-voice layer) was skipped as too complex for this pass.
- **Late hits and blocks** (creator ruling 1, 19 Dec):
  - 16 live dec17 impacts peak 60–264 ms after onset, and Hit_Odachi_Heavy peaks at 55 ms, so 17 keys need a retake.
  - `scripts/retime_late.py` cuts each one 12 ms before its peak and matches the live loudness under -3 dBFS (`auditions/dec19late`).
  - 13 keys were also regenerated with an instant-attack prompt (`--set dec19hit`, prompt_influence 0.7).
  - agy, comparing against each live file (3/5): the offline cut won for 12 keys, and a new generation for CalamityBoneCleaver_Heavy, Catalyst, Jian_Heavy, TwinDaggers and Unarmed_Heavy. Every pick snaps and rates 4-5/5.
  - Under the same ceiling, 9 picks are 3–10 LU quieter than live; compensating with Sound.Volume is proposed.
  - Nothing is uploaded: these replace live ids, so they are a new creator question.
- **Licence records.** The creator accepted AU-16 (ElevenLabs voice-library terms) and AU-17 (Roblox AI-voice rules) "for now" on 19 Dec.
  - Flag: the shipped NPC voices are shared library voices whose per-voice terms were never recorded (`../asuras-path-development/audio.md` §8).
  - The boss voices above are our own designed voices.
- **Upload lists** with sha256 were posted to the STATUS_BOARD under elevenlabs-sfx at 16:20, 19 Dec. They await the Orchestrator's confirmation.

## 34. Upload and wiring of the 75 confirmed 19 Dec files (19 Dec 2026)

- **Creator's yes:** the 34 opening cues and boss lines, then (typed 19 Dec) "Upload both skarn sounds and all other sounds": the 39 held sounds and Skarn's BoltStrike_b and GroundImpact_a. Lists: `work/orch_v/sfx_confirmed_34_2026-12-19.sha256`, `sfx_asked_39_2026-12-19.sha256`, `skarn_arrival_asked_2026-12-19.sha256`.
- **Upload:** `scripts/upload_dec19.py`, 16:53 to 17:23 AEDT. Each file's sha256 was re-read from its list right before upload; one upload per file. All 75 Approved by the 17:25 readback (Roblox holds each in Reviewing for 1 to 3 minutes). None rejected, none retried. Ledger `assets/SFX_DEC19_UPLOADED.json`; retake rows carry `key` and `replaces`.
- **Wiring:** `PresentationAssets.Audio` gains 54 keys (30 boss lines, 11 boss sounds, 8 Drust, Skarn_HitGruntA-C, Skarn_BoltStrike, Skarn_GroundImpact); the 17 retakes replace their live ids in place (each old id was used once). `Assets.AudioGain` raises Sound.Volume for the 11 retakes more than 1 dB quieter than the take they replace (factor 10^(dB/20), 1.24 to 2.51), applied in `SpatialAudio.play` after its 0-1.4 clamp; files were not limited.
- **BossVoiceCues:** Anselm (`GrandmasterShen`) gets Intro, Phase, phase-1 Taunts, Defeat and Victory. The Host (phase 2) is not voiced. `Voice_Anselm_Hit` ("No.") is uploaded for a posture-break beat the table does not have yet. Skarn's `Hit` row is gone: his grunts already play from his hit clips (WyrmSounds.HitGrunt). Voss_Hit stays unvoiced (ruling), so the Twins' `Hit:Voss` key has no id.
- **Not checked:** play in a Play session. The ruled combat take with an agy listen (retakes against their neighbours) is next.

- **Opening cues (not wired; the opening chat holds its switch OFF)** (4): `Opening_Cutscene_a` 96506326438359; `Opening_Fall_c` 71915460459948; `Opening_Thread_a` 80212112557581; `Opening_Wake_c` 75588907880110.
- **Boss lines (BossVoiceCues)** (30): `Voice_Anselm_Defeat_a` 128683512069123; `Voice_Anselm_Hit_b` 80495405944507; `Voice_Anselm_Intro_c` 120151181585723; `Voice_Anselm_Phase_a` 78136267069149; `Voice_Anselm_Taunt1_a` 71998514108038; `Voice_Anselm_Taunt2_b` 75005351471747; `Voice_Anselm_Taunt3_a` 119699330400948; `Voice_Anselm_Victory_b` 126771542520754; `Voice_Bulwark_Intro_a` 99171816099245; `Voice_Bulwark_Oath_a` 114755388254649; `Voice_Cairn_Intro_a` 127046535872876; `Voice_Cairn_Kneel_a` 71404865603129; `Voice_Cairn_Taunt1_a` 89314061475552; `Voice_Cairn_Taunt2_a` 123984504307217; `Voice_Cairn_Taunt3_b` 104136484055768; `Voice_Cairn_Victory_a` 79874192705111; `Voice_Hester_Defeat_a` 108602043452366; `Voice_Hester_Intro_a` 79754320103493; `Voice_Hester_Phase_d` 116324303610927; `Voice_Hester_Taunt1_a` 132023762941447; `Voice_Hester_Taunt2_a` 111584955333477; `Voice_Hester_Taunt3_a` 131879753194812; `Voice_Hester_Victory_a` 99573482308198; `Voice_Voss_Fall_a` 79121969818019; `Voice_Voss_Intro_a` 99581913420992; `Voice_Voss_Oath_a` 122734234773244; `Voice_Voss_Taunt1_a` 113585262819582; `Voice_Voss_Taunt2_a` 103214624806898; `Voice_Voss_Taunt3_a` 118157207294575; `Voice_Voss_Victory_a` 101042471984502.
- **Boss vocal sounds** (22): `Bulwark_ChainDrag_a` 84715228195784; `Bulwark_FurnaceOut_c` 92471473963879; `Bulwark_HelmSnort_a` 99666184891544; `Bulwark_ShieldBite_b` 124821902847270; `Cairn_HitGroan_a` 124050568572179; `Cairn_WakingBreath_a` 82498005142920; `Hester_HitBreath_a` 107268623454769; `Hester_HitHiss_a` 87913432828029; `Skarn_RainSteam_b` 112696894621078; `Skarn_Rumble_c` 120087721595324; `Skarn_StormFall_b` 98479246074753; `Drust_Breath_ab_loop` 132144417574091; `Drust_Call_a` 122114104841199; `Drust_Click_b` 111255332037070; `Drust_Hiss_b` 107675620185862; `Drust_Huff_b` 86258885478461; `Drust_RoarCrimson_b` 121273682210071; `Drust_RoarWake_a` 91113753509488; `Drust_Rumble_a` 105342693432499; `Skarn_HitGrunt_a` 122347887535229; `Skarn_HitGrunt_b` 82611334849026; `Skarn_HitGrunt_c` 134502938639647.
- **Skarn arrival (WyrmEffects)** (2): `Skarn_BoltStrike_b` 118518405704228; `Skarn_GroundImpact_a` 96399514653831.
- **Late-hit retakes (replace live ids)** (17): `Hit_CalamityBoneCleaver_Heavy_c` 94605457156457 (was 83574995910783); `Hit_Catalyst_a` 127608282166907 (was 72042722943934); `Hit_Jian_Heavy_b` 88159522763815 (was 121923808957774); `Hit_TwinDaggers_c` 77634546057229 (was 95511522037726); `Hit_Unarmed_Heavy_c` 121267215231649 (was 72906557041045); `Block_ChainScythe_a` 104137824823164 (was 130846407314432); `Block_Dao_c` 136230725962260 (was 105593748979646); `Block_PrayerOfTheDefiled_b` 118736900880463 (was 103170337413742); `Hit_ChainScythe_Heavy_a` 120177589397754 (was 117431399757629); `Hit_ChainScythe_b` 131826344744777 (was 131155326545331); `Hit_Dao_b` 101417118576496 (was 125154508358404); `Hit_Guandao_c` 100420658087533 (was 102959640020067); `Hit_Jian_a` 119610002957909 (was 104150068634694); `Hit_Odachi_Heavy_a` 112641780059398 (was 90517523034003); `Hit_Odachi_a` 70410962932289 (was 99043813833575); `Hit_PrayerOfTheDefiled_a` 90093114623156 (was 135331893052024); `Hit_TwinDaggers_Heavy_b` 72919982490621 (was 84099848278800).

## 35. Hester's blink regenerated (19 Dec 2026)

- **Why:** WuEffects already plays WuTeleportGather, WuVanish and WuArrive, with _P2 versions in phase 2, but none of the six keys had an id. The 10 Dec takes (section 18) were never uploaded, and agy had called the old WuVanish a cartoonish "bloop". Requested by Wu's chat (7915fa1b) with the Orchestrator's go.
- **Generation:** flow `RTnDntd0q830iTCUX94B`, `eleven_text_to_sound_v3`, prompt influence 0.6, three takes per sound, 18 credits, all inside the included characters. Prompts and generation ids are in `scripts/process_auditions.py` (`DEC19WU`). Raw files are in `raw/dec19wu/`; levelled files and the index are in `auditions/dec19wu/` (`--set dec19wu`, wublink classes: gather -18 LUFS, the rest as hits).
- **agy's ranking:** it compared all 18 new takes against the 12 from 10 Dec, and every pick is new, scored 5/5. Every old take scored 1 or 2; old WuVanish a and b were flagged as cartoonish.

| Key | Pick | Length | Why |
|---|---|---|---|
| WuTeleportGather | b | 0.77 s | soft rising starlight hum with a taut silk pull; no impact |
| WuVanish | b | 0.48 s | void inhale, clearest faint tick, clean cut |
| WuArrive | b | 0.48 s | grounded low thump, brief shimmer, cloth settle, no dead tail (a and c fall silent early) |
| WuTeleportGather_P2 | b | 0.79 s | darker build with clear ember crackle |
| WuVanish_P2 | a | 0.47 s | dark inhale ending on a wet torn edge |
| WuArrive_P2 | b | 0.68 s | heavy thump with a crisp short burning hiss |

- **Hashes:** `auditions/dec19wu/final_picks.sha256`.
- **Upload (19 Dec):** the creator listened and typed "the 6 sounds are fine". `scripts/upload_wublink19.py` uploaded each file once, after re-checking its hash against the Orchestrator's copy of the list; all six were Approved by 18:42. Ledger `assets/SFX_WUBLINK19_UPLOADED.json` (the creator's sentence is in each row). The six ids are in PresentationAssets under the keys WuEffects calls: `WuArrive_P2` 101929218779627; `WuArrive` 139976064631247; `WuTeleportGather_P2` 129008448088152; `WuTeleportGather` 99751467102691; `WuVanish_P2` 105871222985666; `WuVanish` 71853710961268.

## 36. Drust's attack sounds and phase-2 hit hiss (19 Dec 2026)

- **Why:** Drust had no sound on any move. Requested by the Orchestrator: MeteorPounce, FeralClaws and RidgeMaw, plus a phase-2 hit hiss. His canon register is "lower and wetter, with the crystal growing over it".
- **Generation:** flow `RTnDntd0q830iTCUX94B`, `eleven_text_to_sound_v3`, prompt influence 0.65, three takes each, 21 credits, inside the included characters. Prompts and generation ids are in `scripts/process_auditions.py` (`DEC19DRUST`). Raw files are in `raw/dec19drust/`; levelled files (-18 LUFS, hit class) are in `auditions/dec19drust/`.
- **agy's picks:**

| Key | Pick | Score | Length, onset, loudest point | Note |
|---|---|---|---|---|
| Drust_MeteorPounce | a | 5/5 | 1.22 s, 29 ms, 647 ms | padded thud first; the frost burst after it is louder |
| Drust_FeralClaws | c | 4.5/5 | 0.88 s, 63 ms, 368 ms | two distinct rakes; the second is louder |
| Drust_RidgeMaw | a | 4.5/5 | 0.94 s, 28 ms, 147 ms | wet lunge into a heavy snap |
| Drust_HitHissP2 | b | 4.5/5 | 0.65 s, 56 ms, 173 ms | low wet hiss with crystal crackle; take a was flagged as a house cat |

- **Wiring:** a boss move has no weapon kind, so every Drust move used to fall back to `Swing_VenerableBaize`. Combat's b398ab2f makes GameFeelController try `Swing_<Actor>_<Move>` first. The hiss is BossVoiceCues `Hit:2`.
- **Hashes:** `auditions/dec19drust/final_picks.sha256`.
- **FeralClaws is one rake.** Titan's clip timings (impact 0.90 s of 1.80 s) came after the ask. Take c rakes twice, and the louder second rake would land 0.3 s after impact, in his recovery. So c was held and never uploaded; its ledger row says why. Three single-rake takes followed (3 credits). agy picked `Drust_FeralClawsOne_a` (4/5) and said it lands at once, but it swells for 200 ms and peaks at 373 ms. `Drust_FeralClawsOne_a_trim` drops the first 200 ms (8 ms fade-in): 0.41 s, onset 21 ms, peak 169 ms. The creator's "Upload it" came before that measurement and was for the untrimmed take, which was never uploaded. The creator then typed "Okay to upload." for the trim. `scripts/upload_drust19claws.py` uploaded it once (asset 96296948195883, Approved), wired as `Swing_VenerableBaize_FeralClaws`.
- **Rule from this (Orchestrator):** every one-shot attack sound gets its onset and peak measured and written beside agy's score. A swing or impact sound with an onset later than about 50 ms is trimmed before the ask.
- **Upload (19 Dec):** the creator typed "Upload all four". MeteorPounce a, RidgeMaw a and HitHissP2 b went up once each after a hash re-check (`scripts/upload_drust19.py`, ledger `assets/SFX_DRUST19_UPLOADED.json`). All three were Approved (MeteorPounce 101423138854409, RidgeMaw 110619763184629, HitHissP2 77024837227374). They are wired as `Swing_VenerableBaize_MeteorPounce`, `Swing_VenerableBaize_RidgeMaw` (Combat's b398ab2f makes the swing chain try `Swing_<Actor>_<Move>` first) and `Drust_HitHissP2` (BossVoiceCues `Hit:2`).
- **Caution:** re-running `process_auditions.py` on a set re-encodes every file and changes every hash. The approved files were restored from agy's Downloads copy. New takes get a new set or a scratch `--out`.

## 37. The 17 retakes, heard in Play (19 Dec 2026)

- **Source:** listen take D (19:11, Play, nothing saved) played all 17 live retake ids from Roblox; the synced snapshot held 17 of 17. agy listened to the recorded audio (`work/sfx/listen/takes_D.json`, take D1). They were played at a flat 0.75 rather than through AudioGain, so the scores cover timing and character, not mix level. Levels get judged in the next normal fight take.
- **Result:** REDO none, and nothing flagged late, clipped, cartoonish or tailed. The onset of each uploaded file (hash-checked) is 13 ms or less, so none lands more than 50 ms late. Hit_Guandao has the latest peak, 70 ms.

| Key | agy | Onset / peak (ms) | Flag |
|---|---|---|---|
| Hit_Unarmed_Heavy | 5 | 0 / 1 | |
| Hit_Jian | 4 | 1 / 12 | quiet (AudioGain 1.95) |
| Hit_Jian_Heavy | 4 | 13 / 36 | |
| Hit_Dao | 4 | 2 / 12 | |
| Block_Dao | 4 | 2 / 12 | slightly quiet (no gain) |
| Hit_Guandao | 4 | 2 / 70 | |
| Hit_Odachi | 4 | 1 / 12 | |
| Hit_Odachi_Heavy | 5 | 2 / 12 | |
| Hit_TwinDaggers | 4 | 1 / 5 | quiet (AudioGain 2.43) |
| Hit_TwinDaggers_Heavy | 4 | 1 / 49 | |
| Hit_ChainScythe | 4 | 2 / 40 | |
| Hit_ChainScythe_Heavy | 4 | 1 / 35 | |
| Block_ChainScythe | 4 | 2 / 12 | |
| Hit_Catalyst | 4 | 0 / 4 | quiet (AudioGain 2.51) |
| Hit_PrayerOfTheDefiled | 4 | 2 / 12 | |
| Block_PrayerOfTheDefiled | 4 | 1 / 12 | |
| Hit_CalamityBoneCleaver_Heavy | 5 | 1 / 6 | |

- **Not covered:** Drust's four sounds play in Titan's next Drust take with agy listening (one spawn, one take). Hester's blink sounds are with the Wu chat.

## 38. Group B: Cairn's rock magic, the boss stingers, the monk's bark and Skarn's last voice cues (20 Dec 2026)

**What Group B is.** Orchestrator, 20 Dec 01:13: "Cairn's rock-magic sounds, the boss stingers, the monk bark, and the remaining Skarn voice takes". All of them already existed as takes: §18 (Cairn), the 9 Dec stingers in `stingers/` (with pre-rolls and joined ultimates), the monk's tagged retake (`asuras-path-development/audio.md`, wave 3), and the held Skarn voice cues (§22: PostureGroan V2 b, DeathCry, DeathblowCry b). Nothing was generated; ElevenLabs stayed at 2,941 of 35,894 characters, overage 0.

**The set.** `auditions/groupb20/`, built by `scripts/build_groupb20.py`: 78 copies, byte-identical to their sources (the script asserts it), and 4 edits:
- `Skarn_PostureGroanV2_b_bury`: 1 kHz -6 dB and 2.5 kHz -4 dB, loudness-matched, to bury the human layer (agy, 11 Dec).
- `Skarn_DeathblowCry_b_fade`: a cosine fade from 0.98 s to the end, taking out the growl tail (the planned trim).
- `Monk_Sighted_tagged_trim` and `12_Stinger_Intro_Shen_b_trim`: the first 200 ms and 450 ms cut, with an 8 ms fade-in (agy, 20 Dec).
- Onset (first sample at 25% of max), peak, LUFS and true peak for every file are in `metrics.json` and `manifest.csv`. The script never overwrites an existing edit, because Vorbis encodes differ from run to run. The two Skarn edits are the bytes agy heard.

**agy's ranking** (it heard all 80 files natively; the full report is `agy/2026-12-20_groupb20.md`). No clicks anywhere. All 11 pre-rolls sound like an obvious reversed effect, so none beats its forward take. `23_Stinger_Sig_Baize_a` is cartoonish (a whimsical flute trill), and both unedited PostureGroan takes read as a generic monster or human groan.

| Cue | Pick | Onset / peak (ms) | Note |
|---|---|---|---|
| Cairn_RockGrow | a | 239 / 720 | Growth from the `RockGrow1` marker, not an impact, so the 50 ms rule does not apply |
| Cairn_RipHeave | b | 9 / 51 | |
| Cairn_BoulderBurst | c | 14 / 41 | agy: +3 dB optional |
| Cairn_HammerBite | b | 26 / 31 | |
| Stinger Intro Shen | b_trim | 349 / 587 | The trim is agy's edit; the trimmed file itself is unheard |
| Stinger Intro Baize, Titan, Wu, Twins, Wyrm | b, a, b, a, a | | Wu b +7 dB, Wyrm a -4.5 dB |
| Stinger Phase Shen, Baize, Wu; Enrage Twins | a, a, a, a | | |
| Stinger Sig Shen, Baize, Titan, Wu, Bull, Wyrm | b, b, a, b, a, a | | Sig Shen +5 to 6 dB, Sig Bull +4 to 5 dB |
| Stinger Ult Supernova, BlazingSun | joined, joined | | BlazingSun -2 dB (true peak -0.1 dBTP) |
| Stinger Deathblow, SignatureFinisher, BossVictory, MinibossReward | b, b, a, b | | |
| Monk Sighted | tagged_trim | 92 / 2506 | agy: better than the live line, worn rather than kindly, faint accent, the same man as Falls |
| Skarn_PostureGroan | V2_b_bury | 133 / 294 | agy: optional 450-750 Hz dip |
| Skarn_DeathCry | a | 57 / 188 | |
| Skarn_DeathblowCry | b_fade | 26 / 35 | Plays 0.16 s in (WyrmSounds) |

Gains are not baked into the files. I propose setting them as `Assets.AudioGain` at wiring, as the 17 retakes did. Stinger timing follows lead_s (`stingers/leads.json`); agy's picks differ from lead.py's on six cues.

**Status.** Nothing is uploaded. The 30 picks are listed with their hashes in `auditions/groupb20/final_picks.sha256`, and they wait for the creator's yes on those exact files. If the monk retake passes, Q6 (`[tired] [softly] Let it hang.`, about 29 credits) needs its own go-ahead, so the two lines match. Cairn's clips are not baked yet, so his four sounds are not cut to the marker times.

**The two trims, heard as cut (20 Dec, on the Orchestrator's rule).** agy compared each against its original (`agy/2026-12-20_groupb20_trims.md`):
- `Monk_Sighted_tagged_trim.ogg`: **USE**. No click, "Leave" intact, the exhale and the tail intact. The 200 ms removed was not silence (it peaks at -25 dB), but agy hears nothing lost.
- `12_Stinger_Intro_Shen_b_trim.ogg`: **REDO**. The cut lands mid-swell (-22 dB at the cut, measured), and the 8 ms fade-in makes the bowed drone enter abruptly. Ending is intact, with no click. It **drops out of the batch**, leaving 29 files: the yes does not cover a re-cut. The fix is a smaller head cut or a 40-80 ms fade-in, as a new file for its own ask. The untrimmed `12_Stinger_Intro_Shen_b.mp3` is the fallback agy heard (USE WITH EDIT).

**Intro Shen re-cut (option b, Orchestrator 20 Dec).** Two new files in `groupb20`, each cut at the quietest point of the drone (on a zero crossing), so no heard file was overwritten. agy heard both (`agy/2026-12-20_groupb20_shen_recut.md`):

| File | Cut | Fade-in | Onset / peak (ms) | Length | agy |
|---|---|---|---|---|---|
| `12_Stinger_Intro_Shen_b_rc1.ogg` | 0.171 s, drone -41 dB | 60 ms | 627 / 862 | 2.229 s | **USE, preferred**: a natural bow-in, no audible cut |
| `12_Stinger_Intro_Shen_b_rc2.ogg` | 0.301 s, drone -32 dB | 80 ms | 497 / 732 | 2.099 s | USE, second: the fade-in brings up a note already sounding |

The pick is **rc1**, sha256 `27ab14971d0f91b89ff07db1dbb3a123910aa436acf928894482e3aced665a79`. It goes to the creator as its own one-file ask and is not in `final_picks.sha256`. Stingers sync by lead time, so its lead at wiring is the original's minus 0.171 s.

## 39. Group B uploaded and wired (20 Dec 2026)

**The yes.** The creator, 20 Dec about 02:09, relayed by the Orchestrator: "Upload all 30". That covers the 29 files in `auditions/groupb20/final_picks.sha256` (the list file's sha256 is b745ed66…) plus `12_Stinger_Intro_Shen_b_rc1.ogg`. rc2, the untrimmed Shen take and Sig_Baize a are not covered and were not uploaded.

**The uploads.** `scripts/upload_groupb20.py` (a copy of the 19 Dec script, with mp3 support). It checked each file's sha256 against `work/orch_v/groupb20_asked_2026-12-20.sha256` right before uploading it, and uploaded each once through Open Cloud from the Studio MCP, between 02:30 and 02:40. All 30 are **Approved** (readback 02:43), with no failure, moderation hold or quota stop. The ledger is `assets/SFX_GROUPB20_UPLOADED.json`. The monk's row keeps the old id, `replacesAssetId` 97794024790301, so the old line can be put back.

**Wiring (`PresentationAssets`).**
- `Bark_Monk_Sighted` now plays the tagged retake. `test_slice_audio_hooks` reads the Group B ledger as a re-voice, the way it reads `CANON_REVOICE_UPLOADED.json`, so the slice row stands as history.
- `Skarn_PostureGroan`, `Skarn_DeathCry` and `Skarn_DeathblowCry` fill the keys that `WyrmSounds` already calls.
- The 4 Cairn keys and the 22 `Stinger_*` keys are registered. Nothing plays them yet: Cairn's rock-magic clips are not baked, and there is no stinger player.
- `AudioGain`: Cairn_BoulderBurst 1.41 (+3 dB), Stinger_Intro_Wu 2.24 (+7), Stinger_Intro_Wyrm 0.60 (-4.5), Stinger_Sig_Shen 1.88 (+5.5), Stinger_Sig_Bull 1.68 (+4.5), Stinger_Ult_BlazingSun 0.79 (-2).

- `Bark_Monk_Sighted` 135017629861205 (Monk_Sighted_tagged_trim.ogg)
- `Cairn_BoulderBurst` 108775058670144 (Cairn_BoulderBurst_c.ogg)
- `Cairn_HammerBite` 103886835792031 (Cairn_HammerBite_b.ogg)
- `Cairn_RipHeave` 96728780944894 (Cairn_RipHeave_b.ogg)
- `Cairn_RockGrow` 95232452892270 (Cairn_RockGrow_a.ogg)
- `Skarn_DeathCry` 112671872078198 (Skarn_DeathCry_a.ogg)
- `Skarn_DeathblowCry` 87572506655884 (Skarn_DeathblowCry_b_fade.ogg)
- `Skarn_PostureGroan` 123982280378221 (Skarn_PostureGroanV2_b_bury.ogg)
- `Stinger_BossVictory` 112164545249575 (32_Stinger_BossVictory_a.mp3)
- `Stinger_Deathblow` 76352236404430 (30_Stinger_Deathblow_b.mp3)
- `Stinger_Enrage_Twins` 138873129174019 (21_Stinger_Enrage_Twins_a.mp3)
- `Stinger_Intro_Baize` 94312231359783 (13_Stinger_Intro_Baize_b.mp3)
- `Stinger_Intro_Shen` 99788651863036 (12_Stinger_Intro_Shen_b_rc1.ogg)
- `Stinger_Intro_Titan` 77028991708696 (14_Stinger_Intro_Titan_a.mp3)
- `Stinger_Intro_Twins` 135646776537800 (16_Stinger_Intro_Twins_a.mp3)
- `Stinger_Intro_Wu` 97794129792236 (15_Stinger_Intro_Wu_b.mp3)
- `Stinger_Intro_Wyrm` 101851708507810 (17_Stinger_Intro_Wyrm_a.mp3)
- `Stinger_MinibossReward` 94253457360471 (33_Stinger_MinibossReward_b.mp3)
- `Stinger_Phase_Baize` 130395677386125 (19_Stinger_Phase_Baize_a.mp3)
- `Stinger_Phase_Shen` 84426684869668 (18_Stinger_Phase_Shen_a.mp3)
- `Stinger_Phase_Wu` 75049470946647 (20_Stinger_Phase_Wu_a.mp3)
- `Stinger_Sig_Baize` 100937521269043 (23_Stinger_Sig_Baize_b.mp3)
- `Stinger_Sig_Bull` 74614102266272 (26_Stinger_Sig_Bull_a.mp3)
- `Stinger_Sig_Shen` 128916986985448 (22_Stinger_Sig_Shen_b.mp3)
- `Stinger_Sig_Titan` 137382472672442 (24_Stinger_Sig_Titan_a.mp3)
- `Stinger_Sig_Wu` 84780426457174 (25_Stinger_Sig_Wu_b.mp3)
- `Stinger_Sig_Wyrm` 121107664252855 (27_Stinger_Sig_Wyrm_a.mp3)
- `Stinger_SignatureFinisher` 107557904603174 (31_Stinger_SignatureFinisher_b.mp3)
- `Stinger_Ult_BlazingSun` 93584813171808 (29_Stinger_Ult_BlazingSun_joined.ogg)
- `Stinger_Ult_Supernova` 75780734670370 (28_Stinger_Ult_Supernova_joined.ogg)

**Not done.** The monk's Falls retake (about 29 credits) is not approved. Not synced into Studio or saved: the Development place gets the new ids at the next script sync, like the 19 Dec batches.

## 40. The stinger player (20 Dec 2026)

`src/shared/StingerCues.luau` maps all 22 `Stinger_*` keys to signals that already exist. Boss stingers are keyed by boss id, never by fight order. `src/client/Controllers/StingerPlayer.luau` plays them, started from `Bootstrap` beside `FlaskFx`. `tools/test_stinger_cues.luau` checks that every registered key has exactly one trigger or a `Waiting` entry. Today `Waiting` is empty.

| Stingers | Signal | Timing |
|---|---|---|
| 6 intros | `BossIntro` in the player's own fight | at once; the file's own lead builds into the hit |
| Phase Shen, Baize, Wu | `BossPhase` | at once |
| Enrage Twins | `BossEnrage` | at once |
| 6 signatures | `Telegraph` with the move id (Shen BloodWave/GuandaoSkyfall, Baize MeteorPounce, Titan WorldTremor/MagmaWake, Wu StarlessSingularity/BloodflameRitual, Bull ColossalHammer, Skarn Orbit/HeavenlyBreathRun) | the peak lands on `land` or `impact`, plus 4 s for the Singularity's collapse |
| 2 ultimates | the player's own `SpellStartup` (CelestialSupernova, BlazingSunAwakening) | the peak lands on `release` (leads 4.705 s and 5.105 s) |
| Deathblow, SignatureFinisher, MinibossReward | the player's own event or cue | at once |
| BossVictory | `BossDefeated` in the player's own fight | at once |

**Against the boss voice: ducked.** A stinger plays 2D on the Music bus at 0.7, with its AudioGain on top. Every boss line and bark ducks that bus, as it ducks the score, so a line over a stinger always reads. A stinger cuts the boss score 12 dB for the 45 ms before its peak (`BossMusic.duck`). One stinger plays at a time: a new one cuts the last, and a key heard again within 3 s is skipped (Titan's WorldTremor telegraphs twice). A shape more than 0.25 s past is skipped, not played late.

**Play check (20 Dec, take sting2, Development v774 with the three files synced).** Shen was spawned at the Bellwood lake and pushed to phase 2. The client heard `Stinger_Intro_Shen` on BossIntro and `Stinger_Phase_Shen` in the same frame as `Voice_Anselm_Phase`, both at 0.7, with the boss score playing under them at 0.28. On the intro video the stinger runs from about 3 s to 7 s; the file peaks at -0.05 dBFS, with short-term loudness rising from -34 to -24 LUFS while the bed later sits near -21. agy heard it audio-only and found the level right, with no key or rhythm clash and no clipping or cut: KEEP 0.7. The phase moment fell after the 30 s capture limit, so the phase is checked by the client log only, not by ear.

## 41. Ashpalm bloodline look: cast crackle and idle smoulder (20 Dec 2026)

- **Why:** styl-vfx's common-tier bloodline look "Ashpalm" (charcoal palms, amber embers, a grey ash wisp; `BloodlineLooks.luau` on `styl-vfx/bloodline-looks`) needs its two sounds, both played at the hand through `SpatialAudio.at`. The orchestrator approved auditions on 20 Dec. Uploads are held for the creator.
- **Generation:** flow `oscgtbhdZZiKx1e7GVkw`, `eleven_text_to_sound_v3`, 63 credits in all, inside the included characters. Prompts and generation ids are in `scripts/process_auditions.py` (`ASHPALM20`, `ASHPALM20R`). The levelled files are in `auditions/ashpalm20/` and `auditions/ashpalm20r/`.
- **Bloodline_Ashpalm_Crackle (cast): take a.** agy 4.5/5: "close, dry ember crackle", a soft airy front, then sparse cinder ticks, gentle enough for repeated casts. b was 3.5 (a small puff at the front) and c 2.5 (a hissy match-strike front). Take a runs 1.47 s. Its first sound is the breath at 83 ms, and the onset measures 134 ms. The crackle comes after it, at 216, 324 and 705 ms. That is the "breath of heat at the front" the brief asks for, so it is not trimmed. It levels to -31.0 LUFS, -3.1 dBTP: a crackle is all peaks, so the 3 dB limiter cap leaves it below -18. That suits a small sound at the hand.
- **Bloodline_Ashpalm_Smoulder (idle loop): built, take a.** Two generated rounds failed with agy:
  - First round: a rumbled and swelled, b fried, c sizzled, and the ab chain jumped at the splice. By measurement, b and c were 86-93 % sub-bass.
  - Redo, "near-silent dying embers": generated at -54 to -58 LUFS, so the +30 dB level-up raised a hiss floor over every take. Denoising did nothing, because the ticks stood only about 7 dB over the bed.
  - So `scripts/ashpalm_smoulder_build.py` builds the loop by hand. It cuts 40 ms tick grains from Crackle_a's tail and places them at seeded, irregular gaps of 0.25-0.9 s. Each grain gets about a semitone of pitch spread and up to 9 dB of gain spread, and the ticks wrap round the seam. They sit over SmoulderR_c low-passed under 700 Hz, done circularly so the loop stays seamless.
- **agy on the built loops:** a 4.5/5 (8 ticks, fuller bed): no hiss, no rumble, no click at the seam over four plays, and no rhythm to lock onto. c 4.0 (drier, the bed may vanish at 0.2-0.3) is the second choice, and b 3.5 (too chatty). Take a is a 5.0 s loop at -32.4 LUFS with a true peak of -6.0, which holds it under the -28 bed target. The ticks stand 16-23 dB over the bed.
- **Picks and hashes:** `auditions/ashpalm20/final_picks.sha256`. Never re-run `process_auditions.py` on either set; the built loop depends on SmoulderR_c's file as it is.
- **Not done:** no upload; the creator's yes comes first. No Play check of level against footsteps and other players. The Stormcrowned keys (_CrownHum, _Crack, _Roll) wait for its round 4 visuals.

## 42. Court gate veil loop (20 Dec 2026)

- **Why:** Expansion's court gate veil (432777be, `WorldService.buildGate` court branch) borrows the shared Wind loop on the Sound `CourtVeilWind` (0.18, 6-40 stud rolloff). The orchestrator asked for a loop of its own: a low, close, airy hush with a faint held tone, seamless and quiet, nothing that competes with a boss fight behind it.
- **Generation:** flow `oscgtbhdZZiKx1e7GVkw`, `eleven_text_to_sound_v3`, 8 s with loop on, prompt influence 0.6, three takes, 39 credits, inside the included characters. The prompt and ids are in `scripts/process_auditions.py` (`COURTVEIL20`). The levelled loops (bed rule, -28 LUFS) are in `auditions/courtveil20/`.
- **agy (each loop heard three times running):**

| File | agy | Seam jump | Swell | LRA | Note |
|---|---|---|---|---|---|
| `CourtVeil_Hush_ab_loop.ogg` | **4.5, pick** | -1.78 dB | 8.9 | 5.1 | a then b, 14 s: a faint warmth drift hides the repeat; no seam click |
| `CourtVeil_Hush_a_loop.ogg` | 4, second | -1.78 dB | 7.6 | 6.6 | flattest hush, but the 7 s cycle shows in silence |
| `CourtVeil_Hush_b_loop.ogg` | 3 | 0.93 dB | 6.2 | 5.8 | darker; a breathing swell marks the loop |
| `CourtVeil_Hush_c_loop.ogg` | 1.5 | -0.34 dB | 5.8 | 1.9 | measures flattest, but agy heard a hollow whistle and a whoosh every cycle |

- **Pick:** `CourtVeil_Hush_ab_loop.ogg`. It is 14.0 s, stereo, -28.1 LUFS, with a true peak of -13.8 dBTP. Its hash is in `auditions/courtveil20/final_picks.sha256`.
- **Not done:** no upload; that waits for the creator. Once uploaded, it replaces the Wind stand-in on `CourtVeilWind`, keeping Looped and the 6-40 stud rolloff. Its level against a boss fight has not been heard in Play.
