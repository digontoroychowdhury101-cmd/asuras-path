# Card R1: NPC voices and world audio

Researched 1 Dec 2026. Citation key: `path:line` is the repo, URLs are web, "inference" is my reasoning, "measured" is my own readback of the generated files.

## Headline findings

1. **38 mp3 files generated** (9 auditions, 18 speech, 8 combat cues, 3 ambience loops). I cannot play audio here. Voice picks rest on voice metadata plus measured loudness. The creator should listen to `audio/auditions/` before the second wave. Loop seams are also unheard.
2. **Playback would cut two clips.** `SpatialAudio.luau:11` frees every non-looped sound after 12 s, and `SpatialAudio.luau:72` enforces it. `lin_release` is 12.08 s and `hermit_weakness` is 13.44 s (measured).
3. **Pitch jitter would detune voices.** `Audio.play` randomises `PlaybackSpeed` between 0.95 and 1.05 for non-looped sounds unless a pitch is passed (`SpatialAudio.luau:45`, speed assignment inside it). Speech must pass pitch 1.
4. **No SoundGroups exist in `src/`** (grep for `SoundGroup` found nothing). Dialogue, SFX and beds all play at raw volume.
5. **Dialogue text types at a fixed 0.022 s per character** (`DialogueController.luau:135-142`). A 140-character line finishes typing in about 3 s but speaks for about 10 s.
6. **Studio read skipped.** `search_game_tree` on studio `757964c6-ab32-41fd-b610-66342a2b7db0` returned "Edit datamodel is not available in Play mode". I did not start or stop Play. Studio Sound and SoundGroup listing is not done.
7. **Credits.** Account is Starter. 9,665 of 40,000 used, so 75.8% remain (30,335). This pass used about 3,100. No one is near the 10% stop line.

## 1. Inventory

| NPC or system | file:line | Current audio hook or gap |
|---|---|---|
| Gao (Master Smith), 4 nodes | `src/shared/NarrativeCatalog.luau:12-18` | No voice. Text only. |
| Lin (Shrine Maiden), 3 base nodes | `NarrativeCatalog.luau:19-24` | No voice. |
| Lin ending nodes Release, Summons, Postgame | `NarrativeCatalog.luau:52-54` | No voice. Picked by `Ending.linNode` (`DialogueService.luau:103`). |
| Wandering Hermit, 3 nodes | `NarrativeCatalog.luau:25-30` | No voice. Hut position set at `:63`. |
| Lore inscriptions (9) | `NarrativeCatalog.luau:34-44` | Read-only text. No audio. |
| Dialogue server | `src/server/Services/DialogueService.luau:35` | `remote:FireClient` sends `npc`, `node`, `revision`. This is where a voice key can be derived. No audio field. |
| Dialogue actions | `src/server/Services/DialogueActions.luau:19,45` | Forge, Armor, Level, Trade, Arsenal, Cross, Remain. No audio. |
| Dialogue client | `src/client/Controllers/DialogueController.luau:120-142` | Typewriter with a built-in `Tick` cue every 4th character (`:140`). No voice. |
| Dialogue view | `src/client/Controllers/DialogueView.luau:75` | `View.render` draws the node. No audio. |
| Townsfolk data | `src/shared/TownsfolkData.luau:4` | Roles: merchant, stroller, waterCarrier, caravanHand. Cap 24 (`:59`). |
| Townsfolk service | `src/server/Services/TownsfolkService.luau:302,461` | Spawns walkers. No Sound, no Prompt, no barks (grep found none). |
| Bosses | `src/shared/BossRoster.luau:120-124` | Baize, Slumbering Titan, Wu, Twin Sentinels (Zhao and Iron Bull, `:128`), Azure Wyrm, plus Shen (`:131`). No bark data. Shen has layers `Shen*` in `PresentationAssets.luau:158-161`. |
| Boss music | `src/client/Controllers/BossMusic.luau:19-24` | Uses `SoundService.BossMusic_<id>` if present, else `BossDrone` at 0.28. |
| Overworld soundscape | `src/client/Controllers/SoundscapeController.luau:112-178` | Loops by region and landmark: `ForestDay/Night` (`:138-139`), `SnowNight` (`:140`), `ThemeDay/Night/Vesperhold` (`:141-143`), `AmberfallRoar` (`:161`), `SaltreachSurf` (`:172`). Beds map: Snowfields to `FrostmereBlizzard`, MountainAscent to `AshenStairWind` (`:43`). Gain 0.22 to 0.48. |
| Gap: AridBasin bed | `SoundscapeController.luau:126-128` | AridBasin falls back to generic `Wind`. Only a surf loop near the coast. |
| Gap: forge interior | `SoundscapeController.luau` (no key) | No forge, bellows or anvil cue anywhere in `PresentationAssets.luau:145-197`. |
| Spatial audio pool | `src/client/Controllers/SpatialAudio.luau:38-90` | `Audio.id/play/at`. Voice cap 32 (`PresentationAssets.luau:209`). Lifetime 12 s. Pitch jitter. No SoundGroup. |
| Combat contact audio | `src/client/Controllers/GameFeelController.luau:30-52` | Whiff, DeflectSpark (`Clash` + `ParryBass`), Block/GuardBreak/StanceBreak (all `Clash`), Hit (`Flesh`, `GithubLightImpact`, `GithubHeavyImpact`). |
| Gap: stance break | `GameFeelController.luau:39-41` | StanceBreak reuses `Clash` at 0.9. No distinct cue. |
| Gap: enemy defeat, player hurt, low health | `GameFeelController.luau` (no keys) | None present. Grep for heartbeat or LowHealth in `src/client` and `src/shared` found only RunService hits. |
| Combat text callouts | `src/client/Controllers/CombatCallouts.luau:44,79,92` | Visual only. No sound. |
| Combat feedback | `src/client/Controllers/CombatFeedback.luau:58-104` | Camera and vignette only. No sound. |
| Skill audio | `src/client/Controllers/SkillAudio.luau:43-46` | `Audio.play(cue, parent, ...)`, falls back to pitched stand-ins when a slot is blank. |
| Overworld ambience | `src/client/Controllers/OverworldAmbience.luau:52-162` | Particles only (lanterns, aura). No Sound. |
| UI cues | `src/client/Controllers/UiKit.luau:29-33`, `HudKit.luau:142-148` | Hover, Click, Error use built-in `Tick`. Comment says swap the Id to re-skin. |
| Registry | `assets/OVERWORLD_AUDIO_UPLOADED.json` (381 lines) | Rows carry `assetId`, `operationId`, `source` (.ogg), `uploaded`, `moderationState`, `moderationChecked`, `cueKey`, `sha256`, `loop`. Example row at `:20-29`. |
| Audio table | `src/shared/PresentationAssets.luau:145-197` | Keys for combat, Nova, Sun, Shen, Vesper, Basin, Frostmere, Amberfall, Saltreach, Ashen, themes. Comment at `:143` says SoundService.AsuraAudio/<key> templates override. |

## 2. Voice assignments

Model for all speech: `eleven_v4`. v4 has no `voice_settings` (stability, speed), so there is nothing to record beyond the model. I added no audio tags, so every line is the canon text read plain. Source: model guide returned by `creative_get_model_guide` for `eleven_v4`. Canon `<i>` tags were stripped. The Lin Release line keeps its canon em dash (`NarrativeCatalog.luau:52`), because I did not rewrite canon.

| NPC | Voice | Voice ID | Auditions (same canon greeting line) | Reason |
|---|---|---|---|---|
| Gao | Eldrin, Wise Ancient Wizard Storyteller | `LvmvHEBEmMJBJw9UuhwO` | `auditions/gao_eldrin.mp3` (picked), `gao_rick.mp3` (Rick, `wcATjh8zBDfepqUbl99V`), `gao_schmitz.mp3` (Matthew Schmitz, `HAvvFKatz0uu0Fv55Riy`) | Library description lists "gentle rasp, patient cadence", gravelly, old, RPG questgiver use. Rick is flatter and American. Schmitz carries "venom" that suits a villain. Eldrin is the loudest of the three (-18.0 LUFS). |
| Lin | Simone, Calm, Warm Narrator | `UrHwYe995WqRWGlA4spv` | `auditions/lin_simone.mp3` (picked), `lin_niki.mp3` (Niki, `ljvo28cz3g2pJ1roaSVU`), `lin_bronwyn.mp3` (Bronwyn, `XZaHzN3l87VsxLaaU01w`) | "Warm, grounded contralto, calm, unhurried, low vocal tension" matches warm and measured. Bronwyn is Australian and more storyteller. Niki is British and softer. |
| Hermit | Arkadius, Old Storyteller | `O4uxPTtvgxrA0QCLHI1J` | `auditions/hermit_arkadius.mp3` (picked), `hermit_noah.mp3` (Noah, `OlQWvlX92ByiBPMvucf0`), `hermit_potato.mp3` (Potato, `0pkdtmrxitYBWv6q9NJO`) | Description says "deep, raspy... quick with a dry joke. Use with v4." That is wry and dry. Scottish accent marks him as an outsider on the road. Caveat: Gao and the Hermit are both gravel. Noah is the fallback if they blur. |
| Water carrier, stroller (female) | Lauren A | `xrKqcvKLaQvveV07zBaR` | none | Calm, natural, plain. Used for two barks. |
| Stroller (second voice) | Bronwyn | `XZaHzN3l87VsxLaaU01w` | `auditions/lin_bronwyn.mp3` | Reused so townsfolk do not sound like Lin. |
| Merchant | Noah | `OlQWvlX92ByiBPMvucf0` | `auditions/hermit_noah.mp3` | Middle-aged, wise, conversational. |
| Caravan hand | Potato | `0pkdtmrxitYBWv6q9NJO` | `auditions/hermit_potato.mp3` | Dry, stoic, earthy. |

Starter has 10 voice slots and 0 used (account_get_usage). I did not save any voice. All voices are library voices, called by ID. The lead should confirm that a library voice stays callable through the API after the creator adds it to the workspace. I did not test that.

Matching later lines: use the same voice ID, model `eleven_v4`, generations_count 1, plain text, no tags unless the creator hears a need. If tags are added later, add them to the whole NPC, not one line. Measured loudness differs per voice, so normalise in post (section 7).

## 3. Full NPC voice coverage plan

Line counts are estimates (inference). "Done" means generated this pass.

| NPC or type | Priority | Est. lines | Notes |
|---|---|---|---|
| Gao | P0 | 4 canon (done) + 6 for the opening quest and blacksmith payoff (second wave) | The slice ends at his forge. Add short reaction lines for forge success, armour, arsenal. |
| Quest giver (story worker) | P0 | 8 to 12 (second wave) | Voice not chosen. Pick after the story worker names the character. Do not reuse Lin or Gao. |
| Lin | P1 | 6 canon (3 done in base, 3 ending: all done) + 4 | Level-up acknowledgement and farewell are short and cheap. |
| Wandering Hermit | P1 | 3 canon (done) + 4 | Add boss-specific weakness hints, one per sovereign. |
| Merchant | P2 | 4 barks (1 done) | Stall and trade lines. |
| Water carrier | P2 | 3 barks (1 done) | |
| Stroller | P2 | 6 barks (2 done) | Heat, greeting, farewell, weather. |
| Caravan hand | P2 | 4 barks (1 done) | Road and wagon warnings. |
| Lore inscriptions, 9 | P3 | 9 optional read-aloud | Narrator voice. Not chosen. Skip until the slice ships. |
| Bosses (Baize, Titan, Wu, Zhao, Iron Bull, Wyrm, Shen) | P2 | 6 to 10 effort and phase-shout clips each, about 50 | Non-speech vocals and short taunts. Shen already has `ShenRoar`, `ShenGrowlExhale` (`PresentationAssets.luau:158-161`). ElevenLabs sound effects can make creature vocals. Check each one by ear. |
| Player (Emissary) | P3 | 0 | Silent protagonist. Keep hurt and effort as non-voice SFX. |
| Total new speech after wave 1 | | about 90 to 110 | At about 120 characters per line, 11,000 to 13,000 characters, inside the 30,335 left. |

## 4. Dialogue and SFX priorities

Dialogue:
1. P0: Gao and the quest giver for the voiced vertical slice (`CLAUDE.md` plan: voiced NPC gives a quest, player spends reward at Gao).
2. P0: Fix the 12 s lifetime and pitch jitter before wiring speech (section 6). Without that, two clips truncate and every line wobbles.
3. P1: Lin and the Hermit canon nodes, then their short reactions.
4. P2: Townsfolk barks need an interaction or proximity trigger that does not exist yet (`TownsfolkService.luau` has none).
5. P2: Boss vocals.

SFX:
1. P0 combat: `blade_clash`, `deflect`, `heavy_impact_armour`, `stance_break`. They replace repeated `Clash` use at `GameFeelController.luau:35-41,47`.
2. P0: `player_hurt`, `enemy_defeat`. Neither exists today.
3. P1: `heartbeat_low_health_loop`. Needs a health-threshold trigger in the HUD or a controller (not found in the files I read).
4. P1: `forge_interior_loop` and `anvil_hammer` for Gao's forge scene.
5. P2: `mountain_wind_loop`, `aridbasin_saltreach_loop`. Check by ear against `AshenStairWind` and the existing Saltreach rows first. `assets/OVERWORLD_AUDIO_UPLOADED.json` already has a `saltreach_basin_r2` row, so the AridBasin bed may duplicate it.

## 5. Generated files

All paths are under `outputs/research/asuras-path-development/audio/`. Model for speech is `eleven_v4`. Model for sound effects is `eleven_text_to_sound_v3`. Durations and loudness are measured (pyloudnorm, my readback). Credits are the per-generation price the tool reported. The account counter rose about 3,100 in total, so per-file prices under-count by roughly 230 (cause unknown; one voice was quoted higher at generation time than in the final status).

### Auditions (9)

| Path | Dur | Text | Credits |
|---|---|---|---|
| `auditions/gao_rick.mp3` | 8.88 s | Gao greeting (canon) | 112 |
| `auditions/gao_eldrin.mp3` | 9.28 s | Gao greeting | 112 |
| `auditions/gao_schmitz.mp3` | 9.20 s | Gao greeting | 112 |
| `auditions/lin_simone.mp3` | 10.96 s | Lin greeting (canon) | 143 |
| `auditions/lin_niki.mp3` | 10.64 s | Lin greeting | 143 |
| `auditions/lin_bronwyn.mp3` | 11.44 s | Lin greeting | 143 |
| `auditions/hermit_arkadius.mp3` | 8.16 s | Hermit greeting (canon) | 97 |
| `auditions/hermit_noah.mp3` | 7.36 s | Hermit greeting | 97 |
| `auditions/hermit_potato.mp3` | 7.76 s | Hermit greeting | 97 |

### Speech: canon nodes (13) and barks (5)

| Path | Dur | LUFS | Peak | Text source | Voice | Credits |
|---|---|---|---|---|---|---|
| `voice/gao_greeting.mp3` | 9.28 s | -18.0 | -1.6 | Gao.Greeting (`NarrativeCatalog.luau:13`), copy of the audition | Eldrin | (audition) |
| `voice/gao_armor.mp3` | 7.44 s | -16.6 | -2.5 | Gao.Armor (`:15`) | Eldrin | 110 |
| `voice/gao_forge.mp3` | 8.80 s | -15.6 | -0.8 | Gao.Forge (`:16`) | Eldrin | 104 |
| `voice/gao_remembrance.mp3` | 10.72 s | -15.5 | -1.2 | Gao.Remembrance (`:17`) | Eldrin | 125 |
| `voice/lin_greeting.mp3` | 10.96 s | -27.5 | -6.0 | Lin.Greeting (`:20`), copy of the audition | Simone | (audition) |
| `voice/lin_ascend.mp3` | 10.48 s | -27.4 | -6.0 | Lin.Ascend (`:22`) | Simone | 123 |
| `voice/lin_shen.mp3` | 11.76 s | -27.4 | -9.3 | Lin.Shen (`:23`) | Simone | 156 |
| `voice/lin_release.mp3` | 12.08 s | -27.7 | -9.4 | Lin.Release (`:52`) | Simone | 177 |
| `voice/lin_summons.mp3` | 9.92 s | -27.1 | -8.7 | Lin.Summons (`:53`) | Simone | 153 |
| `voice/lin_postgame.mp3` | 8.64 s | -28.2 | -9.1 | Lin.Postgame (`:54`) | Simone | 125 |
| `voice/hermit_greeting.mp3` | 8.16 s | -27.4 | -6.2 | Hermit.Greeting (`:26`), copy of the audition | Arkadius | (audition) |
| `voice/hermit_trade.mp3` | 10.16 s | -23.4 | -5.4 | Hermit.Trade (`:28`) | Arkadius | 124 |
| `voice/hermit_weakness.mp3` | 13.44 s | -24.0 | -1.5 | Hermit.Weakness (`:29`) | Arkadius | 168 |
| `voice/bark_waterCarrier_water.mp3` | 4.00 s | -16.2 | -1.2 | "Water, cold and clean. Mind the road, traveller." | Lauren A | 48 |
| `voice/bark_merchant_weights.mp3` | 3.20 s | -20.5 | -3.4 | "Fair weights, fair prices. Have a look." | Noah | 39 |
| `voice/bark_stroller_heat.mp3` | 3.36 s | -23.1 | -4.7 | "Hot again. Even the shade is tired." | Bronwyn | 35 |
| `voice/bark_caravanHand_road.mp3` | 3.52 s | -18.4 | -1.2 | "Keep to the road. The wagons won't stop for you." | Potato | 48 |
| `voice/bark_stroller_farewell.mp3` | 2.00 s | -19.0 | -1.6 | "Safe travels, stranger." | Lauren A | 23 |

The barks make no lore claims. The "Hot again" bark assumes a warm region; use it only in AridBasin or Amberfall (inference).

### Combat and forge SFX (8)

| Path | Dur | LUFS | Peak | Prompt (shortened; full prompt in the ElevenLabs flow history) | Credits |
|---|---|---|---|---|---|
| `sfx/blade_clash.mp3` | 1.48 s | -26.0 | -7.5 | Two steel swords clash once, short ringing tail, dry | 5 |
| `sfx/deflect.mp3` | 1.20 s | -16.7 | -3.5 | Parry, bright but soft ring, quick whoosh, no harsh highs | 4 |
| `sfx/heavy_impact_armour.mp3` | 1.48 s | -13.4 | -1.4 | Heavy weapon on plate armour, dull crunch, low thud | 5 |
| `sfx/enemy_defeat.mp3` | 2.48 s | -14.8 | -1.6 | Armoured enemy collapses, armour clatters, low exhale | 8.3 |
| `sfx/player_hurt.mp3` | 1.00 s | -21.2 | -0.6 | Blade through cloth and flesh, muffled, no scream | 3.3 |
| `sfx/stance_break.mp3` | 2.00 s | -16.1 | -2.6 | Guard shattered, resonant crack, deep boom, weapon recoil | 6.7 |
| `sfx/heartbeat_low_health_loop.mp3` | 6.00 s | -16.3 | -0.4 | Slow deep muffled heartbeat, low frequencies only, loop true | 20 |
| `sfx/anvil_hammer.mp3` | 2.00 s | -34.5 | -17.9 | Hammer on glowing iron, one strike, ringing tail | 6.7 |

All used `prompt_influence` 0.5 (0.6 for the heartbeat). "No voices, no music" was in every prompt.

The heartbeat peaks at -0.4 dBFS. Its prompt asked for low frequencies only, but I did not measure its spectrum. Check for high-frequency content by ear or low-pass it at about 250 Hz (inference) before use.

### Ambience loops (3)

| Path | Dur | LUFS | Peak | Prompt | Credits |
|---|---|---|---|---|---|
| `ambience/forge_interior_loop.mp3` | 20 s | -30.8 | -1.3 | Stone forge: slow bellows, coals crackling, distant hammer every few seconds, loop true | 66.7 |
| `ambience/mountain_wind_loop.mp3` | 20 s | -41.3 | -28.9 | Steady mountain wind, slow swells, faint crag whistle, loop true | 66.7 |
| `ambience/aridbasin_saltreach_loop.mp3` | 20 s | -39.1 | -27.5 | Dry salt basin midday, low warm wind, sand hiss, distant gulls, loop true | 66.7 |

The two wind beds are very quiet (peaks near -28 dBFS). They need +15 to +20 dB of make-up gain, or a louder regenerate, before upload. The forge bed peak (-1.3) is probably the hammer strikes.

## 6. Integration points

Playback hooks (modules and functions):

1. **Dialogue voice.** `DialogueController.luau:120-142`, the `Dialogue` branch after `View.render(...)` at about `:129`. Resolve `p.npc` and `p.node` (both are in the packet, `DialogueService.luau:35`) to a cue key `Voice_<npc>_<node>`, for example `Voice_Gao_Greeting`. Play it flat in `SoundService` or at the NPC's root. Stop it on `Close` (`:120`) and when a new node arrives (the `Generation` counter at `:126` is the existing guard).
2. **Typewriter sync.** In the same loop (`:135-142`) replace the fixed `task.wait(0.022)` with `duration / count` when a clip exists, so text reveals as the line is spoken.
3. **`SpatialAudio.luau`.** Add an optional lifetime argument to `Audio.play` (`:45`) and use it at `:72` (`task.delay(LIFETIME, ...)`), so voice clips use clip length plus a margin. Pass pitch 1 for speech. Set `s.SoundGroup` inside `Audio.play` (`:45-70`) from a key-to-group table.
4. **Combat cues.** `GameFeelController.luau:35-52`:
   - DeflectSpark (`:35-38`): add `Deflect`.
   - Block (`:39-41`): `BladeClash`.
   - StanceBreak: split from the Block branch, play `StanceBreak`.
   - Armored hit (`:47`): `HeavyImpactArmour`.
   - Hit on flesh (`:52`): keep `Flesh`.
   - Player hurt: when the target is the own player, add `PlayerHurt`.
   - Enemy defeat: play `EnemyDefeat` where the event kind for death is handled (I did not find the death kind in these lines; the lead should locate it).
5. **Low health.** A looped `Heartbeat` started and stopped by a health-fraction check, in `SoundscapeController.Update` (`:185-236`) via `setLoop(...)` (`:60-78`), gain about 0.3, only while the own snapshot is active. The health source is not in the files I read.
6. **Beds.** In `SoundscapeController.updateEnvironment`, add `AridBasin` to the `ambientKeys` table at `:43`, and a `mountain` entry if wanted. The table lookup at `:126-128` already falls back to `Wind` when `Audio.id(...)` is empty.
7. **Forge.** A proximity loop for `ForgeInterior` at Gao's position (`NarrativeCatalog.luau:12`: X=-86, Y=603, Z=899) using `setLoop(self, "ForgeInterior", dist < R, 0.3, pos, 8, 45)`, same pattern as `VesperTorch` (`:147`). `AnvilHammer` can fire from the Forge dialogue action (`DialogueActions.luau:19`).
8. **Townsfolk barks.** `TownsfolkService.luau` is server-side and has no audio. Barks belong on the client: a proximity check over resident models, `Audio.at("Bark_<role>_<n>", rootPos, 0.5)`. Needs a spawn-tag or attribute with the role (`TownsfolkData.luau:4`).

SoundGroups (recommended, inference; none exist):

| Group | Contents | Starting volume |
|---|---|---|
| `Master` | parent of the rest | 1.0 |
| `Music` | `Theme*`, `BossMusic_*`, `BossDrone` | 0.8 |
| `Ambience` | beds, wind, water, forge | 0.7 |
| `Sfx` | combat, spells, impacts | 1.0 |
| `Dialogue` | `Voice_*`, barks | 1.0 (sidechain: duck Music and Ambience by 4 to 6 dB while a clip plays) |
| `Ui` | `UiKit` cues | 0.8 |

Upload and register (inference from the existing registry, not from reading the upload script):

1. Convert the mp3 to ogg to match the `.ogg` sources in `assets/OVERWORLD_AUDIO_UPLOADED.json` (e.g. `:20-29`). Normalise first (section 7). `tools/assets/build_audio.py` exists in `tools/assets/`; I did not read it.
2. Upload through Open Cloud assets/v1 as an Audio asset. The registry's own note says moderation state comes from "Open Cloud assets/v1 readMask=moderationResult" (`OVERWORLD_AUDIO_UPLOADED.json:2`). Wait for `Approved`, then record it.
3. Add a row per file with the same fields as the sample row: `assetId` as `rbxassetid://...`, `operationId`, `source`, `uploaded`, `moderationState`, `moderationChecked`, `cueKey`, `sha256`, `loop` (true for the 4 loops).
4. Add the approved IDs to `PresentationAssets.Audio` (`PresentationAssets.luau:145-197`). The comment at `:142` applies: only owned, uploaded IDs go there. Never fake an ID.
5. Keys I suggest: `BladeClash`, `Deflect`, `HeavyImpactArmour`, `EnemyDefeat`, `PlayerHurt`, `StanceBreak`, `Heartbeat`, `AnvilHammer`, `ForgeInterior`, `MountainWind`, `AridBasinBed`, `Voice_<Npc>_<Node>`, `Bark_<Role>_<n>`.
6. Roblox voice limit is 32 concurrent (`PresentationAssets.luau:209`). Dialogue should always win a slot. Audio.play evicts the first non-looped voice (`SpatialAudio.luau:50-55`), so speech needs priority or its own pool.

## 7. Loudness targets

All values are my recommendations (inference). Roblox publishes no loudness standard that I found.

| Class | Target (integrated) | Peak | Measured now |
|---|---|---|---|
| Dialogue | -20 LUFS | -1.5 dBFS or lower, limiter on | Gao -15.5 to -18.0. Lin -27.1 to -28.2. Hermit -23.4 to -27.4. Barks -16.2 to -23.1. |
| Combat one-shots | -18 LUFS short term | -3 dBFS | -13.4 to -26.0 |
| Heartbeat | -24 LUFS | -6 dBFS, no content above about 250 Hz | -16.3, peak -0.4 |
| Ambience beds | -28 LUFS at gain 1.0, then played at 0.25 to 0.35 like existing loops (`SoundscapeController.luau:138-148`) | -6 dBFS | Winds -39 to -41. Forge -30.8. |

Gains to hit -20 LUFS for dialogue: Lin about +7.5 dB, Hermit greeting +7.4, Hermit others +3.4 to +4, Gao -2 to +4. Applying that to `hermit_greeting` (peak -6.2) would clip, so a limiter is needed. Do this in a script, once, for all files in a voice, so a voice stays consistent.

## 8. Licence notes

- **Generated audio.** The account is on the ElevenLabs Starter tier (`account_get_usage`: tier `starter`, status `active`). Third-party summaries say paid plans, Starter included, carry a commercial licence for audio generated while subscribed, and the free tier does not ([bigvu pricing guide](https://bigvu.tv/blog/elevenlabs-pricing-2026-plan-worth/), [licenseorg](https://www.licenseorg.com/blog/ai-voice-licensing-elevenlabs)). I found no source saying Starter output needs attribution, but the sources are third-party, and the web search did not settle it. Check ElevenLabs' own help-center terms before release.
- **Voice library voices.** All voices here are shared library voices (category professional). Their individual terms were not read. Re-check each voice's page for commercial and game use.
- **Shipped library voices, terms read 19 Dec 2026** (creator accepted AU-16 and AU-17 "for now", 19 Dec). The shipped voices are Eldrin `LvmvHEBEmMJBJw9UuhwO` (Gao), Simone `UrHwYe995WqRWGlA4spv` (Lin, opening), Arkadius `O4uxPTtvgxrA0QCLHI1J` (Hermit) and George `oylComjHJMHCmqidJk2u` (Monk barks). The others in section 2 were auditions only.
  - **Per-voice pages were not read.** They need a signed-in ElevenLabs session, which an agent does not have. The API lists each voice as `is_library_voice: true`, category professional, with no terms fields. An owner can set a notice period and live moderation (Voice Library Addendum s.4); that page is where any custom restriction would show.
  - **Platform terms that apply to all four:**
    - A paid user may use the Services commercially ([terms-of-use](https://elevenlabs.io/terms-of-use) s.1(c)(ii)).
    - Output rights stay with the user "except as expressly set forth" (s.4(c)(i)).
    - No credit to the voice owner is required or requested (ToS and [Voice Library Addendum](https://elevenlabs.io/vla)).
    - Generated audio stays usable if an owner removes a voice (VLA s.4).
    - The [use policy](https://elevenlabs.io/use-policy) bans glorified serious violence and gratuitous gore. Our lines are neither.
  - **Remaining check:** the creator, signed in, opens each of the four voices in the Voice Library and notes any notice period or custom restriction here. Our boss voices (section 33 of SFX_AUDITIONS) are designed voices owned by the account, so this does not apply to them.
- **Music has extra limits** on Starter (no streaming distribution, per the same summaries). I generated no music.
- **Project rule.** `CLAUDE.md` allows ElevenLabs SFX. Record each use in `assets/CREDITS.md` as "ElevenLabs, generated, Starter plan, Dec 2026", with the voice names above. This follows the existing CC-BY credit habit; ElevenLabs output is not CC-BY.
- **Roblox policy** on AI-generated voice and audio was not checked. Do that before upload.
- **Keep paying while shipping.** The licence claim covers audio generated during the subscription. Do not lapse before the second wave is generated.
- **Privacy.** No personal details were sent in any request.

## 9. Open items for the lead

1. Listen to the 9 auditions and the 4 loops. I could not.
2. Studio SoundGroup and Sound listing needs a read when Studio is out of Play.
3. Fix `SpatialAudio` lifetime, pitch and SoundGroup assignment before wiring speech.
4. Confirm the death-event and health hooks (section 6, items 4 and 5).
5. Second wave: the story worker's lines. Quest giver voice still unpicked.

## Wave 2: grimdark slice lines and normalisation

Source text: "Slice lines v2", `story-grimdark.md:7-26`, v2 column, used exactly as written. Q7 stays on-screen text. Q15 (Shen) is not voiced. Model `eleven_v4`, plain text, no tags, generations_count 1. Upload nothing: the lead uploads.

### Monk voice (Q5, Q6)

Excluded: Eldrin, Arkadius, Simone, Noah, Potato, Lauren A, Bronwyn, Rick, Schmitz. Three library voices read Q5 ("Leave it hanging. It has cost enough."). I could not listen, so the pick rests on the library descriptions.

| Audition | Voice | Voice ID | Library description (shortened) | Duration |
|---|---|---|---|---|
| `auditions/monk_george.mp3` (picked) | George, Seasoned, Calm and Resonant | `oylComjHJMHCmqidJk2u` | mature, deep, resonant, "quietly authoritative", measured pacing, subtle dry humour | 2.72 s |
| `auditions/monk_ernie.mp3` | Ernie, Mature, Calm, Reassuring, Deep | `ZROBHsqxfaSZO925IyeV` | older man, deep, calm, "friendly" | 2.64 s |
| `auditions/monk_nathan.mp3` | Nathan, Warm, Deep Sleep Story Narrator | `Jr0eJTLeBJLy415J4T8R` | warm, deep, soothing bedtime narration | 2.80 s |

Pick: George. He is low and mature, and the description reads as plain and unhurried. Ernie is billed as friendly and Nathan as soothing, which is the wrong register for a monk guarding a bell. Caveat: George has a German accent (library label). The Hermit already has a Scottish accent. If the creator wants no accent on the monk, Ernie is the fallback. The Q5 file is a copy of the George audition. Q6 was generated with the same voice.

### Manifest: slice lines

LUFS and peaks are measured (pyloudnorm and the decoded mp3). Durations are the encoded files and include about 0.04 s of mp3 padding. Credits are the tool's reported price per generation. "Before" is the raw ElevenLabs file. All peaks are sample peaks.

| ID | Speaker | Cue key | File (raw in `voice_v2/`, normalised in `normalised/voice_v2/`) | Dur | LUFS before | LUFS after | Peak after (dBFS) | Credits |
|---|---|---|---|---|---|---|---|---|
| Q1 | Lin | `Voice_Lin_BellOffer` | `lin_bell_offer.mp3` | 6.53 s | -26.4 | -19.5 | -2.4 | 97 |
| Q2 | Lin | `Voice_Lin_BellWho` | `lin_bell_who.mp3` | 3.63 s | -27.9 | -21.2 | -2.4 | 42 |
| Q3 | Lin | `Voice_Lin_BellAccepted` | `lin_bell_accepted.mp3` | 2.77 s | -26.7 | -19.9 | -3.4 | 45 |
| Q4 | Lin | `Voice_Lin_BellReminder` | `lin_bell_reminder.mp3` | 6.11 s | -26.7 | -19.9 | -2.4 | 93 |
| Q11 | Lin | `Voice_Lin_BellDone` | `lin_bell_done.mp3` | 5.15 s | -26.3 | -19.6 | -2.4 | 66 |
| Q14 | Lin | `Voice_Lin_ShenLate` | `lin_shen_late.mp3` | 4.21 s | -27.8 | -21.0 | -2.5 | 51 |
| Q8 | Gao | `Voice_Gao_BellOre` | `gao_bell_ore.mp3` | 3.00 s | -17.6 | -21.8 | -6.7 | 38 |
| Q9 | Gao | `Voice_Gao_BellRing` | `gao_bell_ring.mp3` | 5.25 s | -16.6 | -20.9 | -5.6 | 56 |
| Q10 | Gao | `Voice_Gao_BellForge` | `gao_bell_forge.mp3` | 4.21 s | -15.0 | -19.3 | -5.5 | 57 |
| Q12 | Hermit | `Voice_Hermit_SevenPoured` | `hermit_seven_poured.mp3` | 3.71 s | -26.9 | -22.2 | -3.6 | 34 |
| Q13 | Hermit | `Voice_Hermit_SeventhBell` | `hermit_seventh_bell.mp3` | 4.36 s | -27.1 | -22.6 | -4.9 | 58 |
| Q5 | Monk | `Bark_Monk_Sighted` | `monk_sighted.mp3` | 2.77 s | -29.4 | -20.8 | -2.4 | 37 (audition) |
| Q6 | Monk | `Bark_Monk_Falls` | `monk_falls.mp3` | 1.41 s | -27.7 | -19.6 | -2.8 | 12 |

Credits: wave 2 listed prices sum to 760 including 74 for the two rejected monk auditions. The account counter rose from 9,665 to 10,801 (1,136). The gap is the same unexplained under-count as wave 1 (inference: the Hermit voice bills higher than its listed price). Now 10,801 of 40,000 used, 73% remain (29,199). No stop condition.

### Manifest: existing 13 canon lines, normalised (same names)

| File | Dur | LUFS before | LUFS after | Peak after |
|---|---|---|---|---|
| `voice/gao_greeting.mp3` | 9.33 s | -18.0 | -22.2 | -5.9 |
| `voice/gao_armor.mp3` | 7.47 s | -16.6 | -20.9 | -6.7 |
| `voice/gao_forge.mp3` | 8.83 s | -15.6 | -19.8 | -5.1 |
| `voice/gao_remembrance.mp3` | 10.76 s | -15.5 | -19.8 | -5.4 |
| `voice/lin_greeting.mp3` | 11.00 s | -27.5 | -20.7 | -2.4 |
| `voice/lin_ascend.mp3` | 10.53 s | -27.4 | -20.6 | -2.4 |
| `voice/lin_shen.mp3` | 11.81 s | -27.4 | -20.5 | -2.4 |
| `voice/lin_release.mp3` | 12.12 s | -27.7 | -20.8 | -2.5 |
| `voice/lin_summons.mp3` | 9.95 s | -27.1 | -20.2 | -2.4 |
| `voice/lin_postgame.mp3` | 8.67 s | -28.2 | -21.3 | -2.4 |
| `voice/hermit_greeting.mp3` | 8.20 s | -27.4 | -22.8 | -2.5 |
| `voice/hermit_trade.mp3` | 10.19 s | -23.4 | -19.2 | -2.4 |
| `voice/hermit_weakness.mp3` | 13.48 s | -24.0 | -19.8 | -2.2 |


### Manifest: SFX and forge loop

| File | Dur | LUFS before | LUFS after | Target | Peak after |
|---|---|---|---|---|---|
| `sfx/blade_clash.mp3` | 1.52 s | -26.0 | -19.1 | -18 | -3.8 |
| `sfx/deflect.mp3` | 1.23 s | -16.7 | -18.2 | -18 | -5.3 |
| `sfx/heavy_impact_armour.mp3` | 1.52 s | -13.4 | -18.0 | -18 | -6.1 |
| `sfx/enemy_defeat.mp3` | 2.51 s | -14.8 | -18.2 | -18 | -5.5 |
| `sfx/player_hurt.mp3` | 1.04 s | -21.2 | -18.9 | -18 | -3.4 |
| `sfx/stance_break.mp3` | 2.04 s | -16.1 | -18.2 | -18 | -4.6 |
| `sfx/heartbeat_low_health_loop.mp3` | 6.03 s | -16.3 | -18.4 | -18 | -3.9 |
| `sfx/anvil_hammer.mp3` | 2.04 s | -34.5 | -18.2 | -18 | -3.8 |
| `ambience/forge_interior_loop.mp3` | 20.04 s | -30.8 | -28.5 | -28 | -6.7 |

`blade_clash` (-19.1) and `player_hurt` (-18.9) land 0.9 to 1.1 LU quieter than -18. Their raw peaks are sharp, so the -3 dBFS limiter ceiling stops the gain rising further. Every other file is within 0.5 LU of target. The forge loop is 0.5 LU under -28.

### Clips over 12 s

| File | Dur | Note |
|---|---|---|
| `voice/hermit_weakness.mp3` (and normalised copy) | 13.44 s raw, 13.48 s encoded | Cut by `SpatialAudio.luau:72` unless the lifetime is raised or passed in. |
| `voice/lin_release.mp3` (and normalised copy) | 12.08 s raw, 12.12 s encoded | Same. Over by under 0.2 s. |
| `ambience/forge_interior_loop.mp3` | 20 s | Looped, so the 12 s lifetime does not apply (`SpatialAudio.luau:70-72` sets the 12 s timer only inside `if not s.Looped`). |

No v2 slice line exceeds 6.6 s.

### Files and re-run

- Normalised output: `audio/normalised/{voice,voice_v2,sfx,ambience}/*.mp3`, same names as the raw files.
- Script: `audio/normalised/normalise.py` (re-runnable). Needs `soundfile pyloudnorm numpy scipy lameenc`. Run `python -I normalise.py --libs <dir with those packages>`. It writes `manifest.csv` beside it.
- Format: mp3 at 160 kbps via LAME. I did not produce ogg. The existing registry uses `.ogg` sources (`assets/OVERWORLD_AUDIO_UPLOADED.json:20-29`); Roblox accepts mp3 (per the coordinator), so no conversion is needed.
- Limits: peaks are sample peaks, not true peaks. Per-voice gain means single files vary by a few LU. I could not listen to the results, so limiter artefacts are unchecked by ear.
- Barks (`voice/bark_*`) and the two wind beds were not normalised; they were not in the request.

## Wave 3: tagged Q5 retake (2 Dec, creator-approved)

The creator approved one tagged take of the monk's sighted bark, per `monk-voice-recommendation.md` option (b): about 55 credits, at most about 80. Nothing is uploaded or wired yet. The take waits on the creator's ear.

- **Settings:** model `eleven_v4`, voice George (`oylComjHJMHCmqidJk2u`, still callable in the workspace), generations_count 1, no `voice_settings`. Text: `[tired] Leave it hanging. [exhales] It has cost enough.`
- **Cost:** 55 credits, matching the estimate. The account counter rose from 10,801 to 10,856, exactly the listed price this time. The tags are billed as characters (the text is 55 characters).
- **Files:**
  - Raw: `audio/auditions/monk_george_q5_tagged.mp3`.
  - Level-matched: `audio/auditions/monk_george_q5_tagged_norm.mp3`. This is `normalise.py`'s Monk job run with this take in Q5's place: one gain over Q5 and Q6, -20 LUFS, peak at most -1.5 dBFS.
  - The in-game files are unchanged.

| File | Length | Voiced | LUFS | Peak (dBFS) |
|---|---|---|---|---|
| Q5 in the game now (`normalised/voice_v2/monk_sighted.mp3`) | 2.77 s | 2.60 s | -20.8 | -2.4 |
| Tagged Q5, raw | 3.68 s | 3.43 s | -31.3 | -9.7 |
| Tagged Q5, level-matched | 3.71 s | 3.49 s | -21.8 | -2.4 |

- **Reading the numbers:** the tagged take is 0.9 s longer, the exhale between the two sentences. It is 1.9 LU quieter raw. Under the shared Monk gain it would ship 1 LU below today's Q5, and it would lift Q6 from -19.6 to -17.8 LUFS. A tagged Q6 would rebalance the pair.
- **Pass test (the creator's ear):** it sounds worn, not kindly; the German accent is faint; and it reads as a different person from Gao and the Hermit.
- **If it passes:**
  - Generate Q6, `[tired] [softly] Let it hang.`, for about 29 credits, which needs the creator's go-ahead.
  - Copy both takes over `voice_v2/monk_*.mp3` and re-run `normalise.py`.
  - Upload them and swap the two ids in `src/shared/PresentationAssets.luau:79-80`, `assets/RD_SLICE_AUDIO_UPLOADED.json` and `assets/CREDITS.md`.
- **If it fails:** option (c), at most two library voices on the same text, about 110 to 165 credits. That also needs a go-ahead.

## Wave 4: Gao's greeting re-voiced for "the Splintering" (2 Dec, creator-approved)

The creator renamed "Jade Cataclysm" to "the Splintering" and approved re-voicing Gao's greeting: "yes that's fine. as long as credits are never charged to my bank card." The new take is uploaded, approved and wired in, and the dialogue text matches it.

- **Settings:** as for Gao's other clips (`story-decisions.md`, Gao's greeting): model `eleven_v4`, voice Eldrin (`LvmvHEBEmMJBJw9UuhwO`), plain text, no tags, generations_count 1. Text: "I lost my eyes to the Splintering. Still, I can hear the blood upon your blade. What burden have you brought?"
- **Cost:** 109 credits, matching the estimate. The counter rose from 10,856 to 10,965 of the plan's 40,000 included characters. Overage stayed at $0, so nothing was billed beyond the plan.
- **Files:**
  - Raw: `audio/voice/gao_greeting.mp3`, replaced. The old raw was a byte-identical copy of `audio/auditions/gao_eldrin.mp3`, which stays.
  - Upload source: `audio/normalised/voice/gao_greeting.mp3`. It is the Gao group's recorded gain (-3.8 dB, `manifest.csv`) applied to this take alone, limited at -2.0 dBFS. The other Gao clips are untouched.
  - The ledger row `Voice_Gao_Greeting` in `assets/RD_SLICE_AUDIO_UPLOADED.json` describes this take (sha256 `29c7056f…`). Nothing references the old upload, `rbxassetid://98721260447964` (sha256 `1eb11f2a…`), any more.

| File | Length | Voiced | LUFS | Peak (dBFS) |
|---|---|---|---|---|
| Greeting in the game now | 9.33 s | 9.07 s | -22.2 | -5.9 |
| Splintering take, raw | 8.64 s | 8.40 s | -17.4 | -1.6 |
| Splintering take, normalised | 8.67 s | 8.38 s | -21.5 | -5.8 |

- **Uploaded and wired (2 Dec, one commit):**
  - Uploaded through the Studio MCP (`open_cloud_invoke`, Open Cloud assets/v1) as `rbxassetid://78225790789507`, operation `c879c87e-4025-446a-9a39-53df02e314c9`. The moderation readback went from Reviewing to Approved within about ten minutes.
  - `src/shared/PresentationAssets.luau:81` carries the new id. The ledger row and the `manifest.csv` row describe the new take.
  - `src/shared/NarrativeCatalog.luau:13` reads "I lost my eyes to the <i>Splintering</i>."
- **Not checked by ear:** I cannot listen. The pass test is that Eldrin sounds like Gao's other three lines and says "Splintering" cleanly.

## S-01 (D18), 4 Dec 2026: draught, caw, thunder

Three ElevenLabs sound effects, model `eleven_text_to_sound_v3`, `prompt_influence` 0.5, `generations_count` 1, one generation each, no retries. Nothing uploaded and no `src/` edit yet.

**Counter (`account_get_usage`, Starter plan):** before 10,965 of 40,000 characters, overage 0 USD; after 11,007, overage 0 USD. Used 42 (tool prices 20 + 5 + 16.7). Estimates were 125 in total, so about 29,000 stayed free. No add-on, top-up or usage billing was touched.

| File (raw, `audio/sfx/`) | Prompt (all end "No voices, no music.") | Settings | Credits | Raw dur | LUFS | Peak |
|---|---|---|---|---|---|---|
| `s01_draught_loop.mp3` | Soft cold air draught seeping through a narrow crack in an old stone wall, low hollow whisper, faint stone-cavity resonance, steady and quiet, no gusts, dark fantasy crypt. | 6 s, loop on | 20 | 6.00 s | -35.2 | -17.6 |
| `s01_crow_caw.mp3` | A single crow caw, one harsh raspy call from a large black raven, dry, close, short natural tail, no other birds, no wind. | 1.5 s | 5 | 1.48 s | -26.7 | -15.9 |
| `s01_thunder.mp3` | One huge thunderclap, sharp electric crack then a deep rolling boom with a long rumbling tail fading into distance, dark fantasy storm, no rain. | 5 s | 16.7 | 5.00 s | -17.2 | -1.4 |

Measured with soundfile (libsndfile mp3 decode) and pyloudnorm; peaks are sample peaks. No ffmpeg on this machine.

**Fixes made by re-cutting (no regeneration), script `audio/normalised/normalise_s01.py`:**
- Draught: the raw "loop" fades from -34 to -55 dB over its first 1.6 s and the ends differ by 7.4 dB (50 ms RMS), so it does not loop. The deliverable is the steady part from 2.3 s, gust-levelled (250 ms RMS pulled to its median), 0.5 s equal-power crossfade, 3.2 s. Seam energy within 0.4 dB. The first audit also caught a once-per-loop swell and an mp3 encoder-delay dropout, so the loop ships as a gapless OGG written straight from floats (`normalised/sfx/s01_draught_loop_xf.ogg`). The mp3 copies are not deliverables.
- Caw: the generator gave two calls (0.04 to 0.40 s and 0.74 to 1.10 s). Kept the first, 5 ms in, 60 ms out: `sfx/s01_crow_caw_trim.mp3`, 0.52 s.

**Normalised copies (`audio/normalised/sfx/`)**

| File | Dur | LUFS after | Target | Peak after |
|---|---|---|---|---|
| `s01_draught_loop_xf.ogg` | 3.20 s | -28.1 | -28 (ambience bed) | -13.7 |
| `s01_crow_caw_trim.mp3` | 0.52 s | -18.4 | -18 (SFX) | -9.4 |
| `s01_thunder.mp3` | 5.04 s | -18.4 | -18 (SFX) | -3.9 |

**agy-worker audit (slot 2; the agent cannot listen, so it judged from measurements and spectra):**
- Thunder: PASS. Raw peak -1.4 dBFS, no clipping; crack at 0.10 s, rumble tail fades to -88 dB, no rain or tonal lines. Use the normalised copy.
- Caw: raw REJECT (two calls). The trim PASSES on re-audit: one call, clean start and end, no click.
- Draught: raw REJECT. First _xf copy REJECT (gust swell, encoder dropout). On re-audit the gust, dropout and whistle checks cleared (envelope span 1.4 dB at 250 ms, no 3.2 s periodicity, 82% of energy below 150 Hz) but a 25 to 35 ms notch at the end of the OGG remained, caused by decoding the mp3 end padding. I rebuilt the OGG from floats; I checked it myself (last 1 ms -32.6 dB, first 1 ms -37.9 dB, body about -30). This last rebuild was not re-run through agy.
- Still owed: an ear check on the draught character (it is a low rumble, 82% below 150 Hz, and may barely register on phone speakers) and on the caw.

**Wiring for the upload step (current placeholders):**
- Draught: `src/shared/HiddenWalls.luau:148` (`draught()`, Key "Wind", Volume 0.12, Reach 16), used at `:200`, `:245`, `:283`; played by `src/server/Services/HiddenWallService.luau:270-285` (looped). `Wind` is `rbxassetid://122450130719273` at `src/shared/PresentationAssets.luau:13`, shared with other beds, so add a new key (for example `HiddenDraught`) and change `Key` in `draught()` only.
- Caw: `src/shared/WitnessBirds.luau:69` (`Kit.Caw.Key = "VesperRaven"`, Pitch 1.12, Peak 0.22), read at `src/client/Controllers/WitnessBirds.client.luau:107`. `VesperRaven` is `rbxassetid://87773898781698` (`PresentationAssets.luau:35`), also the ridge ambience at `SoundscapeController.luau:23`, so add a new key (for example `WitnessCaw`) and point `Kit.Caw.Key` at it; `tools/test_witness_birds.luau:773` hard-codes `VesperRaven` in its fake Assets.
- Thunder: `src/shared/TwinsPresentationData.luau:47-50`, `Data.Sfx.Lightning.Impact`; no thunderclap exists (comment at `:43`). Add a layer, for example Key `TwinsThunder`, Anchor Impact, Onset 0, Rolloff 130, and set its Volume at wiring time. `GithubThunder` (`PresentationAssets.luau:98`, `rbxassetid://91094113748034`) is a texture key, not audio.

### S-01 draught retry (the one allowed, 4 Dec 2026)

Reason: the agy re-audit passed the first loop's integrity but failed its character (80.8% of energy under 150 Hz, 0.02% at 2 to 8 kHz, so cold room tone, and a 30 ms dip near 3.1 s).

- **Counter:** before the retry 11,007 of 40,000, overage 0 USD; after 11,027, overage 0 USD (20 credits). Combined S-01 total 62 of the 40,000. One generation, no add-ons.
- **Take:** `sfx/s01_draught_loop_v2.mp3`, 6.0 s, loop on, `prompt_influence` 0.5, -25.9 LUFS, peak -16.2. Prompt: "A thin cold draught whistling and hissing through a narrow crack in old stone, breathy airflow with soft whistle and hiss in the mids and highs, very little low rumble, steady with no gusts, loopable. No voices, no music."
- **Result:** the model gave one steady whistle, not hiss. 99.8% of its energy is a single line near 1.7 kHz (33 to 42 dB above the surrounding band, wandering about 120 Hz), with 0.16% at 2 to 8 kHz. There is no breathy high band.
- **Layering (script `normalised/normalise_s01_draught_v2.py`, env `NEW_DB`, `GUST`):** both takes levelled and crossfaded to 3.0 s, mixed, -28 LUFS, gapless OGG from floats.
  - agy audit of the mix with the whistle at -4 dB (the first variant): REJECT. Loudness, clipping, seam (join step 0.0007, no dropout) and artefacts were fine, but the 1.7 kHz line reads as a whine; the envelope was too flat (5th to 95th percentile 2.7 dB); only 0.06% sat above 2 kHz. Its fix was a wide 18 to 22 dB cut of the line and 4 to 6 dB of restored swell.
  - Current `normalised/sfx/s01_draught_loop_v2_xf.ogg` (whistle at -18 dB, half the gust levelling kept; self-checked, not re-audited): 3.00 s, -28.0 LUFS, peak -12.8; 80% below 150 Hz, 11% at 500 to 2000 Hz, 0.02% above 2 kHz; 100 ms envelope span 6.3 dB; 10 ms minimum -40.9 vs median -30.4; ends -29.6 and -33.6 dB; no dip near 2.9 to 3.1 s that exceeds the earlier one.
- **Verdict:** the character problem is not fixed. At -18 dB the whistle is a faint accent and the bed is the same dark rumble as the first loop; louder, it is a whine. Neither take supplies breathy air above 2 kHz. Options for the coordinator and creator: accept the rumble bed (it fits the crypt but will barely play on phones), have the creator approve a third generation, or add a procedural filtered-noise hiss in Blender or DSP (our own material, no credits). Ear check owed whichever is chosen.
- Slot 2 claimed for the audit and released.

### S-01 draught v3: procedural air layer (4 Dec 2026, orchestrator option 3)

- **No ElevenLabs credits, no third generation; the counter is unchanged at 11,027 of 40,000, overage 0 USD.** The whistle take (`s01_draught_loop_v2.*`) is dropped.
- **Air layer is procedural:** generated by our own script, `audio/normalised/normalise_s01_draught_v3.py`, with no third-party content. Random-phase spectrum, inverse FFT of exactly N samples (wraps exactly), band 800 Hz to 7 kHz peaking near 2.5 kHz, a different seed per channel, laid over the first ElevenLabs rumble bed (`normalised/sfx/s01_draught_loop_xf.ogg`).
- **File:** `audio/normalised/sfx/s01_draught_loop_v3_xf.ogg`, 3.20 s stereo, -28.0 LUFS, peak -15.0 dBFS. Per channel 2 to 8 kHz holds 12 to 13%, 500 to 2000 Hz about 11%, under 150 Hz about 69%. Seam: last vs first 50 ms -28.9 vs -28.4 dB; wrap step 0.0115 against a 99th-percentile step of 0.0149. 100 ms envelope span 5.9 dB.
- **agy audit of the first v3 build (hiss at 10% by mono measure, hiss-only drift): REJECT on character only.** Loudness, clipping, seam, dropouts and artefacts passed. It found the hiss too low against the body (per-channel 2 to 8 kHz was 17 to 18%; my mono-mean measure had hidden part of it), the drift invisible (0.4 dB), and the hiss not gusting with the rumble (envelope correlation 0.04). It proposed more hiss (30 to 35% share), which conflicts with the 5 to 15% brief, so I kept the brief.
- **Final build (self-checked, not re-audited):** share measured per channel at 13%, and one shared gust (about +-1.5 dB, integer cycles) over bed and hiss together so they move as one. Ear check on whether it reads as air through a crack, not noise, is still owed.

### Draught v4: DSP fix pass (4 Dec 2026)

- **Procedural layer, no third-party content, ElevenLabs counter unchanged (11,027 of 40,000, overage 0 USD).** `audio/normalised/normalise_s01_draught_v4.py` (v3 kept) writes `audio/normalised/sfx/s01_draught_loop_v4_xf.ogg`, 3.20 s stereo, gapless OGG.
- **Changes (all circular in N, seam stays clean):** hiss raised so the mono sum (L+R)/2 holds 15.4% in 2 to 8 kHz (v3: 6.8%), 80% shared between channels; hiss gain follows the bed's own 200 ms envelope (r 0.82 own check); bed rings notched (1141 Hz, 775 Hz, 501 Hz); hiss edge now a raised-cosine roll-off from 5.5 to 9 kHz instead of a 7 kHz wall.
- **Numbers (own check):** -28.1 LUFS, peak -15.8 dBFS, last/first 50 ms -28.9/-28.6 dB, wrap step 0.0139 vs p99 step 0.0180, 0 dropouts, 100 ms span 4.1 dB. Ring prominence over local median 1141/775/501 Hz: 9.5/10.8/5.9 dB in the bed, now 1.5/4.8/2.3 dB.
- **agy audit (slot 2, claimed and released): PASS on all five checks.** Mono 2 to 8 kHz 15.5%, no cliff at 7 kHz (a steep knee near 7.5 to 8 kHz is worth a listen), ring prominence 4.6/5.1/-1.3 dB by its own method, envelope coupling r 0.60 by its own band split, no voices or music. Fit: cold wind bed for dark fantasy. Ear check still owed.

### Ossuary bells (4 Dec 2026, win-134; creator: both bells ring, sounds from ElevenLabs, agy-worker reviews)

- **Counter (`account_get_usage`, Starter):** before the first take 11,027 of 40,000, after the two first takes 11,061, after the mourning bell retake 11,078. Overage 0 USD throughout. Each run was priced with `estimate_only` first and made one generation (`eleven_text_to_sound_v3`). No add-ons.
- **Great bell, `sfx/ossuary_great_bell.mp3` (one take): PASS (agy-worker audit, its own measurement).**
  - One strike at 0.555 s. Strike tone 106 Hz, inharmonic partials at 143, 283 (strongest), 520, 729 and 901 Hz. Nothing above 2 kHz.
  - Smooth tail: -43 dB at 8 s, -60 dB at 13 s. No clipping; raw peak -8.2 dBFS.
  - Written to `normalised/sfx/ossuary_great_bell.ogg`: trimmed to 10 ms before the strike, mono, -18.4 LUFS, true peak -1.19 dBFS, 14.46 s.
  - Its 13 s tail overlaps the next strike (every 1.7 s while swinging), so a swinging bell drones, as a real one does.
- **Mourning bell, first take `sfx/ossuary_mourning_bell.mp3`: REJECT.** Two hits (0.13 and 0.24 s), and 97% of the energy at 4 to 8 kHz: a bright ting.
- **Retake `sfx/ossuary_mourning_bell_v2.mp3` (17 credits): REJECT (agy audit, exit 0).**
  - Problems: a rattle double hit; 99.9% of the energy above 2 kHz (strongest 5.8 kHz); -40 dB already at 0.96 s.
  - ElevenLabs renders "bell" bright whatever the prompt says, so no third generation.
- **Final mourning bell: derived from the passed great bell take**, `normalised/derive_mourning_bell.py` (our own processing, no new generation).
  - Processing: raised 1.45x by resampling, low-pass at 1.8 kHz, 3.2 s kept with an extra exponential decay (tau 0.62 s from the strike), mono at -18 LUFS.
  - Output: `normalised/sfx/ossuary_mourning_bell.ogg`.
- **Mourning bell audit (agy-worker; agy itself timed out, so the worker measured):**
  - One strike at 0.014 s; strongest partial 411 Hz, ratio 1.452 to the great bell's 283 Hz.
  - 92.5% of the energy below 900 Hz, none above 2 kHz.
  - -40 dB at 2.0 s; true peak -3.2 dBFS; -18.0 LUFS.
  - Flagged: an 8 dB bloom in the 300 to 600 Hz band at 0.26 s. After its suggested fix (decay from the strike), 6.6 dB at 0.2 s, and a 0.55 dB largest tail step (2.25 s to -40 dB).
  - Accepted: the bloom is the great bell's own hum bloom, which passed. Same metal, smaller voice.
- **Owed:**
  - ear check of both;
  - upload both OGGs and add the keys `OssuaryGreatBell` and `OssuaryMourningBell` to `PresentationAssets.Audio` (the keys `src/client/Controllers/Bells.client.luau` plays from each bell's SoundKey);
  - Play check.
- **Great bell review and v2 (codex-worker):** the original take's strike swells in over about 0.5 s, and its true peak ran 2 to 5 dB hotter than the other strikes. `normalised/sfx/ossuary_great_bell_v2.ogg`: -18.5 LUFS, -3.1 dBTP, otherwise unchanged; it is the fallback. Review: `normalised/sfx/ossuary_bells_review.md`.
- **Great bell regenerated (orchestrator decision: regenerate for a hard, immediate strike):**
  - **Counter:** 11,078 of 40,000 before, 11,129 after; overage 0 USD. Priced with `estimate_only` first (3 takes, inside the included characters), then one run of 3 generations, 17 credits each (`eleven_text_to_sound_v3`, prompt influence 0.3).
  - **Prompt:** "Large cast bronze temple bell struck once by a heavy wooden mallet: one hard, immediate strike at the very start, no swell or fade-in, deep hum fundamental near 60 to 100 Hz, long slow shimmering ring decaying over about 13 seconds to silence. Dry, mono, no reverb tail, no other sounds."
  - **Raw takes:** `sfx/ossuary_great_bell_v3a.mp3`, `_v3b.mp3`, `_v3c.mp3` (13.0 s each).
  - **Processing (own check):** trimmed to 10 ms before the strike with a 5 ms fade-in; no time-stretch or EQ. Normalised to -18.5 LUFS with a peak limiter, true peak -3.4 dBFS, mono Vorbis q5: `normalised/sfx/ossuary_great_bell_v3a.ogg`, `_v3b.ogg`, `_v3c.ogg`.

| Take | Onset to peak, raw (processed) | Lowest strong partial | Spectral centroid | -40 dB after strike | Second strikes |
|---|---|---|---|---|---|
| Original | 486 ms | about 105 Hz | n/a | 11.3 s | none |
| v3a | 56 ms (200 ms once limited) | 301 Hz | 632 Hz | 6.7 s | none |
| **v3b** | **26 ms (17 ms)** | **180 Hz** | **341 Hz** | **6.7 s** | **none** |
| v3c | 56 ms (34 ms) | 281 Hz | 483 Hz | 4.7 s | faint re-rises at 5.1 and 7.7 s (35 to 47 dB down) |

  - **Pick: v3b.** It has the cleanest attack and the deepest tone of the three, with no second strike. Trade-off: it is higher (180 Hz against 105 Hz) and its ring is shorter (-40 dB at 6.7 s against 11.3 s) than the original. If an ear check prefers the original's depth over the strike, v2 is kept untouched. The mourning bell is derived from the original take and is unchanged.
  - **Still owed:** the ear check of v3b against v2; upload of the chosen file.

## Wave 5: the prologue, read by Lin (7 Dec 2026, opening-voice chat)

- **Counter (`account_get_usage`, Starter):** 11,129 of 40,000 before, 11,759 after; overage 0 USD. The longest clip was priced with `estimate_only` first (123 credits, the upper bound per clip); then each clip was generated once (`eleven_v4`, Simone, Lin's voice), with no retakes and no add-ons.
- **Cost:** listed prices 68 + 108 + 123 + 105 = 404, billed as listed. The counter rose 630 because wave 6 (the SFX chat, 226) ran in the same minutes; see its cost line.
- **Files:** raw takes `audio/voice_opening/opening_1..4.mp3` (one clip per prologue card); normalised with Lin's group gain (+7.3 dB) and a -2.0 dBFS limiter to `audio/normalised/voice_opening/`, rows in `audio/normalised/manifest_opening.csv`, script `audio/normalised/normalise_opening.py`.
- **Upload (8 Dec):** all four normalised clips are Audio assets, Approved, ids in `assets/OPENING_VO_UPLOADED.json` and wired as `Voice_Opening_1..4` in `PresentationAssets.Audio`.
- **Record:** script, line table, timing, upload and still-owed items are in `outputs/research/opening-voice/OPENING_VO.md`.

## Wave 6: SFX auditions (7–8 Dec 2026, ElevenLabs SFX chat)

- **Counter (`account_get_usage`, Starter):** 11,533 of 40,000 before, 11,759 after; overage 0 USD. Priced with `estimate_only` first (687 for the set), then each take generated once (`eleven_text_to_sound_v3`), with no retakes and no add-ons.
- **Cost:** 226 credits for 27 takes of 10 sounds, exactly the listed prices. This is wave 5's 226 gap: wave 5's 11,129 plus its listed 404 is this wave's before-reading, 11,533. Both waves billed their listed prices.
- **Files:** `outputs/research/sfx-auditions-2026-12/`: raw takes in `raw/`; processed one-shots, footstep sheets and wind loops in `auditions/`, with `manifest.csv`, `metrics.json` and a listening page; the script in `scripts/`.
- **Record:** prompts, loudness, seams, rolloff, playback limits, provisional picks and the import path are in `outputs/research/sfx-auditions-2026-12/SFX_AUDITIONS.md`.
- **Uploaded (8 Dec, on the creator's yes):** 5 of the picks (`Deathblow`, `TelegraphDeflect`, `StepsStone`, `StepsSnow`, `StormHeightWind`). Ids are in `assets/SFX_AUDITIONS_UPLOADED.json`; all five were Approved at the 01:47 readback. Uploading spends no ElevenLabs credits.
- **Owed:**
  - the ear ranking (agy-worker, after 22:00 on 8 Dec), then up to 6 more uploads;
  - the `PresentationAssets.Audio` keys;
  - the wiring (Combat Systems' timing answers are in SFX_AUDITIONS.md section 7);
  - the `assets/CREDITS.md` line;
  - the Studio checks.

## Wave 7: canon re-voices C9 and C2/C4 (8 Dec 2026, opening-voice chat, creator-approved)

- **Counter (`account_get_usage`, Starter):** 11,759 of 40,000 before, 12,199 after; overage 0 USD. Each line was priced with `estimate_only` first, then generated once on `eleven_v4`, plain text, in the speaker's existing voice.
- **Cost:** listed prices 48 (Lin, C9 greeting) + 392 (Hermit, C2/C4 weakness line) = 440, billed as listed.
- **Files:** raw takes in `audio/voice_revoice/`; normalised with each speaker's group gain (Lin +7.3 dB, Hermit +5.1 dB) and a -2.0 dBFS limiter to `audio/normalised/voice_revoice/`; rows in `manifest_revoice.csv`; script `normalise_revoice.py`.
- **Upload (8 Dec):** ids in `assets/CANON_REVOICE_UPLOADED.json`. Canon-world swaps them into `Voice_Lin_Greeting` and `Voice_Hermit_Weakness`.
- **Record:** `outputs/research/opening-voice/OPENING_VO.md` section 9.

## Wave 8: Skarn sound auditions (8 Dec 2026, ElevenLabs SFX chat, orchestrator item)

- **Counter (`account_get_usage`, Starter):** 12,199 of 40,000 before, 12,352 after; overage 0 USD. The `estimate_only` call quoted 461, but each take billed at the usual per-second rate.
- **Cost:** 153 credits for 14 takes of 5 sounds (wing whump, bolt crack and roll, ring hiss, roar, storm bed), each generated once on `eleven_text_to_sound_v3`.
- **Files:** raw takes `outputs/research/sfx-auditions-2026-12/raw/skarn_*.mp3`; processed files and a listening page in `auditions/skarn/`; `process_auditions.py --set skarn`.
- **Follow-up (same night, orchestrator cap 200):** 12,352 to 12,427, 75 credits: 2 steady-bed takes (33 each) and 3 wing-push takes (3 each). The Skarn set now totals 228.
- **Record:** prompts, measurements, provisional picks and proposed settings are in `SFX_AUDITIONS.md` section 12 and 12.1. Nothing is uploaded; the picks wait for the ear ranking, and the wiring goes through the Wyrm chat and Combat Systems.
