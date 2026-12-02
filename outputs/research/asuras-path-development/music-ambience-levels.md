# Music and Ambience Volume Audit

Date: 2 December 2026
Scope: Read-only audit of every music and ambience sound in `C:\Users\disha\AsurasPath`, local loudness check status, computed mix levels, and concrete volume recommendations.

Note on scope and verification:
- Roblox Studio was not opened or queried (another session is using it). Any `Sound` or `SoundGroup` placed only inside the saved Studio place (`SoundService.BossMusic_<bossId>`, a Studio-only lobby track, or extra `SoundService.AsuraAudio` overrides) is **unverified**.
- `ffmpeg` is not installed on this machine, so no local audio files were measured in this pass (details in Section 2).

---

## 1. Inventory of Music and Ambience Sounds

### 1.1 SoundGroups and voice ducking (`SpatialAudio.luau`)

`src/client/Controllers/SpatialAudio.luau:21-31` creates four `SoundGroup` instances directly under `SoundService` (reusing any pre-existing group with the same name), each starting at `Volume = 1`:

> `group.Name, group.Volume, group.Parent = name, 1, SoundService` (`src/client/Controllers/SpatialAudio.luau:25`)

| SoundGroup | Created at | Initial Volume | What uses it |
|---|---|---|---|
| `Dialogue` | `src/client/Controllers/SpatialAudio.luau:28` | `1.0` | Any key starting with `Voice_` or `Bark_` (`:97, 113`) |
| `Effects` | `src/client/Controllers/SpatialAudio.luau:29` | `1.0` | Default for every other `Audio.play` / `Audio.at` call unless reassigned (`:113`) |
| `Music` | `src/client/Controllers/SpatialAudio.luau:30` | `1.0` | Assigned via `Audio.group(s, "Music")` (`:147-148`) |
| `Ambience` | `src/client/Controllers/SpatialAudio.luau:31` | `1.0` | Assigned via `Audio.group(s, "Ambience")` (`:147-148`) |

No `Master` or `Ui` `SoundGroup` exists in `src/`. UI sounds (`src/client/Controllers/HudKit.luau:148-156`) call `SoundService:PlayLocalSound(sound)` with no `SoundGroup`.

Voice ducking (`src/client/Controllers/SpatialAudio.luau:33-44`) lowers `Music` and `Ambience` by 5 dB whenever any `Dialogue` sound plays:

> `local DUCK = 10 ^ (-5 / 20)` (`src/client/Controllers/SpatialAudio.luau:33`) — linear multiplier `0.5623`
> `local fade = TweenInfo.new(if down then 0.25 else 0.8)` (`src/client/Controllers/SpatialAudio.luau:40`)
> `TweenService:Create(group, fade, { Volume = if down then DUCK else 1 }):Play()` (`src/client/Controllers/SpatialAudio.luau:42`)

Important implementation detail: line 42 tweens back to hardcoded `1` when speech ends, and ducks to absolute `0.5623` rather than multiplying a stored base volume. If a group's starting `Volume` is lowered below `1` without updating line 42, the first dialogue line will reset that group back to `1.0` when it finishes.

### 1.2 Music tracks

| Cue / Name | Created at (`path:line`) | Asset ID | Volume | SoundGroup | Fades / Ducking | When it plays |
|---|---|---|---|---|---|---|
| `ThemeDay` | `src/client/Controllers/SoundscapeController.luau:49, 128-129, 182-184` | `rbxassetid://106605846831693` (`PresentationAssets.luau:53`) | `0.20` (`MUSIC_GAIN`) | `Music` | Instant start; 0.7 s fade-out (`:58`); ducked -5 dB by voice | 2D loop in the 5 overworld regions (`Forest`, `GoldenRavine`, `AridBasin`, `Snowfields`, `MountainAscent`) by day when `ridgeWeight <= 0.3` and `AsuraBossMusic == nil` |
| `ThemeNight` | `src/client/Controllers/SoundscapeController.luau:49, 128-129, 182-184` | `rbxassetid://115707864004169` (`PresentationAssets.luau:54`) | `0.20` (`MUSIC_GAIN`) | `Music` | Instant start; 0.7 s fade-out (`:58`); ducked -5 dB by voice | 2D loop in the 5 overworld regions at night (`rates.Lanterns > 0.5`, `:120-123`) when `ridgeWeight <= 0.3` and `AsuraBossMusic == nil` |
| `ThemeVesperhold` | `src/client/Controllers/SoundscapeController.luau:49, 128-129, 182-184` | `rbxassetid://116441703915606` (`PresentationAssets.luau:55`) | `0.20` (`MUSIC_GAIN`) | `Music` | Instant start; 0.7 s fade-out (`:58`); ducked -5 dB by voice | 2D loop on Vesperhold ridge (`Snowfields`, `ridgeWeight > 0.3`) when `AsuraBossMusic == nil` |
| `BossDrone` | `src/client/Controllers/BossMusic.luau:24, 26, 29` (called from `InterfaceController.luau:1267, 1273`) | `rbxassetid://123393717022210` (`PresentationAssets.luau:13`) | `0.28` | `Music` | Instant start; instant stop (`BossMusic.luau:12`); ducked -5 dB by voice; `PlaybackSpeed = 1 + (intensity - 1) * 0.12` | 2D loop during any boss fight (`BossIntro`, `FogGateSealed`, `BossPhase`, `BossEnrage`) when no `SoundService.BossMusic_<bossId>` exists. Stops on death, boss defeat, reset, or leaving (`InterfaceController.luau:1207, 1305, 1314, 1509`) |
| `BossMusic_<bossId>` (optional override) | `src/client/Controllers/BossMusic.luau:19-22, 26` | **Unverified** (none in `src/` or `default.project.json`) | **Unverified** (clones Studio `Sound`) | `Music` | Instant start; instant stop (`:12`); ducked -5 dB by voice; pitch rises with phase | Replaces `BossDrone` if a `Sound` named `BossMusic_<bossId>` exists under `SoundService` in Studio |
| Lobby / `Sanctuary` music | Not present in `src/` (`SoundscapeController.luau:47` comment says "the lobby keeps its own"; `:182` sets `theme = nil` outside overworld) | **Unverified** (none in `src/` or `default.project.json`) | **Unverified** | **Unverified** | **Unverified** | None wired in code; only `Wind` (`0.12`) and `ForgeInterior` (`0.30`) play in `Sanctuary` from `src/` |
| `Discovery` (musical stinger) | `src/client/Controllers/InterfaceController.luau:833` | `rbxassetid://115536619279909` (`PresentationAssets.luau:56`) | `0.55` | `Effects` (not `Music`) | No fade; **not ducked by voice**; random pitch `0.95..1.05` (`SpatialAudio.luau:115`) | 2D one-shot whenever a new place is added to `AsuraDiscoveries` |

### 1.3 Primary 2D ambience beds (mutually exclusive)

`src/client/Controllers/SoundscapeController.luau:166-176` runs one active primary 2D bed (`self.Ambient`). Switching beds fades out the old one over 0.7 s (`:58`) and starts the new one immediately. All are in `Ambience` (`:172`) and duck -5 dB for voice.

| Cue | Created at (`path:line`) | Asset ID | Volume | SoundGroup | Fades / Ducking | When it plays |
|---|---|---|---|---|---|---|
| `Wind` | `src/client/Controllers/SoundscapeController.luau:62-65, 166-176` | `rbxassetid://122450130719273` (`PresentationAssets.luau:13`) | `0.12` (`Sanctuary`), `0.22` (other non-overworld), or `0.186..0.294` in overworld via `Wind.ambience` (clamped `0.10..0.35`, `Wind.luau:33`) | `Ambience` | Instant start; volume updates every 0.15 s (`:174-175`); 0.7 s fade-out; ducked -5 dB | `Sanctuary`, `DesecratedMonastery`, `AshColosseum`, `Forest` outside basin, `GoldenRavine`, `AridBasin`, and fallback if another ambient key is empty. Overworld values (`Wind.Prevailing.Speed = 9`, `EnvironmentProfiles.luau:205-209`): Clear `0.208`, Overcast `0.219`, Rain `0.262`, Dust `0.294` |
| `BasinBirdsInsects` | `src/client/Controllers/SoundscapeController.luau:166, 168, 171-172` | `rbxassetid://88022528365588` (`PresentationAssets.luau:41`) | `0.30` | `Ambience` | Instant start; 0.7 s fade-out; ducked -5 dB | Inside sculpted Bellwood basin (`atBasin`, `Forest`) |
| `VesperWindSpires` | `src/client/Controllers/SoundscapeController.luau:166, 168, 171-172` | `rbxassetid://74361622397313` (`PresentationAssets.luau:25`) | `0.30` | `Ambience` | Instant start; 0.7 s fade-out; ducked -5 dB | Vesperhold ridge (`Snowfields`, `ridgeWeight > 0.3`) |
| `FrostmereBlizzard` | `src/client/Controllers/SoundscapeController.luau:46, 166, 168, 171-172` | `rbxassetid://92117244492279` (`PresentationAssets.luau:44`) | `0.30` | `Ambience` | Instant start; 0.7 s fade-out; ducked -5 dB | `Snowfields` when `ridgeWeight <= 0.3` |
| `AshenStairWind` | `src/client/Controllers/SoundscapeController.luau:46, 166, 168, 171-172` | `rbxassetid://131006012808636` (`PresentationAssets.luau:48`) | `0.30` | `Ambience` | Instant start; 0.7 s fade-out; ducked -5 dB | `MountainAscent` |

### 1.4 Layered 2D ambience beds (stack on top of primary bed and music)

All created via `setLoop` (`src/client/Controllers/SoundscapeController.luau:67-86`), placed in `Ambience` (`:77`), instant start, 0.7 s fade-out (`:58`), ducked -5 dB by voice.

| Cue | Created at (`path:line`) | Asset ID | Volume | SoundGroup | When it plays |
|---|---|---|---|---|---|
| `ForestDay` | `src/client/Controllers/SoundscapeController.luau:179` | `rbxassetid://105210588065430` (`PresentationAssets.luau:50`) | `0.22` | `Ambience` | `Forest`, outside basin, daytime (`not dark`) — stacks on `Wind` + `ThemeDay` |
| `ForestNight` | `src/client/Controllers/SoundscapeController.luau:180` | `rbxassetid://121210729145538` (`PresentationAssets.luau:51`) | `0.32` | `Ambience` | `Forest`, outside basin, night (`dark`) — stacks on `Wind` + `ThemeNight` |
| `SnowNight` | `src/client/Controllers/SoundscapeController.luau:181` | `rbxassetid://73935634830381` (`PresentationAssets.luau:52`) | `0.30` | `Ambience` | `Snowfields`, `ridgeWeight <= 0.3`, night — stacks on `FrostmereBlizzard` + `ThemeNight` |
| `VesperRain` | `src/client/Controllers/SoundscapeController.luau:185` | `rbxassetid://103863806061212` (`PresentationAssets.luau:31`) | `0.28` | `Ambience` | `ridgeWeight > 0` and `AsuraWeather == "Rain"` (note: `Snowfields` climate has no Rain, `EnvironmentProfiles.luau:218`, so only border blends or forced weather trigger this) |
| `VesperChoir` | `src/client/Controllers/SoundscapeController.luau:186` | `rbxassetid://106668797426143` (`PresentationAssets.luau:32`) | `0.16` | `Ambience` | Inside Vesperhold keep (`insideKeep` and `ridgeWeight > 0`) — stacks on `VesperWindSpires` + `ThemeVesperhold` |

### 1.5 Positional 3D ambience loops (forge, water, fire, chimes, surf)

All `SoundscapeController` loops below use `InverseTapered` rolloff (`SpatialAudio.luau:114`), are assigned to `Ambience`, start instantly, and duck -5 dB by voice. In `"Ravine"` and `"Cloister"` zones, `SpatialAudio.luau:117-124` also attaches a `ReverbSoundEffect` (`WetLevel = -17`) and `EqualizerSoundEffect` (`LowGain = +1.5`, `MidGain = -1`, `HighGain = -3`). Inside Bellwood cavern (`AsuraCavern == true`), `SoundscapeController.luau:164-165` sets `SoundService.AmbientReverb = Enum.ReverbType.Cave`.

| Cue | Created at (`path:line`) | Asset ID | Volume | SoundGroup | Rolloff (min / max studs) | Fades / Ducking | When it plays |
|---|---|---|---|---|---|---|---|
| `ForgeInterior` | `src/client/Controllers/SoundscapeController.luau:43-44, 70, 190` | `rbxassetid://90506498169567` (`PresentationAssets.luau:67`) | `0.30` | `Ambience` | `8 / 60` | **Instant stop** (`:70` skips 0.7 s fade); ducked -5 dB | Within 60 studs of Gao's forge (`-86, 603, 899`) in `Sanctuary` |
| `VesperTorch` | `src/client/Controllers/SoundscapeController.luau:188` | `rbxassetid://108311378068953` (`PresentationAssets.luau:29`) | `0.34` | `Ambience` | `6 / 45` | 0.7 s fade-out; ducked -5 dB | Nearest Vesperhold brazier within 45 studs when `ridgeWeight > 0` |
| `VesperCryptDrips` | `src/client/Controllers/SoundscapeController.luau:189` | `rbxassetid://131448820002734` (`PresentationAssets.luau:30`) | `0.48` | `Ambience` | `8 / 60` | 0.7 s fade-out; ducked -5 dB | Within 60 studs of Vesperhold crypt (`Snowfields`) |
| `BasinRainTunnel` | `src/client/Controllers/SoundscapeController.luau:191` | `rbxassetid://87105848281281` (`PresentationAssets.luau:40`) | `0.40` | `Ambience` | `10 / 70` | 0.7 s fade-out; ducked -5 dB | In `Forest` during Rain, within 30 studs of carved Bellwood bore tunnel (`BoreCarved == true`) |
| `BasinLake` | `src/client/Controllers/SoundscapeController.luau:198` | `rbxassetid://102143866785254` (`PresentationAssets.luau:38`) | `0.40` | `Ambience` | `8 / 82` | 0.7 s fade-out; ducked -5 dB | Inside Bellwood basin within 82 studs of shoreline |
| `BasinRibbons` | `src/client/Controllers/SoundscapeController.luau:199` | `rbxassetid://111650986154482` (`PresentationAssets.luau:37`) | `0.26` | `Ambience` | `5 / 38` | 0.7 s fade-out; ducked -5 dB | Inside Bellwood basin within 38 studs of gate ribbons |
| `BasinChimes` | `src/client/Controllers/SoundscapeController.luau:202` | `rbxassetid://100008474423569` (`PresentationAssets.luau:43`) | `0.23` | `Ambience` | `5 / 45` | 0.7 s fade-out; ducked -5 dB | Inside Bellwood basin within 45 studs of temple chimes |
| `AmberfallRoar` | `src/client/Controllers/SoundscapeController.luau:203` | `rbxassetid://112448285053190` (`PresentationAssets.luau:46`) | `0.25` | `Ambience` | `30 / 250` | 0.7 s fade-out; ducked -5 dB | In `GoldenRavine` within 250 studs of `G3_Crossing` (`Y - 50`) |
| `SaltreachSurf` | `src/client/Controllers/SoundscapeController.luau:214` | `rbxassetid://101880220175941` (`PresentationAssets.luau:47`) | `0.36` | `Ambience` | `20 / 200` | 0.7 s fade-out; ducked -5 dB | In `AridBasin` within 200 studs of ocean edge |
| `Water` | `src/client/Controllers/SoundscapeController.luau:270-271` | `rbxassetid://113213311649809` (`PresentationAssets.luau:13`) | `0.30` | `Ambience` | `7 / 120` (default) | 0.7 s fade-out; ducked -5 dB | In `DesecratedMonastery` when `-1080 < Z < -940`, at `(55, 1, -1015)` |

### 1.6 Ungrouped ambience loops outside `SpatialAudio` (NOT ducked by voice)

Three continuous ambience loops bypass `SpatialAudio` and leave `Sound.SoundGroup = nil`:

| Sound name | Created at (`path:line`) | Asset ID | Volume | SoundGroup | Rolloff | Fades / Ducking | When it plays |
|---|---|---|---|---|---|---|---|
| `WaterfallRoar` (uses `BasinWaterfall`) | `src/server/Services/LandmarkWorld.luau:373-379` (configured at `src/shared/LandmarkLayout.luau:317`) | `rbxassetid://97819091093033` (`PresentationAssets.luau:39`) | `0.70` | **None (`nil`)** | 3D `InverseTapered`, `60 / 300` studs | No fade; **not ducked by voice** | Permanent server-created loop at `AmberfallMonastery` waterfall foot (`GoldenRavine`), heard up to 300 studs |
| Shen storm `Howl` (uses `AshenStairWind`, fallback `Wind`) | `src/client/Controllers/ShenLakeController.luau:32-34, 247-252, 270` | `rbxassetid://131006012808636` (`PresentationAssets.luau:48`) | **`2.40`** (faded up from `0`) | **None (`nil`)** | 3D `InverseTapered`, `60 / 1300` studs | Sine fade-in over remaining summon time (min 0.5 s); 3 s fade-out on `Fight`; `PlaybackSpeed = 0.78`; **not ducked by voice** | Bellwood lake vortex during Grandmaster Shen `Summoning` and `Stilled` states |
| Shen storm `Gust` (uses `Wind`) | `src/client/Controllers/ShenLakeController.luau:32-34, 253-258, 123, 271` | `rbxassetid://122450130719273` (`PresentationAssets.luau:13`) | **`1.60`** (faded up from `0`) | **None (`nil`)** | 2D (`SoundService`) | Sine fade-in over summon time; 5 s fade-out on `Stilled`, 2 s on `Fight`; `PlaybackSpeed = 0.70`; **not ducked by voice** | Whole Bellwood basin (within 1500 studs of vortex) during Shen `Summoning` |

*(Note: `ShenLakeController.luau:175` also fires a 3-layer one-shot `Crack` event in `SoundService` with no `SoundGroup` at Volumes `3.0`, `2.6`, and `2.2` using `FrostmereIceCrack`, `SunBoom`, and `ShenLandImpact`. That is a scripted cinematic SFX rather than an ambience bed, but its raw volumes are well above `1.0`.)*

### 1.7 Periodic ambient one-shots (currently in `Effects`, NOT `Ambience`)

All seven cues below are spawned via `Audio.at(...)` without calling `Audio.group(sound, "Ambience")`, so `SpatialAudio.luau:113` places them in **`Effects`**. None are ducked by dialogue, and all get random pitch `0.95..1.05` (`SpatialAudio.luau:115`).

| Cue | Created at (`path:line`) | Effective Asset ID | Volume | SoundGroup | Rolloff (min / max) | Cadence & where |
|---|---|---|---|---|---|---|
| `VesperBellGreat` | `src/client/Controllers/SoundscapeController.luau:17, 252` | `rbxassetid://128702221998510` (`PresentationAssets.luau:23`) | `0.45` | `Effects` | `85 / 710` | Every 41–50 s when `ridgeWeight > 0` (`Snowfields`) |
| `VesperBellDistant` | `src/client/Controllers/SoundscapeController.luau:18, 252` | `rbxassetid://92658341982807` (`PresentationAssets.luau:24`) | `0.30` | `Effects` | `120 / 900` | Every 60–69 s when `ridgeWeight <= 0.3` (`Snowfields`) |
| `VesperTimber` | `src/client/Controllers/SoundscapeController.luau:19, 252` | `rbxassetid://9120839010` (`default.project.json:1291-1294`; **not in `PresentationAssets.luau`**) | `0.32` | `Effects` | `14 / 115` | Every 19–28 s when `ridgeWeight > 0` (`Snowfields`) |
| `VesperRaven` | `src/client/Controllers/SoundscapeController.luau:20, 252` | `rbxassetid://9118066014` (`default.project.json:1287-1290` overrides `PresentationAssets.luau:35` `87773898781698`) | `0.31` | `Effects` | `14 / 205` | Every 29–38 s when `ridgeWeight > 0` (`Snowfields`) |
| `VesperChain` | `src/client/Controllers/SoundscapeController.luau:21, 252` | `rbxassetid://88467400282494` (`PresentationAssets.luau:28`) | `0.35` | `Effects` | `14 / 90` | Every 31–40 s when `ridgeWeight > 0` (`Snowfields`) |
| `FrostmereIceCrack` | `src/client/Controllers/SoundscapeController.luau:216-217` | `rbxassetid://83676906288166` (`PresentationAssets.luau:45`) | `0.40` | `Effects` | `20 / 200` | Every 28–43 s within 200 studs of `S4_LakeMargin` (`Snowfields`) |
| `Bell` | `src/client/Controllers/SoundscapeController.luau:265` | `rbxassetid://123385330740698` (`PresentationAssets.luau:13`) | `0.45` | `Effects` | `7 / 120` (default) | Every 18–32 s in `DesecratedMonastery` at `(-62, 18, -820)` |

### 1.8 Other files checked (negative or non-ambience findings)

- **`src/client/Controllers/OverworldAmbience.luau`**: Visual ambience only (pollen, leaves, fireflies, snow glitter, wisps, spores, lantern lights, Qi aura). Creates **zero `Sound` instances**.
- **`src/client/Controllers/BlazingSunShow.luau`** and **`src/client/Controllers/SkillAudio.luau`**: `BlazingSunShow.luau:64, 109, 162` plays spell SFX through `SkillAudio.luau`. `SkillAudio.luau:16-18, 46` plays one-shot cues `SunTension` (`0.8`), `SunBoom` (`1.0`), `SunEmber` (`0.7`), `SunThorn` (`0.8`), `SunCharge` (`0.9`), `SunBlast` (`1.3`), `SunEyes` (`0.8`), `SunGauntlet` (`0.8`), `SunPulse` (`0.9` / `1.08` on final pulse) in `Effects`. Although `CUES` lists `BossDrone` and `Wind` as fallback stand-ins, every `Sun*` slot is populated in `PresentationAssets.luau:16`, so no music or ambience assets play here.
- **`HeartbeatLowHealth`** (`src/client/Controllers/SoundscapeController.luau:45, 93-117`, `rbxassetid://119049957471354`): 2D loop in `Effects` at `Volume = 0.30` (0.45 s fade-in, 0.7 s fade-out) below 30% HP. Included for completeness because it lives in `SoundscapeController.luau`, though it is a combat/survival cue rather than world ambience.
- **`assets/models/*.rbxmx`**: Grepped all 30 `.rbxmx` files under `assets/models/`. Only `assets/models/AsuraGithubMedia.rbxmx:105-248` contains `Sound` instances — 9 combat/SFX templates (`GithubLightImpact`, `GithubHeavyImpact`, `GithubSwordHeavy`, `GithubSwordLight`, `GithubSecret`, `GithubMagic`, `GithubWhooshHeavy`, `GithubWhooshLight`, `GithubMonsterGrowl`), each at `Volume = 0.45`, `Playing = false`. **Zero music or ambience `Sound` instances exist in any `.rbxmx` model.** (`GithubForestAmbience.wav` exists on disk under `assets/github/superpowers/ready/`, but `assets/GITHUB_SUPERPOWERS.json:114-125` records it as rejected by Roblox moderation and excluded from `AsuraGithubMedia.rbxmx` and `PresentationAssets.luau`.)
- **Uploaded-but-unwired assets in `assets/OVERWORLD_AUDIO_UPLOADED.json`**: Four win-11 region beds (`amberfall_ravine` `129806106031158`, `ashen_stair` `93963168737720`, `frostmere_snow` `89969995114537`, `saltreach_basin_r2` `123518992828989`) and six landmark cues (`BasinGong`, `BasinBoat`, `VesperGateCreak`, `VesperGateSlam`, `VesperStoneDoor`, `VesperGargoyle`) are marked `Approved` in JSON, but none are played anywhere in `src/`.
- **`assets/RD_SLICE_AUDIO_UPLOADED.json`**: Lists 35 Approved R&D slice cues; only `ForgeInterior` (`:70-80`) is an ambience bed (and `HeartbeatLowHealth` `:81-91` is a low-HP loop). The remaining 33 rows are NPC dialogue/barks and combat/anvil one-shots.

---

## 2. Loudness Measurements (LUFS and True Peak)

### 2.1 `ffmpeg` availability check

`ffmpeg` is **not installed** on this machine:
- `ffmpeg -version` (PowerShell): `CommandNotFoundException` (`The term 'ffmpeg' is not recognized`).
- `where.exe ffmpeg`: `INFO: Could not find files for the given pattern(s).`
- `bash -lc "which ffmpeg; command -v ffmpeg"`: no output (not in Git Bash PATH).
- Repo `tools/` search for `ffmpeg*`: none found.

Per the brief ("Do not open audio files any other way. If ffmpeg is missing, say so in BLOCKERS and record the files as unmeasured instead of guessing"), **zero audio files were opened or measured in this pass**.

There are two separate reasons active music and ambience cues lack ffmpeg measurements:
1. **`ffmpeg` is missing**, so the local files that *do* exist in this checkout could not be scanned for integrated LUFS or true peak (dBTP).
2. **Most active music and ambience source files are absent from this Windows checkout.** Only `assets/source/audio/overworld/` (win-11 beds), `assets/source/overworld/upload/audio/` (win-11 OGGs), `assets/github/superpowers/ready/GithubForestAmbience.wav`, and `outputs/research/asuras-path-development/audio/` exist on disk here. The folders `assets/build/phase5_audio/`, `assets/source/audio/landmark_masters/`, `assets/source/audio/vesperhold/`, `assets/source/audio/bellwood/`, `assets/source/audio/regions/`, `assets/source/audio/overworld_win87/`, and `assets/source/audio/overworld_win89/` are not present in this checkout.

### 2.2 Active music and ambience files on disk (unmeasured by ffmpeg)

Where an existing repo text manifest already recorded an earlier reading, it is shown in the last column for reference. None of those earlier logs measured **true peak (dBTP)** — they recorded sample peaks only.

| Cue | Local file path | ffmpeg LUFS | ffmpeg True Peak | Why unmeasured | Prior repo text manifest (not ffmpeg; no true peak) |
|---|---|---|---|---|---|
| `ForgeInterior` | `outputs/research/asuras-path-development/audio/normalised/ambience/forge_interior_loop.mp3` | Unmeasured | Unmeasured | `ffmpeg` not installed | `manifest.csv:36` (`pyloudnorm`): `-28.5 LUFS`, sample peak `-6.7 dBFS` (raw file in `audio/ambience/`: `-30.8 LUFS`, sample peak `-1.3 dBFS`) |
| `ForestDay` | `assets/source/overworld/upload/audio/bellwood_forest_day.ogg` | Unmeasured | Unmeasured | `ffmpeg` not installed | `assets/source/audio/overworld/upload_manifest.json:25-26`: `-25.9 dBFS` RMS (not LUFS), sample peak `-11.7 dBFS` |
| `HeartbeatLowHealth` *(survival loop)* | `outputs/research/asuras-path-development/audio/normalised/sfx/heartbeat_low_health_loop.mp3` | Unmeasured | Unmeasured | `ffmpeg` not installed | `manifest.csv:34` (`pyloudnorm`): `-18.4 LUFS`, sample peak `-3.9 dBFS` |

### 2.3 Active music and ambience sounds with NO local source file in this checkout

| Group of cues | Expected path (from manifests or generator) | ffmpeg LUFS / True Peak | Why unmeasured | Known build note (text only) |
|---|---|---|---|---|
| `ThemeDay`, `ThemeNight`, `ThemeVesperhold` | `assets/source/audio/overworld_win87/theme_*.mp3` (`OVERWORLD_AUDIO_UPLOADED.json:335, 347, 359`) | Unmeasured / Unmeasured | Source folder absent from checkout (`ffmpeg` also missing) | ElevenLabs win-87 uploads; no loudness log in repo |
| `ForestNight`, `SnowNight` | `assets/source/audio/overworld_win87/{forest,snow}_night_loop.mp3` (`OVERWORLD_AUDIO_UPLOADED.json:311, 323`) | Unmeasured / Unmeasured | Source folder absent from checkout | ElevenLabs win-87 uploads; no loudness log in repo |
| `Discovery` | `assets/source/audio/overworld_win89/discovery_stinger_a.mp3` (`OVERWORLD_AUDIO_UPLOADED.json:371`) | Unmeasured / Unmeasured | Source folder absent from checkout | ElevenLabs win-89 upload; no loudness log in repo |
| `Wind`, `Water`, `Bell`, `BossDrone` | `assets/build/phase5_audio/{Wind,Water,Bell,BossDrone}.wav` (`tools/assets/build_audio.py:12, 62-78`) | Unmeasured / Unmeasured | Build folder and `manifest.json` absent from checkout | `tools/assets/build_audio.py:38` scales every cue to sample peak `0.707` (`-3.01 dBFS`) |
| `VesperWindSpires`, `VesperRain`, `VesperChoir`, `VesperTorch`, `VesperCryptDrips`, `BasinBirdsInsects`, `BasinLake`, `BasinWaterfall` (`WaterfallRoar`), `BasinRainTunnel`, `BasinRibbons`, `BasinChimes`, `FrostmereBlizzard`, `AmberfallRoar`, `SaltreachSurf`, `AshenStairWind` (15 loops) | `assets/source/audio/landmark_masters/*.wav` (`OVERWORLD_AUDIO_UPLOADED.json:70-301`) | Unmeasured / Unmeasured | `landmark_masters/` absent from checkout | Uploaded 2026-11-22; no loudness log in repo |
| `VesperBellGreat`, `VesperBellDistant`, `VesperChain`, `FrostmereIceCrack` (4 one-shots) | `assets/source/audio/vesperhold/*.mp3`, `assets/source/audio/regions/frostmere_ice_crack.mp3` (`OVERWORLD_AUDIO_UPLOADED.json:50, 60, 100, 271`) | Unmeasured / Unmeasured | Source folders absent from checkout | Uploaded 2026-11-22; no loudness log in repo |
| `VesperRaven` (active override `9118066014`), `VesperTimber` (`9120839010`) | Roblox library IDs in `default.project.json:1287-1294` | Unmeasured / Unmeasured | No local file exists in repo (Roblox asset IDs only) | `default.project.json` overrides `PresentationAssets.Audio.VesperRaven` |
| `BossMusic_<bossId>`, Lobby music (if any in Studio) | Studio `SoundService` only (not in repo) | Unmeasured / Unmeasured | Studio not inspected per rules; no local files in repo | Unverified |

### 2.4 Unwired local ambience files on disk (for completeness)

| Local file | Status in game | ffmpeg LUFS / True Peak | Why unmeasured | Prior repo text manifest (not ffmpeg; no true peak) |
|---|---|---|---|---|
| `outputs/research/asuras-path-development/audio/ambience/mountain_wind_loop.mp3` | Unnormalised, unuploaded, unwired | Unmeasured / Unmeasured | `ffmpeg` not installed | `audio.md:165` (`pyloudnorm`): `-41.3 LUFS`, sample peak `-28.9 dBFS` (very quiet) |
| `outputs/research/asuras-path-development/audio/ambience/aridbasin_saltreach_loop.mp3` | Unnormalised, unuploaded, unwired | Unmeasured / Unmeasured | `ffmpeg` not installed | `audio.md:166` (`pyloudnorm`): `-39.1 LUFS`, sample peak `-27.5 dBFS` (very quiet) |
| `assets/source/overworld/upload/audio/frostmere_snow.ogg` | Uploaded (`89969995114537`), unwired | Unmeasured / Unmeasured | `ffmpeg` not installed | `upload_manifest.json:40-41`: `-26.0 dBFS` RMS, sample peak `-13.4 dBFS` |
| `assets/source/overworld/upload/audio/saltreach_basin_r2.ogg` | Uploaded (`123518992828989`), unwired | Unmeasured / Unmeasured | `ffmpeg` not installed | `upload_manifest.json:55-56`: `-26.0 dBFS` RMS, sample peak `-10.9 dBFS` |
| `assets/source/overworld/upload/audio/amberfall_ravine.ogg` | Uploaded (`129806106031158`), unwired | Unmeasured / Unmeasured | `ffmpeg` not installed | `upload_manifest.json:70-73`: `-26.0 dBFS` RMS, sample peak `-6.4 dBFS` (14 dB RMS swing noted) |
| `assets/source/overworld/upload/audio/ashen_stair.ogg` | Uploaded (`93963168737720`), unwired | Unmeasured / Unmeasured | `ffmpeg` not installed | `upload_manifest.json:85-86`: `-26.0 dBFS` RMS, sample peak `-11.0 dBFS` |
| `assets/github/superpowers/ready/GithubForestAmbience.wav` | Rejected by Roblox moderation, unwired | Unmeasured / Unmeasured | `ffmpeg` not installed | None |

---

## 3. Computed Levels as Heard, Outliers, and Clashing Pairs

### 3.1 Formula and baseline reference

Roblox `Sound.Volume` and `SoundGroup.Volume` are linear amplitude multipliers (`0..10`), so:

$$\text{Gain Offset (dB)} = 20 \times \log_{10}(\text{Sound.Volume} \times \text{SoundGroup.Volume})$$

$$\text{Heard Level (LUFS)} = \text{File Loudness (LUFS)} + 20 \times \log_{10}(\text{Sound.Volume} \times \text{SoundGroup.Volume})$$

For 3D sounds, this value is the **maximum level inside `RollOffMinDistance`**; beyond that distance, `InverseTapered` rolloff lowers it toward silence at `RollOffMaxDistance`.

Today all four groups in `SpatialAudio.luau:25-31` start at `Volume = 1.0` (`+0.0 dB`). While any NPC voice or bark plays, `Music` and `Ambience` duck to `0.5623` (`-5.0 dB`).

**Dialogue anchor (from prior repo manifest `manifest.csv:2-27`, not re-measured by ffmpeg):**
- Normalised NPC speech files average `-20.0 LUFS` (range `-19.2` to `-22.8 LUFS`).
- `Audio.playDialogue` (`SpatialAudio.luau:154`) passes `volume = nil`, which defaults to `0.60` (`-4.4 dB`, `:112`) in `Dialogue` (`1.0`).
- **Expected heard dialogue level: ~`-24.4 LUFS`** (range `-23.6` to `-27.2 LUFS`).

### 3.2 Level table for every active music and ambience sound

| Cue | Type | Sound.Volume | Group (normal / ducked) | Gain offset normal (dB) | Gain offset ducked (dB) | File LUFS | Heard level normal / ducked | Flag |
|---|---|---|---|---|---|---|---|---|
| Shen `Howl` (`AshenStairWind`) | 3D loop | `2.40` | None (`1.0 / 1.0`) | **`+7.6`** | **`+7.6`** | Unmeasured | Unmeasured (likely clips) | **EXTREME OUTLIER (+18.1 dB vs same file in `SoundscapeController`); no duck** |
| Shen `Gust` (`Wind`) | 2D loop | `1.60` | None (`1.0 / 1.0`) | **`+4.1`** | **`+4.1`** | Unmeasured (peak `-3.0 dBFS` per `build_audio.py:38`) | Unmeasured (**peak +1.1 dBFS = clips**) | **EXTREME OUTLIER (+14.7 to +22.5 dB vs `SoundscapeController` `Wind`); clips; no duck** |
| `WaterfallRoar` (`BasinWaterfall`) | 3D loop | `0.70` | None (`1.0 / 1.0`) | **`-3.1`** | **`-3.1`** | Unmeasured | Unmeasured | **OUTLIER (+7.4 dB vs peer beds); ungrouped; no duck** |
| `Discovery` | 2D stinger | `0.55` | `Effects` (`1.0 / 1.0`) | **`-5.2`** | **`-5.2`** | Unmeasured | Unmeasured | **OUTLIER (+8.8 dB vs `Theme*`); wrong group (`Effects`); random pitch wobble; no duck** |
| `VesperCryptDrips` | 3D loop | `0.48` | `Ambience` (`1.0 / 0.562`) | **`-6.4`** | `-11.4` | Unmeasured | Unmeasured | **Loud vs peer 3D beds (+4.1 dB over `0.30`)** |
| `VesperBellGreat` | 3D 1-shot | `0.45` | `Effects` (`1.0 / 1.0`) | `-6.9` | `-6.9` | Unmeasured | Unmeasured | Wrong group (`Effects`); no voice duck |
| `Bell` (Monastery) | 3D 1-shot | `0.45` | `Effects` (`1.0 / 1.0`) | `-6.9` | `-6.9` | Unmeasured (peak `-3.0 dBFS`) | Unmeasured | Wrong group (`Effects`); no voice duck |
| `BasinRainTunnel` | 3D loop | `0.40` | `Ambience` (`1.0 / 0.562`) | `-8.0` | `-13.0` | Unmeasured | Unmeasured | Upper end of 3D beds (+2.5 dB over `0.30`) |
| `BasinLake` | 3D loop | `0.40` | `Ambience` (`1.0 / 0.562`) | `-8.0` | `-13.0` | Unmeasured | Unmeasured | Upper end of 3D beds; stacks with `BasinBirdsInsects` |
| `FrostmereIceCrack` | 3D 1-shot | `0.40` | `Effects` (`1.0 / 1.0`) | `-8.0` | `-8.0` | Unmeasured | Unmeasured | Wrong group (`Effects`); no voice duck |
| `SaltreachSurf` | 3D loop | `0.36` | `Ambience` (`1.0 / 0.562`) | `-8.9` | `-13.9` | Unmeasured | Unmeasured | Slightly above peer beds (+1.6 dB) |
| `VesperChain` | 3D 1-shot | `0.35` | `Effects` (`1.0 / 1.0`) | `-9.1` | `-9.1` | Unmeasured | Unmeasured | Wrong group (`Effects`); no voice duck |
| `VesperTorch` | 3D loop | `0.34` | `Ambience` (`1.0 / 0.562`) | `-9.4` | `-14.4` | Unmeasured | Unmeasured | Near peer median |
| `ForestNight` | 2D loop | `0.32` | `Ambience` (`1.0 / 0.562`) | `-9.9` | `-14.9` | Unmeasured | Unmeasured | Stacks on 2D `Wind` |
| `VesperTimber` | 3D 1-shot | `0.32` | `Effects` (`1.0 / 1.0`) | `-9.9` | `-9.9` | Unmeasured | Unmeasured | Wrong group (`Effects`); no voice duck |
| `VesperRaven` | 3D 1-shot | `0.31` | `Effects` (`1.0 / 1.0`) | `-10.2` | `-10.2` | Unmeasured | Unmeasured | Wrong group (`Effects`); overridden by `default.project.json` |
| `ForgeInterior` | 3D loop | `0.30` | `Ambience` (`1.0 / 0.562`) | `-10.5` | `-15.5` | Unmeasured by ffmpeg *(prior `manifest.csv`: `-28.5 LUFS`)* | **`-39.0 LUFS` / `-44.0 LUFS`** *(using prior manifest)* | Hard cut on exit (no 0.7 s fade-out) |
| `BasinBirdsInsects` | 2D loop | `0.30` | `Ambience` (`1.0 / 0.562`) | `-10.5` | `-15.5` | Unmeasured | Unmeasured | Peer median |
| `VesperWindSpires` | 2D loop | `0.30` | `Ambience` (`1.0 / 0.562`) | `-10.5` | `-15.5` | Unmeasured | Unmeasured | Peer median |
| `FrostmereBlizzard` | 2D loop | `0.30` | `Ambience` (`1.0 / 0.562`) | `-10.5` | `-15.5` | Unmeasured | Unmeasured | Stacks with `SnowNight` at night |
| `AshenStairWind` | 2D loop | `0.30` | `Ambience` (`1.0 / 0.562`) | `-10.5` | `-15.5` | Unmeasured | Unmeasured | Peer median |
| `SnowNight` | 2D loop | `0.30` | `Ambience` (`1.0 / 0.562`) | `-10.5` | `-15.5` | Unmeasured | Unmeasured | Stacks on `FrostmereBlizzard` |
| `Water` (Monastery) | 3D loop | `0.30` | `Ambience` (`1.0 / 0.562`) | `-10.5` | `-15.5` | Unmeasured (peak `-3.0 dBFS`) | Unmeasured | Peer median |
| `VesperBellDistant` | 3D 1-shot | `0.30` | `Effects` (`1.0 / 1.0`) | `-10.5` | `-10.5` | Unmeasured | Unmeasured | Wrong group (`Effects`); no voice duck |
| `HeartbeatLowHealth` *(survival)* | 2D loop | `0.30` | `Effects` (`1.0 / 1.0`) | `-10.5` | `-10.5` | Unmeasured by ffmpeg *(prior `manifest.csv`: `-18.4 LUFS`)* | **`-28.9 LUFS` / `-28.9 LUFS`** *(using prior manifest)* | 10.1 dB louder than `ForgeInterior`; only 4.5 dB below dialogue |
| `VesperRain` | 2D loop | `0.28` | `Ambience` (`1.0 / 0.562`) | `-11.1` | `-16.1` | Unmeasured | Unmeasured | Peer median |
| `BossDrone` | 2D music | `0.28` | `Music` (`1.0 / 0.562`) | `-11.1` | `-16.1` | Unmeasured (peak `-3.0 dBFS`) | Unmeasured | +2.9 dB above `Theme*`; instant stop (no fade) |
| `BasinRibbons` | 3D loop | `0.26` | `Ambience` (`1.0 / 0.562`) | `-11.7` | `-16.7` | Unmeasured | Unmeasured | Normal |
| `AmberfallRoar` | 3D loop | `0.25` | `Ambience` (`1.0 / 0.562`) | `-12.0` | `-17.0` | Unmeasured | Unmeasured | 8.9 dB quieter than `WaterfallRoar` in same region |
| `BasinChimes` | 3D loop | `0.23` | `Ambience` (`1.0 / 0.562`) | `-12.8` | `-17.8` | Unmeasured | Unmeasured | Normal |
| `ForestDay` | 2D loop | `0.22` | `Ambience` (`1.0 / 0.562`) | `-13.2` | `-18.2` | Unmeasured *(prior `upload_manifest.json`: `-25.9 dBFS` RMS)* | *~`-39.1 dBFS` RMS / `-44.1` RMS* *(LUFS unmeasured)* | Stacks on 2D `Wind` |
| `Wind` (overworld) | 2D loop | `0.208..0.294` *(Clear..Dust)* | `Ambience` (`1.0 / 0.562`) | `-13.6..-10.6` | `-18.6..-15.6` | Unmeasured (peak `-3.0 dBFS`) | Unmeasured | Varies smoothly with weather wind speed |
| `Wind` (non-overworld, non-lobby) | 2D loop | `0.22` | `Ambience` (`1.0 / 0.562`) | `-13.2` | `-18.2` | Unmeasured (peak `-3.0 dBFS`) | Unmeasured | Normal |
| `ThemeDay` / `ThemeNight` / `ThemeVesperhold` | 2D music | `0.20` | `Music` (`1.0 / 0.562`) | **`-14.0`** | `-19.0` | Unmeasured | Unmeasured | **Quiet at gain stage** (-3.5 dB below `0.30` beds; -2.9 dB below `BossDrone`) |
| `VesperChoir` | 2D loop | `0.16` | `Ambience` (`1.0 / 0.562`) | `-15.9` | `-20.9` | Unmeasured | Unmeasured | Quiet bed, but **musical drone clashes with `ThemeVesperhold` & `BossDrone`** |
| `Wind` (`Sanctuary` lobby) | 2D loop | `0.12` | `Ambience` (`1.0 / 0.562`) | **`-18.4`** | `-23.4` | Unmeasured (peak `-3.0 dBFS`) | Unmeasured | **Quietest active bed** (-8.0 dB below `0.30` tier; intentional calm lobby) |

### 3.3 Clashing pairs and worst concurrent stacks

1. **Shen Lake storm vs. Bellwood basin ambience (`ShenLakeController.luau:247-258` + `SoundscapeController.luau:166-202`) — severe clash and clipping.**
   During Grandmaster Shen's `Summoning` state in the Bellwood basin, `Howl` (`AshenStairWind` at `2.40`) and `Gust` (`Wind` at `1.60`) play simultaneously on top of `BasinBirdsInsects` (`0.30`), `BasinLake` (`0.40`), `BasinRibbons` (`0.26`) / `BasinChimes` (`0.23`), and `ThemeDay`/`ThemeNight` (`0.20`). `Wind` alone clips at `+1.1 dBFS` peak; peaceful birds keep chirping underneath a howling storm; and neither storm sound ducks for voice.
2. **`VesperChoir` vs. `ThemeVesperhold` and `BossDrone` (`SoundscapeController.luau:183, 186`, `BossMusic.luau:24`) — tonal clash.**
   Inside Vesperhold keep, `VesperChoir` (a pitched choral drone, `0.16`, in `Ambience`) loops directly underneath `ThemeVesperhold` (`0.20`, in `Music`). If a boss fight begins nearby, `ThemeVesperhold` stops, but `VesperChoir` stays active underneath `BossDrone` (`0.28`, harmonic drone on 55 / 73.4 Hz). Two unrelated pitched beds playing together cause harmonic clashes.
3. **`WaterfallRoar` vs. `AmberfallRoar` in `GoldenRavine` (`LandmarkWorld.luau:376` + `SoundscapeController.luau:203`) — duplicate waterfall overlap and huge level jump.**
   `AmberfallMonastery` sits ~420 studs north of `AmberfallCrossing` (`LandmarkLayout.luau:282`). `WaterfallRoar` carries 300 studs (`LandmarkLayout.luau:317`) and `AmberfallRoar` carries 250 studs (`SoundscapeController.luau:203`), so their ranges overlap by ~130 studs. Two separate waterfall roars play at once, and `WaterfallRoar` (`0.70`, `-3.1 dB`, ungrouped) is **8.9 dB louder** than `AmberfallRoar` (`0.25`, `-12.0 dB`, `Ambience`).
4. **Double 2D ambience beds drowning `ThemeNight` / `ThemeDay` (`SoundscapeController.luau:168-184`).**
   - In `Snowfields` off-ridge at night: `FrostmereBlizzard` (`0.30`) + `SnowNight` (`0.30`) sum to roughly `-7.4 dB` combined gain (uncorrelated), which is **+6.5 dB above `ThemeNight` (`-14.0 dB`)** before accounting for source file loudness.
   - In `Forest` at night or in rain: `Wind` (`0.21..0.26`) + `ForestNight` (`0.32`) sum to roughly `-7.6 dB` combined gain, **+6.4 dB above `ThemeNight`**.
   - In `Forest` by day: `Wind` (`0.21..0.26`) + `ForestDay` (`0.22`) sum to roughly `-9.7 dB` combined gain, **+4.3 dB above `ThemeDay`**.
5. **Boss music vs. unattenuated regional ambience (`BossMusic.luau:24` + `SoundscapeController.luau:166-214`).**
   `AsuraBossMusic` stops `Theme*` (`SoundscapeController.luau:182`), but never softens `Ambience`. A boss fight in `Snowfields` at night or inside Bellwood basin runs `BossDrone` (`0.28`) straight against two or three full-strength ambience loops.
6. **Dialogue vs. ungrouped and `Effects`-routed ambient sounds (`SpatialAudio.luau:41-43, 113`).**
   Voice ducking lowers only `Music` and `Ambience`. While an NPC speaks, `WaterfallRoar` (`0.70`), Shen `Howl` (`2.40`) / `Gust` (`1.60`), `Discovery` (`0.55`), `VesperBellGreat` (`0.45`), `Bell` (`0.45`), `FrostmereIceCrack` (`0.40`), `VesperChain` (`0.35`), `VesperTimber` (`0.32`), `VesperRaven` (`0.31`), and `VesperBellDistant` (`0.30`) keep playing at full volume.


---

## 4. Comparison and Recommended Volumes

### 4.1 Comparison against `audio.md` section 6 and published loudness practice

*Source check note: Direct HTTP page fetches were not available in this session. Each external specification below was checked via web search summaries rather than fetching the raw page directly.*

#### What we found vs. `audio.md` section 6

`outputs/research/asuras-path-development/audio.md:190-199` defines a six-group mix bus with starting volumes `Master = 1.0`, `Music = 0.8`, `Ambience = 0.7`, `Sfx = 1.0`, `Dialogue = 1.0` (ducking `Music` and `Ambience` by 4 to 6 dB), and `Ui = 0.8`.

Current code diverges in five ways:

1. **All four live groups start at `1.0` instead of `0.8` / `0.7`.** `src/client/Controllers/SpatialAudio.luau:25` sets every group to `1`:
   > `group.Name, group.Volume, group.Parent = name, 1, SoundService` (`src/client/Controllers/SpatialAudio.luau:25`)
2. **Voice ducking hardcodes `1` as the un-ducked volume.** `src/client/Controllers/SpatialAudio.luau:42` writes:
   > `TweenService:Create(group, fade, { Volume = if down then DUCK else 1 }):Play()` (`src/client/Controllers/SpatialAudio.luau:42`)
   Lowering `Music` to `0.8` or `Ambience` to `0.7` without fixing this line will fail on the first voiced line: when speech finishes, line 42 tweens both groups back up to `1.0`.
3. **`Master` and `Ui` groups do not exist.** `src/client/Controllers/HudKit.luau:148-156` creates UI sounds with `SoundGroup = nil` and plays them through `SoundService:PlayLocalSound(sound)`. Players and scripts cannot turn down all audio or UI clicks independently.
4. **Music sits below ambience instead of above it.** `audio.md` puts `Music` (`0.8`) slightly above `Ambience` (`0.7`), but in `src/client/Controllers/SoundscapeController.luau:49` `MUSIC_GAIN = 0.2` sits `-3.5 dB` below standard `0.30` beds (`:168`) and `-6.5 dB` below stacked night beds (`:180-181`).
5. **Ten continuous or periodic ambient/musical cues bypass `Music` and `Ambience`.** Three loops leave `SoundGroup = nil` (`WaterfallRoar` at `0.70`, Shen `Howl` at `2.40`, Shen `Gust` at `1.60`), and eight cues (`Discovery` plus seven periodic ambient one-shots) fall into `Effects` at `1.0`.

#### What we found vs. published loudness standards and Roblox docs

- **ITU-R BS.1770** ([https://www.itu.int/rec/R-REC-BS.1770](https://www.itu.int/rec/R-REC-BS.1770)): Defines the K-weighted gated loudness measurement (`LUFS`/`LKFS`) and 4x-oversampled true-peak (`dBTP`) algorithm that catches inter-sample peaks missed by sample-peak meters. None of the repo's earlier loudness logs (`manifest.csv`, `upload_manifest.json`) measured `dBTP`, and `ffmpeg` is absent here, so true-peak safety is unverified across all active files.
- **EBU R 128** ([https://tech.ebu.ch/publications/r128](https://tech.ebu.ch/publications/r128), PDF [https://tech.ebu.ch/docs/r/r128.pdf](https://tech.ebu.ch/docs/r/r128.pdf)): Sets `-23.0 LUFS` integrated programme loudness (`±0.5 LU`, or `±1.0 LU` live) and a strict `-1 dBTP` ceiling.
- **Sony ASWG-R001** ([https://github.com/Sony-ASWG/Loudness](https://github.com/Sony-ASWG/Loudness)): The published game-audio loudness standard sets `-24 LKFS` (`±2 LU`) for home/console/PC mixes and `-18 LKFS` (`±2 LU`) for portable/mobile mixes, with a `-1 dBTP` true-peak ceiling measured over at least 30 minutes of representative gameplay.
- **Roblox `Sound` (`Volume`, `RollOffMode`)** ([https://create.roblox.com/docs/reference/engine/classes/Sound](https://create.roblox.com/docs/reference/engine/classes/Sound), [https://create.roblox.com/docs/reference/engine/enums/RollOffMode](https://create.roblox.com/docs/reference/engine/enums/RollOffMode)): `Sound.Volume` is a linear gain multiplier from `0` to `10` (default `0.5`). Values above `1.0` add positive digital gain and can clip audio whose peaks are near `0 dBFS`. `ShenLakeController.luau:252, 257` pushes `Howl` to `2.40` (`+7.6 dB`) and `Gust` (`Wind`, sample peak `-3.0 dBFS` per `tools/assets/build_audio.py:38`) to `1.60` (`+4.1 dB`), which pushes `Gust` to `+1.1 dBFS` peak (digital clipping, well over the `-1 dBTP` ceiling). `InverseTapered` keeps full volume inside `RollOffMinDistance` and tapers smoothly to silence at `RollOffMaxDistance`, which explains why `WaterfallRoar` (`Min = 60`, `Max = 300`) and `AmberfallRoar` (`Min = 30`, `Max = 250`) overlap loudly across ~130 studs.
- **Roblox `SoundGroup`** ([https://create.roblox.com/docs/reference/engine/classes/SoundGroup](https://create.roblox.com/docs/reference/engine/classes/SoundGroup)): `SoundGroup.Volume` (`0` to `10`, default `0.5`) multiplies every assigned sound's volume, and nested `SoundGroup` instances multiply down the parent chain (`Master` -> child group -> `Sound`). Asura's Path does not yet nest groups under `Master` or scale ducking relative to each group's base volume.

Because Roblox players play on both PC/console and phones/tablets, mixing around `-24` to `-22 LUFS` integrated (matching ASWG-R001 home and EBU R 128) with dialogue anchored near `-24 LUFS` (already achieved by normalised speech at `-20 LUFS` played at `Volume = 0.60`) and zero sounds above `Volume = 1.0` keeps speech clear on headphones and prevents clipping on phone speakers.

#### Recommendation for the bus structure

- **Adopt the `audio.md` section 6 bus layout in `SpatialAudio.luau`:** create `Master` (`1.0`) under `SoundService`, nest `Dialogue` (`1.0`), `Effects` (`1.0`, keeping the existing name instead of renaming to `Sfx`), `Music` (`0.8`), `Ambience` (`0.7`), and `Ui` (`0.8`) under `Master`, and update `duck()` to multiply each group's stored base volume instead of hardcoding `1`.
- **Reason:** Matches the planned mix hierarchy, gives `Music` a clean margin over `Ambience`, lets future settings sliders control each bus, and stops voice ducking from wiping out group volumes.
- **Cost:** Small Luau change in `SpatialAudio.luau` (~20 lines) and `HudKit.luau` (~3 lines), plus one-time re-listening in Studio to verify nothing became too quiet.

### 4.2 Recommended volumes by SoundGroup and by sound

Because every active audio file is unmeasured by `ffmpeg`, these values are calculated from the current `Volume` settings and known prior manifest baselines (`manifest.csv` for `Dialogue`, `ForgeInterior`, and `HeartbeatLowHealth`, plus `-3.0 dBFS` peak scaling in `tools/assets/build_audio.py:38`). Re-tune any cue by ear once per-file LUFS measurements exist (Section 4.5).

"Property change (dB)" is $20 \times \log_{10}(\text{Rec. Volume} / \text{Current Volume})$ on that object alone. "Net heard change (dB)" includes the recommended group volume change (`Music: 1.0 -> 0.8`, `Ambience: 1.0 -> 0.7`).

#### SoundGroups

| SoundGroup | Where set (`path:line`) | Current Volume | Recommended Volume | Property change (dB) | Reason |
|---|---|---|---|---|---|
| `Master` | New parent in `SpatialAudio.luau:21-31` | None (absent) | `1.00` | N/A (new) | Top-level bus for future master slider (`audio.md:194`) |
| `Dialogue` | `SpatialAudio.luau:28` | `1.00` | `1.00` | `+0.0 dB` | Keeps voiced lines anchored at ~`-24.4 LUFS` |
| `Effects` | `SpatialAudio.luau:29` | `1.00` | `1.00` | `+0.0 dB` | Keeps combat hits and spells full strength |
| `Music` | `SpatialAudio.luau:30` | `1.00` | `0.80` | `-1.9 dB` | Matches `audio.md:195`; sits above `Ambience` |
| `Ambience` | `SpatialAudio.luau:31` | `1.00` | `0.70` | `-3.1 dB` | Matches `audio.md:196`; leaves room for music and voice |
| `Ui` | New group in `SpatialAudio.luau`, used by `HudKit.luau:148-156` | None (absent) | `0.80` | N/A (new) | Matches `audio.md:199`; isolates UI ticks from `SoundService` |

#### Music and ambience sounds

| Sound / Cue | Where set (`path:line`) | Group (now -> rec) | Current Volume | Recommended Volume | Property change (dB) | Net heard change (dB) | Reason |
|---|---|---|---|---|---|---|---|
| `ThemeDay` | `SoundscapeController.luau:49` | `Music -> Music` | `0.20` | `0.32` | `+4.1 dB` | `+2.1 dB` | Lift score above `0.30` and stacked day beds |
| `ThemeNight` | `SoundscapeController.luau:49` | `Music -> Music` | `0.20` | `0.32` | `+4.1 dB` | `+2.1 dB` | Lift score above stacked night beds |
| `ThemeVesperhold` | `SoundscapeController.luau:49` | `Music -> Music` | `0.20` | `0.32` | `+4.1 dB` | `+2.1 dB` | Match overworld theme tier on ridge |
| `BossDrone` | `BossMusic.luau:24` | `Music -> Music` | `0.28` | `0.38` | `+2.7 dB` | `+0.7 dB` | Keep boss score `+1.5 dB` over `Theme*`; add fade-out |
| `BossMusic_<bossId>` | Studio `SoundService` (`BossMusic.luau:19-22`) | `Music -> Music` | Unverified | `0.32–0.38` | Unverified | Unverified | Match `BossDrone` once inspected in Studio |
| Lobby / `Sanctuary` music | Studio only (not in `src/`) | Unverified -> `Music` | Unverified | `0.28–0.32` | Unverified | Unverified | Assign to `Music` if present in Studio |
| `Discovery` | `InterfaceController.luau:833` | `Effects -> Music` | `0.55` | `0.40` | `-2.8 dB` | `-4.7 dB` | Stop blasting over theme; pass pitch `1`; duck for voice |
| `VesperChoir` | `SoundscapeController.luau:186` | `Ambience -> Music` | `0.16` | `0.24` | `+3.5 dB` | `+1.6 dB` | Swap into `score()` inside keep so it never clashes with themes |
| `Wind` (`Sanctuary`) | `SoundscapeController.luau:64` | `Ambience -> Ambience` | `0.12` | `0.12` | `+0.0 dB` | `-3.1 dB` | Keep calm lobby backdrop |
| `Wind` (non-overworld) | `SoundscapeController.luau:64` | `Ambience -> Ambience` | `0.22` | `0.22` | `+0.0 dB` | `-3.1 dB` | Group trim brings it neatly under score |
| `Wind` (overworld) | `Wind.luau:33` (`0.208..0.294`) | `Ambience -> Ambience` | `0.208..0.294` | `0.208..0.294` | `+0.0 dB` | `-3.1 dB` | Keep weather scaling; group trim clears room for themes |
| `BasinBirdsInsects` | `SoundscapeController.luau:168` | `Ambience -> Ambience` | `0.30` | `0.30` | `+0.0 dB` | `-3.1 dB` | Balanced primary bed; mute during Shen storm |
| `VesperWindSpires` | `SoundscapeController.luau:168` | `Ambience -> Ambience` | `0.30` | `0.30` | `+0.0 dB` | `-3.1 dB` | Balanced primary bed |
| `FrostmereBlizzard` | `SoundscapeController.luau:168` | `Ambience -> Ambience` | `0.30` | `0.26` | `-1.2 dB` | `-4.3 dB` | Leaves headroom when `SnowNight` stacks on it |
| `AshenStairWind` | `SoundscapeController.luau:168` | `Ambience -> Ambience` | `0.30` | `0.30` | `+0.0 dB` | `-3.1 dB` | Balanced primary bed |
| `ForestDay` | `SoundscapeController.luau:179` | `Ambience -> Ambience` | `0.22` | `0.20` | `-0.8 dB` | `-3.9 dB` | Trim stacked layer so `ThemeDay` leads |
| `ForestNight` | `SoundscapeController.luau:180` | `Ambience -> Ambience` | `0.32` | `0.22` | `-3.3 dB` | `-6.4 dB` | Fix `+6.4 dB` stack over `ThemeNight` |
| `SnowNight` | `SoundscapeController.luau:181` | `Ambience -> Ambience` | `0.30` | `0.20` | `-3.5 dB` | `-6.6 dB` | Fix `+6.5 dB` stack over `ThemeNight` |
| `VesperRain` | `SoundscapeController.luau:185` | `Ambience -> Ambience` | `0.28` | `0.24` | `-1.3 dB` | `-4.4 dB` | Trim layer stacking on `VesperWindSpires` |
| `ForgeInterior` | `SoundscapeController.luau:190` | `Ambience -> Ambience` | `0.30` | `0.35` | `+1.3 dB` | `-1.8 dB` | Compensate `-28.5 LUFS` file under `0.7` group; restore fade-out |
| `VesperTorch` | `SoundscapeController.luau:188` | `Ambience -> Ambience` | `0.34` | `0.30` | `-1.1 dB` | `-4.2 dB` | Align with peer 3D beds |
| `VesperCryptDrips` | `SoundscapeController.luau:189` | `Ambience -> Ambience` | `0.48` | `0.34` | `-3.0 dB` | `-6.1 dB` | Was `+4.1 dB` louder than peer 3D beds |
| `BasinRainTunnel` | `SoundscapeController.luau:191` | `Ambience -> Ambience` | `0.40` | `0.34` | `-1.4 dB` | `-4.5 dB` | Align with upper 3D bed tier |
| `BasinLake` | `SoundscapeController.luau:198` | `Ambience -> Ambience` | `0.40` | `0.32` | `-1.9 dB` | `-5.0 dB` | Stacks with `BasinBirdsInsects` on shoreline |
| `BasinRibbons` | `SoundscapeController.luau:199` | `Ambience -> Ambience` | `0.26` | `0.26` | `+0.0 dB` | `-3.1 dB` | Subtle local detail; keep |
| `BasinChimes` | `SoundscapeController.luau:202` | `Ambience -> Ambience` | `0.23` | `0.23` | `+0.0 dB` | `-3.1 dB` | Subtle local detail; keep |
| `AmberfallRoar` | `SoundscapeController.luau:203` | `Ambience -> Ambience` | `0.25` | `0.30` | `+1.6 dB` | `-1.5 dB` | Narrow gap vs. `WaterfallRoar`; trim rolloff to avoid overlap |
| `SaltreachSurf` | `SoundscapeController.luau:214` | `Ambience -> Ambience` | `0.36` | `0.32` | `-1.0 dB` | `-4.1 dB` | Align with shoreline peer `BasinLake` |
| `Water` (Monastery) | `SoundscapeController.luau:270` | `Ambience -> Ambience` | `0.30` | `0.30` | `+0.0 dB` | `-3.1 dB` | Balanced 3D bed |
| `WaterfallRoar` | `LandmarkWorld.luau:376` | `nil -> Ambience` | `0.70` | `0.38` | `-5.3 dB` | `-8.4 dB` | Fix `+7.4 dB` outlier, duck for voice, shorten rolloff |
| Shen `Howl` | `ShenLakeController.luau:252` | `nil -> Ambience` | `2.40` | `0.65` | `-11.3 dB` | `-14.4 dB` | Eliminate `> 1.0` clipping risk; still dramatic near vortex |
| Shen `Gust` | `ShenLakeController.luau:257` | `nil -> Ambience` | `1.60` | `0.50` | `-10.1 dB` | `-13.2 dB` | Fix `+1.1 dBFS` digital clipping; duck for voice |
| `VesperBellGreat` | `SoundscapeController.luau:17` | `Effects -> Ambience` | `0.45` | `0.40` | `-1.0 dB` | `-4.1 dB` | Duck during speech; keep carrying across ridge |
| `VesperBellDistant` | `SoundscapeController.luau:18` | `Effects -> Ambience` | `0.30` | `0.30` | `+0.0 dB` | `-3.1 dB` | Route to `Ambience` so it ducks under speech |
| `VesperTimber` | `SoundscapeController.luau:19` | `Effects -> Ambience` | `0.32` | `0.32` | `+0.0 dB` | `-3.1 dB` | Route to `Ambience` so it ducks under speech |
| `VesperRaven` | `SoundscapeController.luau:20` | `Effects -> Ambience` | `0.31` | `0.31` | `+0.0 dB` | `-3.1 dB` | Route to `Ambience` so it ducks under speech |
| `VesperChain` | `SoundscapeController.luau:21` | `Effects -> Ambience` | `0.35` | `0.35` | `+0.0 dB` | `-3.1 dB` | Route to `Ambience` so it ducks under speech |
| `FrostmereIceCrack` | `SoundscapeController.luau:216` | `Effects -> Ambience` | `0.40` | `0.35` | `-1.2 dB` | `-4.3 dB` | Route to `Ambience`; trim loud crack near lake |
| `Bell` (Monastery) | `SoundscapeController.luau:265` | `Effects -> Ambience` | `0.45` | `0.38` | `-1.5 dB` | `-4.6 dB` | Route to `Ambience`; trim loud bell peak |
| `HeartbeatLowHealth` | `SoundscapeController.luau:45` | `Effects -> Effects` | `0.30` | `0.22` | `-2.7 dB` | `-2.7 dB` | Keep in `Effects` (survival alert); pull `7.2 dB` below voice |

### 4.3 Fixes for the Section 3.3 clashes

#### Boss music over unattenuated regional ambience (Section 3.3 #5)

- **What we found:** `src/client/Controllers/BossMusic.luau:30` sets `SoundService:SetAttribute("AsuraBossMusic", bossId)`, and `src/client/Controllers/SoundscapeController.luau:182` stops `Theme*` when that attribute is present:
  > `local theme = if not overworld[region] or SoundService:GetAttribute("AsuraBossMusic") ~= nil then nil` (`src/client/Controllers/SoundscapeController.luau:182`)
  Nothing lowers `Ambience` during the fight, and `src/client/Controllers/BossMusic.luau:12` stops the track with an abrupt cut:
  > `if score.Track then score.Track:Stop(); score.Track:Destroy(); score.Track = nil end` (`src/client/Controllers/BossMusic.luau:12`)
- **Recommendation:** Add a boss-duck flag to `src/client/Controllers/SpatialAudio.luau:33-44` that listens to `SoundService:GetAttributeChangedSignal("AsuraBossMusic")` and applies a `-4 dB` multiplier (`10 ^ (-4 / 20) = 0.631`, `0.8 s` fade) to `Ambience` whenever a boss fight is active. Compute each group's target volume as `baseVolume * voiceDuck * bossDuck` so voice ducking (`-5 dB`) and boss ducking (`-4 dB`) stack cleanly without resetting each other. Replace the instant stop at `BossMusic.luau:12` with a `0.7 s` volume fade-out before destroying the track.
- **Reason:** Gives `BossDrone` a `+6.5 dB` lead over even the loudest stacked night ambience (`Snowfields`) while keeping a sense of place, and removes the harsh cut when a boss dies.
- **Cost:** ~15 lines in `SpatialAudio.luau` and ~6 lines in `BossMusic.luau`.

#### Sounds missed by the dialogue duck (Section 3.3 #6)

Every sound missed by `SpatialAudio.luau:41-43` needs one explicit routing choice:

| Missed sound (`path:line`) | Current group | Recommendation | Why | Cost |
|---|---|---|---|---|
| `WaterfallRoar` (`src/server/Services/LandmarkWorld.luau:376`) | `nil` (server-side) | **Move into `Ambience`** (spawn client-side in `SoundscapeController.luau` like `AmberfallRoar`) | Continuous water bed identical in role to `AmberfallRoar`. Client-side creation lets it join `SpatialAudio`'s client `Ambience` group so it ducks for both voice and bosses. | ~10 lines removed from `LandmarkWorld.luau:370-381`; ~3 lines added to `SoundscapeController.luau`. |
| Shen storm `Howl` (`src/client/Controllers/ShenLakeController.luau:247-252`) | `nil` | **Move into `Ambience`** (`Audio.group(howl, "Ambience")`) and lower target to `0.65` | Continuous wind loop lasting through `Summoning` and `Stilled`. Using the `Ambience` group ducks it under dialogue without colliding with `Controller.Fade` tweens on `howl.Volume`. | 1 line added + 1 number changed (`2.4 -> 0.65`). |
| Shen storm `Gust` (`src/client/Controllers/ShenLakeController.luau:254-257`) | `nil` | **Move into `Ambience`** (`Audio.group(gust, "Ambience")`) and lower target to `0.50` | 2D basin-wide wind loop. Routing to `Ambience` ducks it cleanly under speech and avoids competing volume tweens. | 1 line added + 1 number changed (`1.6 -> 0.50`). |
| `Discovery` (`src/client/Controllers/InterfaceController.luau:833`) | `Effects` | **Move into `Music`** (`Audio.group(s, "Music")`), lower to `0.40`, pass pitch `1` | Musical stinger, not a combat sound. Moving to `Music` ducks it `-5 dB` when an NPC speaks right after a discovery and stops random pitch wobble (`SpatialAudio.luau:115`). | 2 lines edited at `InterfaceController.luau:833`. |
| `VesperBellGreat`, `VesperBellDistant`, `VesperTimber`, `VesperRaven`, `VesperChain` (`src/client/Controllers/SoundscapeController.luau:17-21, 252`) | `Effects` | **Move all five into `Ambience`** (`Audio.group(sound, "Ambience")`) | Periodic atmospheric cues, not combat feedback. Moving them to `Ambience` ducks loud bells (`0.45`) and chains (`0.35`) during dialogue and boss fights. | 1 line at `SoundscapeController.luau:253` inside `if sound then`. |
| `FrostmereIceCrack` (`src/client/Controllers/SoundscapeController.luau:216-217`) | `Effects` | **Move into `Ambience`** (`Audio.group(sound, "Ambience")`) | Periodic lake atmosphere near `S4_LakeMargin`. Should soften under dialogue and boss music. | 1 line at `SoundscapeController.luau:217`. |
| `Bell` (Monastery) (`src/client/Controllers/SoundscapeController.luau:265`) | `Effects` | **Move into `Ambience`** (`Audio.group(sound, "Ambience")`) | Periodic monastery atmosphere. At `0.45` in `Effects`, it rings over NPC speech unattenuated. | 1 line at `SoundscapeController.luau:265` (capture return value). |
| `HeartbeatLowHealth` (`src/client/Controllers/SoundscapeController.luau:45, 107`) | `Effects` | **Stay as it is in `Effects`** (no dialogue duck); lower `HEARTBEAT_GAIN` to `0.22` | Survival alert below 30% HP. Must stay audible even during a boss bark or NPC shout; lowering its volume puts it `-7.2 dB` below voice instead of `-4.5 dB`. | 1 constant edit at `SoundscapeController.luau:45`. |

#### Fixes for the other four clashes in Section 3.3

1. **Shen storm vs. Bellwood birds (Section 3.3 #1):** In `src/client/Controllers/SoundscapeController.luau:166`, check `workspace:GetAttribute("AsuraShenLakePhase")` (from `ShenLakeRules.PhaseAttribute`) and drop `BasinBirdsInsects` (fall back to quiet `Wind` or silence) while the phase starts with `"Summoning:"` or `"Stilled:"`. **Reason:** Stops peaceful daytime birds from chirping inside a storm vortex. **Cost:** ~4 lines in `SoundscapeController.luau`.
2. **`VesperChoir` vs. `ThemeVesperhold` and `BossDrone` (Section 3.3 #2):** Remove `setLoop(self, "VesperChoir", ...)` at `src/client/Controllers/SoundscapeController.luau:186` and move `"VesperChoir"` into the mutually exclusive `theme` choice at `:182-184` when `insideKeep` is true (played via `score()` at `0.24` in `Music`). **Reason:** Because `score()` runs one track at a time and stops when `AsuraBossMusic ~= nil`, `VesperChoir` can never clash harmonically with `ThemeVesperhold` or `BossDrone`. **Cost:** ~5 lines in `SoundscapeController.luau:125-130, 182-186`.
3. **`WaterfallRoar` vs. `AmberfallRoar` overlap (Section 3.3 #3):** Shorten `Roar = 300` at `src/shared/LandmarkLayout.luau:324` (`{ Kit = { -140, 70, -150 }, Size = { 40, 40, 24 }, Roar = 300 }`) to `180`, and shorten `AmberfallRoar`'s max distance from `250` to `180` at `src/client/Controllers/SoundscapeController.luau:203`. **Reason:** Across the ~420-stud distance between monastery and crossing, two `180`-stud radii leave a ~60-stud clean transition instead of a 130-stud double waterfall roar. **Cost:** Two numbers.
4. **Stacked 2D beds drowning `ThemeDay` / `ThemeNight` (Section 3.3 #4):** Fixed by the Table 4.2 volumes (`Music = 0.8`, `Ambience = 0.7`, `MUSIC_GAIN = 0.32`, `FrostmereBlizzard = 0.26`, `ForestNight = 0.22`, `SnowNight = 0.20`). **Reason:** Moves `ThemeNight` from `-6.5 dB` under the snow-night stack to `+1.0 dB` above it. **Cost:** Five constant edits.

### 4.4 Top three changes by priority

1. **Fix `SoundGroup` base volumes, the voice-duck reset bug, and boss-fight ambience ducking.**
   - **Where:** `src/client/Controllers/SpatialAudio.luau:21-44` (and `src/client/Controllers/HudKit.luau:148-156` for `Ui`).
   - **Exact lines to change:**
     - `src/client/Controllers/SpatialAudio.luau:25`: `group.Name, group.Volume, group.Parent = name, 1, SoundService` — create `Master` (`1.0`) under `SoundService`, parent `Dialogue` (`1.0`), `Effects` (`1.0`), `Music` (`0.8`), `Ambience` (`0.7`), and `Ui` (`0.8`) under `Master`, and store each group's base volume.
     - `src/client/Controllers/SpatialAudio.luau:42`: `TweenService:Create(group, fade, { Volume = if down then DUCK else 1 }):Play()` — multiply each group's base volume by the `-5 dB` voice duck and (for `Ambience`) a `-4 dB` boss duck when `SoundService:GetAttribute("AsuraBossMusic") ~= nil`.
   - **Why first:** Every other level recommendation depends on `Music = 0.8` and `Ambience = 0.7` staying intact after dialogue plays, and boss fights immediately stop fighting full-strength regional ambience.

2. **Eliminate clipping and ungrouped extreme outliers in the Shen Lake storm and Amberfall waterfall.**
   - **Where:** `src/client/Controllers/ShenLakeController.luau:247-258`, `src/server/Services/LandmarkWorld.luau:373-380`, and `src/shared/LandmarkLayout.luau:324`.
   - **Exact lines to change:**
     - `src/client/Controllers/ShenLakeController.luau:252`: `self:Fade(howl, 2.4, rise)` -> lower `2.4` to `0.65` and assign `Audio.group(howl, "Ambience")` after `:248`.
     - `src/client/Controllers/ShenLakeController.luau:257`: `self:Fade(gust, 1.6, rise)` -> lower `1.6` to `0.50` and assign `Audio.group(gust, "Ambience")` after `:254`.
     - `src/server/Services/LandmarkWorld.luau:376`: `roar.Name, roar.SoundId, roar.Looped, roar.Volume = "WaterfallRoar", id, true, 0.7` -> move `WaterfallRoar` into client `SoundscapeController` under `Ambience` at `0.38`, and change `Roar = 300` to `Roar = 180` at `src/shared/LandmarkLayout.luau:324` (`{ Kit = { -140, 70, -150 }, Size = { 40, 40, 24 }, Roar = 300 }`).
   - **Why second:** `Gust` currently clips at `+1.1 dBFS` peak, `Howl` is `+18.1 dB` hotter than the same file elsewhere, and `WaterfallRoar` blasts `+8.9 dB` over `AmberfallRoar` while ignoring voice ducking.

3. **Lift overworld music above stacked ambience beds and route missed ambient/musical cues to `Ambience` or `Music`.**
   - **Where:** `src/client/Controllers/SoundscapeController.luau:49, 168, 179-186, 216-217, 252-256, 265` and `src/client/Controllers/InterfaceController.luau:833`.
   - **Exact lines to change:**
     - `src/client/Controllers/SoundscapeController.luau:49`: `local MUSIC_GAIN = 0.2` -> `0.32`.
     - `src/client/Controllers/SoundscapeController.luau:168, 179-181`: lower `FrostmereBlizzard` to `0.26`, `ForestDay` to `0.20`, `ForestNight` to `0.22`, and `SnowNight` to `0.20`.
     - `src/client/Controllers/SoundscapeController.luau:182-186`: move `VesperChoir` from `setLoop` (`:186`) into `score()` (`:182-184`) at `0.24` so it replaces `ThemeVesperhold` inside the keep and stops during boss fights.
     - `src/client/Controllers/SoundscapeController.luau:217, 253, 265`: call `Audio.group(sound, "Ambience")` on `FrostmereIceCrack`, the five `ridgeCues`, and Monastery `Bell`.
     - `src/client/Controllers/InterfaceController.luau:833`: `Audio.play("Discovery", SoundService, 0.55, false)` -> `0.40`, pitch `1`, assigned to `Music`.
   - **Why third:** Fixes the normal overworld experience across every biome—music becomes legible above night ambience, keep choir stops clashing with themes and boss music, and periodic bells or stingers stop talking over NPCs.

### 4.5 What to measure once a loudness meter is available, and target ranges per group

#### 1. Per-file measurements (offline)

Once `ffmpeg` (or another ITU-R BS.1770 meter) is available—and once the missing source folders listed in Section 2.3 (`overworld_win87`, `overworld_win89`, `landmark_masters`, `vesperhold`, `regions`, and `phase5_audio`) are retrieved—measure three numbers for every active audio file:

- **Integrated loudness (`LUFS`)** — gated programme loudness per ITU-R BS.1770.
- **True peak (`dBTP`)** — 4x-oversampled peak to catch inter-sample clipping that sample-peak logs missed.
- **Loudness Range (`LRA`, in LU)** — flags ambience loops with wide volume swings (like `amberfall_ravine.ogg`'s noted 14 dB swing).

With `ffmpeg`, run:

```bash
ffmpeg -i <audio_file> -filter_complex ebur128=peak=true -f null -
```

Record `I:` (integrated LUFS), `LRA:`, and `Peak:` (true peak in dBTP) into a manifest table. If any source file differs from its group's file target below by more than `±2 LU`, either normalise and re-upload the file (preferred) or adjust its `Sound.Volume` in Table 4.2 by $10^{(\Delta\text{dB}/20)}$.

#### 2. In-game measurements (Roblox Studio)

Once Studio is free for inspection and Play testing:

1. **Edit-mode inventory:** Inspect `SoundService` and `Workspace` for any Studio-only `Sound` or `SoundGroup` instances that `src/` does not define (`BossMusic_<bossId>`, a lobby/Sanctuary track, or `SoundService.AsuraAudio` overrides), and assign each one to `Music` or `Ambience`.
2. **Play-mode loudness capture:** Route Roblox Studio's desktop audio output into a real-time ITU-R BS.1770 / EBU R 128 meter (such as Youlean Loudness Meter or an OBS/DAW BS.1770 meter on loopback) and play a representative **15–30 minute session** (ASWG-R001 specifies 30 minutes) covering six scenes:
   - `Sanctuary` idle, walking into Gao's forge, and talking to Gao and Lin (confirm `Music`/`Ambience` do not snap back to `1.0` when speech ends).
   - Overworld `Forest` and `Snowfields` by day and night (confirm `ThemeDay` and `ThemeNight` remain clear over stacked beds).
   - Vesperhold keep interior, ridge bells, and crypt drips (confirm `VesperChoir` replaces `ThemeVesperhold`, and bells duck for speech).
   - Amberfall Crossing to Amberfall Monastery walk (confirm no double waterfall overlap).
   - Bellwood Lake Shen `Summoning` -> `Stilled` -> `Fight` (confirm zero clipping on `Howl`/`Gust`, birds muted, and `-4 dB` boss duck on `Ambience`).
   - Low-HP combat (<30% HP) with `HeartbeatLowHealth`, deflects, and boss barks.

#### 3. Target loudness ranges by group

| Group (`SoundGroup.Volume`) | Source file target (at `Volume = 1.0`) | In-game heard target (after `Sound.Volume * Group`) | True peak ceiling | Notes |
|---|---|---|---|---|
| `Master` (`1.0`) | N/A (combined mix) | **`-24` to `-22 LUFS`** integrated (15–30 min play) | **`<= -1.0 dBTP`** | Aligns with Sony ASWG-R001 (`-24 LKFS ±2 LU`) and EBU R 128 (`-23 LUFS`). |
| `Dialogue` (`1.0`) | `-20 ±1 LUFS` integrated | **`-25` to `-23 LUFS`** (speech active) | `<= -1.5 dBTP` | Mix anchor (`audio.md:216`). Played at `0.60` (`-4.4 dB`), speech sits cleanly above all other beds. |
| `Music` (`0.8`) | `-18` to `-16 LUFS` integrated | **`-30` to `-27 LUFS`** overworld; **`-28` to `-25 LUFS`** boss (`-35` to `-30` ducked) | `<= -1.5 dBTP` | Sits `+3` to `+6 dB` above exploration ambience and `-3` to `-5 dB` below dialogue when un-ducked. |
| `Ambience` (`0.7`) | `-28` to `-26 LUFS` integrated | **`-40` to `-34 LUFS`** combined stack (`-34` to `-31` storm peaks; `-4 dB` in boss fights; `-5 dB` for voice) | `<= -3.0 dBTP` (`-6 dBTP` for steady loops with spikes) | Keeps world beds rich without masking score or dialogue (`audio.md:219`). |
| `Effects` (`1.0`) | `-18` to `-16 LUFS` short-term (`-24 LUFS` for heartbeat) | **`-24` to `-19 LUFS`** short-term combat hits; **`-32` to `-30 LUFS`** `HeartbeatLowHealth` | `<= -2.0 dBTP` | Short combat transients may briefly exceed dialogue; loops like heartbeat stay well below dialogue. |
| `Ui` (`0.8`) | `-22` to `-20 LUFS` short-term | **`-32` to `-28 LUFS`** short-term | `<= -3.0 dBTP` | Audible button and menu feedback that never competes with speech or combat hits. |
