# Blazing Sun and Celestial Supernova Screen-Grade Assessment

Assessment date: 2 December 2026 (code-only, read-only; no Studio capture or rendered luminance measurement performed — Studio confirmation is marked unverified and scoped in Section 5).

## Plain-English Summary

Two opposite problems exist in the showcase sorceries right now:

1. **The slow mood grades were crushed to 2% to 6% of their authored look.** `src/shared/EffectsPreference.luau` applies one strobe-prevention cap (`LuminanceCap = 0.05`) to slow, non-reversing colour grades (`Duotone`, `Ember`, `TealVoid`). Because `gradeAmplitude` also over-estimates actual luminance shift by 3x to 4x, those grades are nearly invisible.
2. **The actual rapid full-screen flashes bypass the cap completely.** `InkFrames`, `NovaInk`, `MangaFx`, `FireCanvas`, `FireStorm`, and `VoidStage` write directly to `ScreenGui`, `Lighting`, and Neon walls without checking `EffectsPreference.LuminanceCap`. Blazing Sun fires four back-to-back full-screen snaps inside 0.22 s at release (including saturated blood-red blobs re-cutting at 30 Hz), and Supernova fires three high-contrast black/white ink frames inside 0.23 s.

Fixing this safely means splitting the rules into two tiers: keep the strict 0.05 cap and 0.35 s minimum ramp on rapid flashes/pulses/overlays (and route the bypassed modules under it), while giving slow, non-reversing scene mood grades their own larger budget so Blazing Sun and Supernova recover 65% to 100% of their authored look without flashing.

---

## 1. Screen-Effect Inventory (What Was Found)

Code audit of `src/` found every place Blazing Sun (`BlazingSunAwakening`) and Celestial Supernova (`CelestialSupernova`) change the screen. Neither spell touches `SunRaysEffect` or direct `Lighting` properties (such as `Brightness` or `ExposureCompensation`). Both zero out `Lighting` `Atmosphere` (`Density`, `Haze`, `Glare`) while their void box is active.

Spell durations from `src/simulation/SpellSchema.luau:50-55` and `src/shared/CombatSettings.luau:25-28` (`Scalar = 1.4`, `TickRate = 60`):
- **Blazing Sun:** Windup = 306 ticks = **5.10 s** (3.825 s quick-cast). Post-release beats: `EYES = 3.55 s`, `FISTS = 5.45 s`, `FINISH = 8.60 s` (`src/client/Controllers/BlazingSunShow.luau:30`).
- **Celestial Supernova:** Windup = 282 ticks = **4.70 s** (3.525 s quick-cast). `Pulses = 3`, `Delay = 1.4 s` (whiteout at ~2.8 s post-release, or fallback at 4.4 s; `src/client/Controllers/SupernovaShow.luau:27,117`).

### 1.1 Capped Effects (Routed Through `EffectsPreference.LuminanceCap = 0.05`, `MinRamp = 0.35 s`)

Relevant cap code:
- `src/shared/EffectsPreference.luau:25-27`: `Effects.LuminanceCap = 0.05`, `Effects.MinRamp = 0.35`, `Effects.Steepest = 2.4 / 1.055`
- `src/shared/EffectsPreference.luau:19`: `Effects.FlashFloor = 0.35`
- `src/client/Controllers/ImpactFrame.luau:82-83`: `local amplitude = Effects.gradeAmplitude(want)` / `local share = (if amplitude > 0 then math.min(1, room(cc) / amplitude) else 1) * Effects.flash(1)`
- `src/client/Controllers/ImpactFrame.luau:89`: `local tween = Kit.tween(trove, cc, math.max(Effects.MinRamp, seconds), toward(want, share), SMOOTH, BOTH_ENDS)`

| Spell & Beat | Source (`path:line`) | Mechanism | Authored Values | Values After Cap (Default / ReducedFlashes) | Ramp Time (Authored -> Actual) | Opposing Luminance Transitions / s |
| --- | --- | --- | --- | --- | --- | --- |
| Blazing Sun startup (`t=0`) | `BlazingSunShow.luau:70`, `VoidStage.luau:15` | `ColorCorrectionEffect` (`Duotone`) | `B=-0.04, C=0.6, S=-1, Tint=(255,120,62)` | **2.03%** (`B=-0.0008, C=0.012, S=-0.020, Tint=(255,252,251)`) / **0.71%** | `0.04 s -> 0.35 s` (Sine InOut) | 0 opposing pairs/s (1-way settle, holds ~8.6 s until `Ember`) |
| Blazing Sun eyes (`+3.55 s`) | `BlazingSunShow.luau:137`, `VoidStage.luau:16` | `ColorCorrectionEffect` (`Ember`) | `B=-0.2, C=0.55, S=-0.3, Tint=(255,170,120)` | **2.60%** (`B=-0.0052, C=0.014, S=-0.008, Tint=(255,253,252)`) / **0.91%** | `0.05 s -> 0.35 s` (Sine InOut) | 0 opposing pairs/s (holds 5.05 s until `FINISH`) |
| Blazing Sun finish (`+8.60 s`) | `BlazingSunShow.luau:152`, `VoidStage.luau:17` | `ColorCorrectionEffect` (`Neutral`) | `B=0, C=0, S=0, Tint=(255,255,255)` | 100% neutral | `0.50 s -> 0.50 s` | 0 opposing pairs/s (1-way ease out) |
| Blazing Sun release (`+0.00 s`) | `BlazingSunShow.luau:113`, `SkillFx.luau:132-143` | 3D `SmoothPlastic` dark ball (`Fx.flash`) | Color `(255,196,40)` -> darkened 80% to `(51,39,8)`, size 26 studs, `0.6 s` | Peak opacity **0.05** (`Transparency = 0.95`) / **0.0175** | `rise 0.35 s`, `fall 0.42 s` (`0.77 s` total) | 1 slow up-and-down cycle over 0.77 s (~1.3 Hz, single event) |
| Supernova startup (`t=0`) | `SupernovaShow.luau:55`, `VoidStage.luau:14` | `ColorCorrectionEffect` (`TealVoid`) | `B=-0.05, C=0.25, S=-0.2, Tint=(170,235,240)` | **5.98%** (`B=-0.0030, C=0.015, S=-0.012, Tint=(250,254,254)`) / **2.09%** | `0.30 s -> 0.35 s` (Sine InOut) | 0 opposing pairs/s (holds ~7.5 to 9.1 s until whiteout) |
| Supernova release (`+0.20 s`) | `SupernovaShow.luau:110`, `SkillFx.luau:132-143` | 3D `SmoothPlastic` dark ball (`Fx.flash`) | Color `(255,255,255)` -> darkened 80% to `(51,51,51)`, size 25.2 studs, `0.45 s` | Peak opacity **0.05** (`Transparency = 0.95`) / **0.0175** | `rise 0.35 s`, `fall 0.35 s` (`0.70 s` total) | 1 slow up-and-down cycle over 0.70 s (~1.4 Hz, single event) |
| Supernova finish (whiteout `+1.55 s`) | `SupernovaShow.luau:144`, `VoidStage.luau:17` | `ColorCorrectionEffect` (`Neutral`) | `B=0, C=0, S=0, Tint=(255,255,255)` | 100% neutral | `0.20 s -> 0.35 s` | 0 opposing pairs/s (1-way ease out) |
| Unused library (`Stage.Grades.White`, `Screen.pulse`, `Screen.frame`) | `VoidStage.luau:18`, `ImpactFrame.luau:118-241` | `ColorCorrectionEffect` + 6-layer `ScreenGui` | `White`: `B=1, C=-0.2, S=-1`; `frame`: 3 discs + 48 lines + 2 silhouettes | `White`: **1.56%** (`0.55%` reduced); `frame`: peak opacity **0.00366** per layer (`0.022` stacked), `0` if grade holds full cap | `>= 0.35 s` each leg | <= 1.4 cycles/s; no live caller in `src/` today |

### 1.2 Uncapped Effects (Bypass `EffectsPreference.LuminanceCap` and `MinRamp`)

These effects run live during Blazing Sun and Supernova and are NOT checked by `tools/test_photosensitivity.luau`:

| Spell & Beat | Source (`path:line`) | Mechanism | Authored Values | Behavior Under `ReducedFlashes` | Ramp / Hold Timing | Opposing Luminance Transitions / s |
| --- | --- | --- | --- | --- | --- | --- |
| Blazing Sun startup (`t=0`) | `BlazingSunShow.luau:69`, `VoidStage.luau:137-143` | `BloomEffect` (`AsuraSkillBloom`) | `Intensity 0 -> 1.0`, `Size 26`, `Threshold 0.88` | `Intensity 0 -> 0.35` (`Comfort.flash`) | `0.40 s` ramp in; hard destroy on cleanup | 0 pairs/s (sustained; brightens emissive Neon/sky) |
| Blazing Sun startup (`w*0.33`, ~`1.68 s`) | `BlazingSunShow.luau:72`, `MangaFx.luau:85-104` | `ScreenGui` (`Manga.boom`) | White `(255,255,255)` bubble (~31% W x 62% H) + black text | **Unchanged** (ignores `ReducedFlashes`) | `0.08 s` pop in (`Back`), holds `0.51 s`, hard destroy | 1 snap in + 1 snap out over 0.51 s |
| Blazing Sun startup (`w*0.39`, ~`1.99 s`) | `BlazingSunShow.luau:76`, `VoidStage.luau:50-123` | `Stage.void` Neon walls + `Atmosphere` zero | World hidden, `Atmosphere` `Density/Haze/Glare = 0`, Neon walls `(4,2,2)` | **Unchanged** | **0 s** (1-frame snap to black void; 1-frame snap back at `FINISH`) | 1 full-screen dark drop at startup, 1 bright snap at finish |
| Blazing Sun release (`+0.000 s`) | `BlazingSunShow.luau:117`, `InkFrames.luau:26-50` | Full-screen `ScreenGui` (`Ink.splatter`) | Opaque black `(6,6,8)` + 80 saturated red `(222,18,10)` blobs + 24 white/yellow rays + star | Duration halved (`0.05 s -> 0.025 s`, `MangaFx.luau:39`) | **0 s** snap on, **30 Hz** re-cut (`task.wait(1/30)`), hard destroy at `0.05 s` | Part of 0.22 s 4-beat burst (see note below) |
| Blazing Sun release (`+0.055 s`) | `BlazingSunShow.luau:118`, `InkFrames.luau:53-79` | Full-screen `ScreenGui` (`Ink.shards`) | Warm white `(250,232,214)` at 70% opacity + 3 white glow discs (up to 85%) + 48 sticks | Duration halved (`0.06 s -> 0.03 s`) | **0 s** snap on, **30 Hz** re-cut, hard destroy at `0.115 s` | Part of 0.22 s 4-beat burst |
| Blazing Sun release (`+0.115 s`) | `BlazingSunShow.luau:119`, `MangaFx.luau:65-82` | Full-screen `ScreenGui` (`Manga.groundFlash`) | Opaque black `(6,6,8)` top 66% + pure white `(255,255,255)` bottom 34% + 10 blobs | Duration halved (`0.10 s -> 0.05 s`) | **0 s** snap on, **30 Hz** re-cut, hard destroy at `0.215 s` | Part of 0.22 s 4-beat burst |
| Blazing Sun release (`+0.220 s`) | `BlazingSunShow.luau:120`, `FireStorm.luau:57-111` | `ColorCorrectionEffect` (`AsuraSkillStormGrade`) + `BlurEffect` + 34 Neon puffs | Peak: `B=+0.45, C=+0.55, S=+0.35, Tint=(255,250,235)`, `Blur=9`. Cools over `1.35 s` to `B=0, C=0.35, Tint=(255,230,184)`, then `S` to `-0.25` | `B` peak drops `0.45 -> 0.15` (`FireStorm.luau:61`); `C`, `S`, `Tint`, puffs unchanged | **0 s** snap on at `+0.22 s`; cools over `2.45 s`; **0 s** hard destroy at `+2.67 s` | Starts burst peak; hard drop at `+2.67 s` directly into `Canvas.wash` |
| Blazing Sun release (`+0.270 s`) | `BlazingSunShow.luau:121`, `FireCanvas.luau:35-56` | `ScreenGui` (`Canvas.emerge`) | Full-screen `ViewportFrame` crimson silhouette `(120,14,6)` + white/gold eyes | **Unchanged** | **0 s** snap on, holds `0.30 s` (tween on line 54 tweens `1 -> 1`, no-op), hard destroy | 1 silhouette overlay over bright FireStorm |
| Blazing Sun release (`+2.670 s`) | `BlazingSunShow.luau:122`, `FireCanvas.luau:59-70` | Full-screen `ScreenGui` (`Canvas.wash`) | Opaque gradient `(255,236,70) -> (255,150,30) -> (200,45,12)` | Starts at 50% opacity (`BackgroundTransparency = 0.5`) | **0 s** snap on, fades out over `0.45 s` (`Quad In`) | 1 bright snap on, slow fade out |
| Blazing Sun release (`+3.120 s`) | `BlazingSunShow.luau:123`, `FireCanvas.luau:73-95` | Full-screen `ScreenGui` (`Canvas.sunFrame`) | Opaque dark orange `(165,70,12)` + yellow sun disc `(255,196,60)` + dark lobes | **Unchanged** | **0 s** snap on, tweens opacity `1.0 -> 0.7` over `0.42 s`, hard destroy at `+3.54 s` | 1 snap on at `+3.12 s`, 1 snap off at `+3.54 s` |
| Blazing Sun eyes/fists (`+3.55 s`, `+5.45 s`) | `BlazingSunShow.luau:135,146`, `VoidStage.luau:125-127` | `Stage.tint` on void Neon walls | `(4,2,2) -> (96,26,10)` over `0.05 s`, then `-> (8,4,3)` over `0.30 s` at `+5.45 s` | **Unchanged** | `0.05 s` in, holds `1.90 s`, `0.30 s` out | 0.5 cycles/s (holds 1.90 s between shifts) |
| Supernova startup (`t=0`) | `SupernovaShow.luau:52`, `VoidStage.luau:99` | `Stage.void` Neon walls + `Atmosphere` zero | World hidden, `Atmosphere` zeroed, Neon walls `(14,64,70)` | **Unchanged** | **0 s** snap on; removed under whiteout at end | 1 drop at startup (hidden under whiteout on exit) |
| Supernova startup (`t=0`, release `+0.00 s`) | `SupernovaShow.luau:54,103`, `VoidStage.luau:137` | `BloomEffect` (`AsuraSkillBloom`) | `Intensity 0 -> 1.3` (`0.6 s`), `Size 32, Threshold 0.82`; at release `-> 0.45` (`0.6 s`) | Startup `0 -> 0.455`; release line 103 does NOT call `Comfort.flash`, stays `0.45` | `0.60 s` ramp in, `0.60 s` ramp down | 0 pairs/s (slow, sustained) |
| Supernova startup (`w*0.34`, ~`1.60 s`) | `SupernovaShow.luau:69`, `MangaFx.luau:107-123` | `ScreenGui` (`Manga.streaks`) | 14 translucent teal `(20,80,95)` diagonal streaks (`Transparency 0.35`, gradient fade) | Duration halved (`0.56 s -> 0.28 s`) | **30 Hz** re-cut for `0.56 s` | Localized thin streaks; 30 Hz pattern motion |
| Supernova release (`+0.36 s`) | `SupernovaShow.luau:121`, `NovaInk.luau:16-68` | Full-screen `ScreenGui` (`NovaInk.dome`) | Opaque black `(6,6,8)` + solid white dome + white ground + 320 white + 70 black strokes | Duration halved (`0.06 s -> 0.03 s`) | **0 s** snap on, **30 Hz** re-cut, hard destroy at `+0.42 s` | Part of 0.23 s 3-beat burst (see note below) |
| Supernova release (`+0.42 s`) | `SupernovaShow.luau:122`, `NovaInk.luau:93-128` | Full-screen `ScreenGui` (`NovaInk.burst`) | Opaque pure white `(255,255,255)` + black central blob + 230 black strokes + 44 white rays | Duration halved (`0.05 s -> 0.025 s`) | **0 s** snap on, **30 Hz** re-cut, hard destroy at `+0.47 s` | Part of 0.23 s 3-beat burst |
| Supernova release (`+0.47 s`) | `SupernovaShow.luau:123`, `NovaInk.luau:71-90` | Full-screen `ScreenGui` (`NovaInk.streaks`) | Opaque pure white `(255,255,255)` + 96 vertical black/grey ink streaks | Duration halved (`0.12 s -> 0.06 s`) | **0 s** snap on, **30 Hz** re-cut, hard destroy at `+0.59 s` | Part of 0.23 s 3-beat burst + vertical stripe pattern |
| Supernova whiteout (pulse 3, ~`+2.8 s`) | `SupernovaShow.luau:141`, `MangaFx.luau:126-137` | Full-screen `ScreenGui` (`Manga.fill`) | Pure white `(255,255,255)` full-screen fill | Peak opacity `1.0 -> 0.35` (`1 - Effects.flash(1)`) | `1.10 s` Sine In, `0.45 s` hold, `0.35 s` Quad Out (`1.90 s` total) | 1 slow up-and-down cycle over 1.90 s (~0.5 Hz, single event) |

**Burst-rate note (critical):**
- **Blazing Sun `+0.00 s` to `+0.22 s`:** Dark void (`L=0.001`) -> `Ink.splatter` (dark + saturated red, `0.05 s`) -> `Ink.shards` (bright warm white, `0.06 s`) -> `Manga.groundFlash` (66% black / 34% white, `0.10 s`) -> `FireStorm` (blazing white/yellow + `Brightness=+0.45`). That packs **2 full opposing dark/bright reversals (4 sharp screen-wide luminance edges) into 0.22 s**, plus 30 Hz internal re-cutting of red blobs and white sticks. Note that `ReducedFlashes` halving `Manga.animate` durations (`MangaFx.luau:39`) leaves **5 ms to 50 ms black-void gaps** between the frames (`splatter` ends at `0.025 s`, `shards` starts at `0.055 s`, ends at `0.085 s`, `groundFlash` starts at `0.115 s`, ends at `0.165 s`, `Storm` starts at `0.220 s`), which **adds extra dark-to-bright transitions** instead of reducing them!
- **Supernova `+0.36 s` to `+0.59 s`:** Dark teal void (`L=0.042`) + cyan blast -> `NovaInk.dome` (black/white, `0.06 s`) -> `NovaInk.burst` (inverted white/black, `0.05 s`) -> `NovaInk.streaks` (white/black vertical stripes, `0.12 s`) -> back to dark teal void (`+0.59 s`). Under `ReducedFlashes`, halving each frame's duration (`0.03 s`, `0.025 s`, `0.06 s`) opens dark-void gaps between all three frames, turning 1.5 cycles into **3 full dark-white-dark flashes inside 0.23 s** (~13 Hz burst rate).

---

## 2. Relative Luminance Calculations and Saturated-Red Risk

### 2.1 Formula and Scene Baselines

WCAG 2.1 sRGB linearisation and relative luminance (`tools/test_photosensitivity.luau:281-287`):
- For each channel $c \in [0, 1]$: $c_{\text{lin}} = c / 12.92$ if $c \le 0.04045$, else $((c + 0.055) / 1.055)^{2.4}$.
- Relative luminance: $L = 0.2126 R_{\text{lin}} + 0.7152 G_{\text{lin}} + 0.0722 B_{\text{lin}}$.
- `ColorCorrectionEffect` display-space model (`tools/test_photosensitivity.luau:288-296`):
  1. Brightness and contrast about 0.5: $c' = ((c + B) - 0.5)(1 + C) + 0.5$
  2. Saturation about Rec. 601 luma ($Y = 0.299 R' + 0.587 G' + 0.114 B'$): $c'' = Y + (c' - Y)(1 + S)$
  3. Tint multiply and clamp to $[0, 1]$: $c_{\text{out}} = \text{clamp}(c'' \cdot T, 0, 1)$.

Baselines:
- **Mid-grey `sRGB(128, 128, 128)`:** $c = 128/255 = 0.50196 \rightarrow c_{\text{lin}} = 0.21586 \rightarrow \mathbf{L_0 = 0.21586}$.
- **Bright daylight `sRGB(230, 230, 225)`:** $c = (0.90196, 0.90196, 0.88235) \rightarrow c_{\text{lin}} = (0.79130, 0.79130, 0.75294) \rightarrow \mathbf{L_0 = 0.78853}$.

### 2.2 Worked Arithmetic: Blazing Sun `Duotone` (`VoidStage.luau:15`)

Authored parameters: `Brightness = -0.04`, `Contrast = 0.6`, `Saturation = -1`, `TintColor = (255, 120, 62) / 255 = (1.00000, 0.47059, 0.24314)`.

**A. Authored `Duotone` on mid-grey `(0.50196, 0.50196, 0.50196)`:**
1. Brightness + Contrast: $((0.50196 - 0.04) - 0.5) \times 1.6 + 0.5 = (-0.03804) \times 1.6 + 0.5 = 0.43914$ (all three channels).
2. Saturation (`S = -1`): $1 + S = 0$, so every channel equals luma $Y = 0.43914$.
3. Tint multiply:
   - $R_{\text{out}} = 0.43914 \times 1.00000 = 0.43914 \rightarrow R_{\text{lin}} = 0.16197$
   - $G_{\text{out}} = 0.43914 \times 0.47059 = 0.20665 \rightarrow G_{\text{lin}} = 0.03522$
   - $B_{\text{out}} = 0.43914 \times 0.24314 = 0.10677 \rightarrow B_{\text{lin}} = 0.01111$
4. Relative luminance: $L = 0.2126(0.16197) + 0.7152(0.03522) + 0.0722(0.01111) = \mathbf{0.06042}$.
5. Change: $\Delta L = 0.06042 - 0.21586 = \mathbf{-0.15544}$ (darkens by 15.5% of peak white).

**B. Authored `Duotone` on bright daylight `(0.90196, 0.90196, 0.88235)`:**
1. Brightness + Contrast: $R', G' = ((0.90196 - 0.04) - 0.5) \times 1.6 + 0.5 = 1.07914$; $B' = ((0.88235 - 0.04) - 0.5) \times 1.6 + 0.5 = 1.04776$.
2. Luma: $Y = (0.299 + 0.587)(1.07914) + 0.114(1.04776) = 1.07556$.
3. Tint + clamp: $R_{\text{out}} = \min(1, 1.07556) = 1.00000$ ($R_{\text{lin}} = 1.00000$); $G_{\text{out}} = 0.50615$ ($G_{\text{lin}} = 0.21977$); $B_{\text{out}} = 0.26151$ ($B_{\text{lin}} = 0.05561$).
4. Relative luminance: $L = 0.2126(1) + 0.7152(0.21977) + 0.0722(0.05561) = \mathbf{0.37380}$.
5. Change: $\Delta L = 0.37380 - 0.78853 = \mathbf{-0.41473}$ (darkens by 41.5% of peak white).

**C. Current cap on `Duotone` (`EffectsPreference.luau:118-123`):**
1. Tint darkening: $0.2126(0) + 0.7152(1 - 0.47059) + 0.0722(1 - 0.24314) = 0.43326$.
2. Shift: $|-0.04| + |0.6|/2 + 0.43326 = 0.77326$.
3. `gradeAmplitude`: $(2.4 / 1.055) \times 0.77326 + 0.7 \times |-1| = 1.75912 + 0.70000 = \mathbf{2.45912}$.
4. Share allowed under `LuminanceCap = 0.05`: $0.05 / 2.45912 = \mathbf{0.02033}$ (**2.03%**; **0.71%** with `ReducedFlashes`).
5. Resulting luminance change: $\Delta L = \mathbf{-0.00481}$ on mid-grey and $\mathbf{-0.00768}$ on daylight (worst pixel in the full RGB cube is only $0.02238$). Because `gradeAmplitude` sums independent worst-case channels, it over-estimates `Duotone`'s true worst-pixel delta (`0.60962`) by **4.0x**.

### 2.3 Relative Luminance Delta Table (Grades and Overlays)

| Effect | Capped Today? | Authored $\Delta L$ (Mid-Grey) | Authored $\Delta L$ (Daylight) | Capped $\Delta L$ (Mid-Grey) | Capped $\Delta L$ (Daylight) | Authored Worst-Pixel $\|\Delta L\|$ |
| --- | --- | --- | --- | --- | --- | --- |
| `Duotone` (`BlazingSunShow`) | Yes (2.03%) | `-0.1554` | `-0.4147` | `-0.0048` | `-0.0077` | `0.6096` |
| `Ember` (`BlazingSunShow`) | Yes (2.60%) | `-0.1979` | `-0.4657` | `-0.0081` | `-0.0119` | `0.5896` |
| `TealVoid` (`SupernovaShow`) | Yes (5.98%) | `-0.0929` | `-0.1462` | `-0.0064` | `-0.0082` | `0.1952` |
| `White` (unused grade) | Yes (1.56%) | `+0.7841` | `+0.2115` | `+0.0148` | `+0.0286` | `0.9820` |
| `FireStorm` grade peak (`B=+0.45`) | **No** (100%; `B=+0.15` reduced) | `+0.7841` (`+0.2625` red.) | `+0.2115` (`+0.2115` red.) | Same (uncapped) | Same (uncapped) | `0.8613` (`0.4874` red.) |
| `Fx.flash` dark ball (`Sun` / `Nova`) | Yes (opacity 0.05) | `-0.0158` / `-0.0138` | `-0.0719` / `-0.0676` (sRGB blend; `<= 0.05` in linear 3D blend) | Same (already capped) | Same (already capped) | `0.05` (linear) / `0.09` (sRGB) |
| `Screen.frame` (unused, 6 layers) | Yes (`0.022` stacked) | `-0.0098` | `-0.0378` | Same (already capped) | Same (already capped) | `<= 0.05` |
| `Stage.void` Sun `(4,2,2)` / Nova `(14,64,70)` | **No** | `-0.2151` / `-0.1738` | `-0.7878` / `-0.7465` | Same (uncapped) | Same (uncapped) | `0.9993` / `0.9580` |
| `Ink.splatter` (`(6,6,8)` + red `(222,18,10)`) | **No** | `-0.2140` (bg) / `-0.0560` (red) | `-0.7867` (bg) / `-0.6287` (red) | Same (uncapped) | Same (uncapped) | `0.9981` (vs white) |
| `Ink.shards` (`(250,232,214)` at 70% + white) | **No** | `+0.3794` (bg) to `+0.7841` (core) | `+0.0278` to `+0.2115` | Same (uncapped) | Same (uncapped) | `+0.999` (over black void) |
| `Manga.groundFlash` (66% black / 34% white) | **No** | `+0.129` mean (`-0.214` top, `+0.784` bottom) | `-0.443` mean (`-0.787` top, `+0.211` bottom) | Same (uncapped) | Same (uncapped) | `0.999` (per region) |
| `Canvas.wash` (yellow -> orange -> crimson) | **No** (50% op. reduced) | `+0.6011` / `+0.2158` / `-0.0740` | `+0.0284` / `-0.3569` / `-0.6467` | Same (`+0.086` / `-0.215` orange red.) | Same | `+0.816` (over black void) |
| `Canvas.sunFrame` (`(165,70,12)` + yellow disc) | **No** | `-0.0918` (bg) / `+0.3948` (disc) | `-0.6645` (bg) / `-0.1779` (disc) | Same (uncapped) | Same (uncapped) | `+0.610` (disc over void) |
| `NovaInk.dome` / `burst` / `streaks` | **No** | Large B/W swings (`L=0.002` to `L=1.000`) | Large B/W swings (`-0.787` to `+0.211`) | Same (uncapped) | Same (uncapped) | `0.998` |
| `Manga.fill` whiteout (`(255,255,255)`) | **No** (35% op. reduced) | `+0.7841` (`+0.1991` red.) | `+0.2115` (`+0.0707` red.) | Same (`+0.958` over teal void; `+0.163` red.) | Same | `+0.999` |

### 2.4 Saturated-Red Transition Flags (WCAG 2.3.1 Red-Flash Definition)

WCAG 2.1 defines a **saturated red** state as $R / (R + G + B) \ge 0.8$ (using linearised RGB components; also checked under sRGB gamma 2.2), and flags opposing transitions where $(R - G - B) \times 320$ (floored at 0) changes by more than **20** across more than 25% of the visual field at $> 3$ flashes/s.

| Effect & Colour | Source (`path:line`) | Linearised $R/(R+G+B)$ | $(R_{\text{lin}} - G_{\text{lin}} - B_{\text{lin}}) \times 320$ | Saturated-Red Status |
| --- | --- | --- | --- | --- |
| **`Ink.splatter` blood-red drops `rgb(222,18,10)`** | `InkFrames.luau:31` | **0.988** (sRGB 0.888) | **230.8** (11.5x threshold) | **HIGH RISK.** 80 large blobs cover most of the screen and re-cut at 30 Hz on black, immediately followed by bright `Ink.shards`. |
| **`Ink.shards` red sticks `rgb(225,40,20)`** | `InkFrames.luau:63` | **0.964** | **231.9** | **MODERATE RISK.** 12 of 48 sticks are saturated red (smaller area than splatter, still re-cutting at 30 Hz). |
| **`Canvas.wash` crimson stop `rgb(200,45,12)`** | `FireCanvas.luau:66` | **0.951** | **175.3** | **FLAGGED.** Right third of full-screen gradient snaps in at 100% opacity, then fades out once (not repeating). |
| **`Canvas.emerge` silhouette `rgb(120,14,6)`** | `FireCanvas.luau:43` | **0.968** | **58.1** | **FLAGGED.** Crosses threshold on character silhouette pixels, but occupies `< 25%` of screen and holds 0.30 s without oscillating. |
| **`Canvas.sunFrame` backdrop `rgb(165,70,12)`** | `FireCanvas.luau:77` | **0.853** | **99.6** | **FLAGGED.** Full-screen snap on at `+3.12 s`, hard destroy at `+3.54 s` (single beat, not >3 Hz). |
| **`Stage.tint` eyes void `rgb(96,26,10)`** | `BlazingSunShow.luau:135` | **0.897** | **33.2** | **FLAGGED.** Covers whole background over `0.05 s`, then holds 1.90 s before darkening (not >3 Hz, but `0.05 s` is an abrupt red snap). |
| **`Duotone` at 100% authored** | `VoidStage.luau:15` | **0.778–0.796** | **37.0–231.9** | **BORDERLINE.** Sits right under 0.80 because `Saturation = -1` converts all scene pixels to orange `(255,120,62)`. At 65% strength, neutral/daylight drops to `0.60–0.61` (safely below 0.80). |
| **`Ember` at 100% authored** | `VoidStage.luau:16` | **0.566–0.629** (neutral); **0.861** (warm stone) | **2.3–87.5** | **LOW RISK on neutral/void**, but pushes existing warm/red walls (`Stage.tint` `(96,26,10)`) deeper past 0.80. Single slow transition, not a flash. |
| **`TealVoid` / `Supernova` overlays** | `VoidStage.luau:14`, `NovaInk.luau` | **0.038–0.333** | **0.0** | **NO RED-FLASH RISK.** Pure cyan, teal, black, and white. |


---

## 3. Published Thresholds

### 3.1 Standards and Thresholds Compared

| Standard / Tool | URL | General Flash Threshold | Red Flash Threshold | Pattern / Extra Rules |
| --- | --- | --- | --- | --- |
| **WCAG 2.1 SC 2.3.1** (Three Flashes or Below Threshold, Level A) | https://www.w3.org/TR/WCAG21/#three-flashes-or-below-threshold (definitions: https://www.w3.org/TR/WCAG21/#dfn-general-flash-and-red-flash-thresholds) | **> 3 flashes in any 1 s window**, where a flash is a pair of opposing relative luminance changes of **>= 0.10** (darker state < `0.80`) across **> 25% of any 10-degree visual field** (~`0.006 sr`, `341 x 256 px` at reference viewing). | **> 3 flashes in any 1 s window** with a saturated red state ($R_{\text{lin}} / (R_{\text{lin}} + G_{\text{lin}} + B_{\text{lin}}) \ge 0.80$) and $(R_{\text{lin}} - G_{\text{lin}} - B_{\text{lin}}) \times 320$ changing by **> 20** across **> 25% of a 10-degree field**. | Applies to all content on screen; <= 3 flashes/s passes SC 2.3.1 regardless of luminance delta. |
| **ITU-R BT.1702** (BT.1702-3, Nov 2023) | https://www.itu.int/rec/R-REC-BT.1702 (English landing page: https://www.itu.int/rec/R-REC-BT.1702/en) | **> 3 flashes in any 1 s window** with opposing luminance change **>= 20 cd/m^2** (darker state < `160 cd/m^2`, ~10% of 200 cd/m^2 SDR peak) across **> 25% of screen area**. Isolated 1, 2, or 3 flashes are allowed; at 60 fps, flash leading edges >= 10 frames apart stay at or below 3 Hz. | Transitions to or from saturated red (> 3 Hz, > 25% screen area) are flagged even when luminance delta is under 20 cd/m^2. | Flags high-contrast regular stripe patterns (**> 5 light-dark stripe pairs**, > 25% area, > 20 cd/m^2 contrast). |
| **Ofcom Broadcasting Code** (Section 2, Rule 2.12 & Guidance Note on Flashing Images and Regular Patterns) | https://www.ofcom.org.uk (Rule 2.12 and guidance content verified via search; direct PDF deep link unverified in this run) | Same technical core as ITU-R BT.1702: **> 3 flashes/s**, **>= 20 cd/m^2** opposing luminance delta (darker < `160 cd/m^2`), **> 25% screen area**. | Any flash involving saturated red is treated as potentially harmful regardless of luminance delta. | Notes heightened seizure risk when flashing sequences persist **> 5 seconds**; requires warnings only when editing out is not reasonably practicable. |
| **Harding FPA** (Harding Flash and Pattern Analyser) | https://www.hardingfpa.com | Automated broadcast test enforcing ITU-R BT.1702 / Ofcom limits (**> 3 flashes/s**, **> 25% screen area**, **>= 20 cd/m^2** luminance delta). | Enforces ITU-R BT.1702 / Ofcom saturated-red flash failure rules frame by frame. | Automated **spatial pattern** check flags > 5 high-contrast parallel stripe pairs (static or moving) and dense high-contrast hatching. |
| **Asura's Path standing rule** (`src/shared/EffectsPreference.luau:25-26`) | Local repo policy | `LuminanceCap = 0.05` (half of WCAG's 0.10) and `MinRamp = 0.35 s` (one full rise+fall cycle >= `0.70 s`, or `<= 1.43 Hz`). | No explicit red-ratio cap in code today. | Applies to all rapid flashes, pulses, and overlays; currently misapplied to slow one-way mood grades. |

### 3.2 Which Rule Applies to Each Effect

Under WCAG 2.3.1, ITU-R BT.1702, Ofcom, and Harding FPA, **a slow single ramp that does not reverse more than three times in any 1-second window is not a flash under the general flash rule**. The table below maps each effect from Section 1 to the specific published rule that governs it.

| Effect | Source (`path:line`) | General Flash Rule (WCAG / BT.1702 / Ofcom) | Red Flash Rule | Pattern / Standing-Rule Finding |
| --- | --- | --- | --- | --- |
| **`Duotone` grade** | `BlazingSunShow.luau:70`, `VoidStage.luau:15` | **Not a flash.** Single 1-way ease holding ~8.6 s (0 opposing pairs/s). | **Borderline at 100%** (red ratio `0.778–0.796`, right below `0.80`). Safe at <= 68.6% (`0.62–0.63`). | Authored `0.04 s` duration is an abrupt snap; `MinRamp` already softens it. |
| **`Ember` grade** | `BlazingSunShow.luau:137`, `VoidStage.luau:16` | **Not a flash.** Single 1-way ease holding 5.05 s (0 opposing pairs/s). | **Not a flash** on a single slow settle; pushes red void walls (`rgb(96,26,10)`) deeper above `0.80`. | Authored `0.05 s` duration is an abrupt snap; `MinRamp` already softens it. |
| **`TealVoid` grade** | `SupernovaShow.luau:55`, `VoidStage.luau:14` | **Not a flash.** Single 1-way ease holding 7.5–9.1 s (0 opposing pairs/s). | **None.** Pure cyan/teal (`red ratio <= 0.20`). | Authored `0.30 s` is just below `MinRamp = 0.35 s`. |
| **`Neutral` grade ease-outs** | `BlazingSunShow.luau:152`, `SupernovaShow.luau:144` | **Not a flash.** Single 1-way ease back to neutral (`>= 0.35 s`). | **None.** | Compliant today. |
| **`Fx.flash` dark ball** | `BlazingSunShow.luau:113`, `SupernovaShow.luau:110`, `SkillFx.luau:132-143` | **Passes.** Single slow cycle (`0.70–0.77 s`, ~1.3–1.4 Hz), linear `|\Delta L| <= 0.05` (half of WCAG `0.10`). | **None.** Darkened 80%, non-red. | Compliant today. |
| **`Stage.bloom`** | `BlazingSunShow.luau:69`, `SupernovaShow.luau:54,103`, `VoidStage.luau:137-143` | **Not a flash while ramping in (`0.40–0.60 s`).** Sustained glow, 0 pairs/s. | **None** directly (amplifies bright emissives). | **Defect:** Hard-destroyed on cleanup (`VoidStage.luau:138`) instead of easing to `0`; `SupernovaShow.luau:103` skips `Comfort.flash`. |
| **`Stage.void` Neon box + `Atmosphere` zero** | `BlazingSunShow.luau:76`, `SupernovaShow.luau:52`, `VoidStage.luau:50-123` | **Not a >3 Hz flash** (single step at startup, single step at finish). | **None** (`rgb(4,2,2)` and `rgb(14,64,70)` are dark/teal). | **Defect:** `0 s` full-screen luminance drop (`-0.788` in daylight) and `0 s` restore at Blazing Sun `FINISH` (`BlazingSunShow.luau:150`) violate `MinRamp`. |
| **`Stage.tint` void walls** | `BlazingSunShow.luau:135,146`, `VoidStage.luau:125-127` | **Not a >3 Hz flash** (holds 1.90 s between shifts). | **Enters saturated red** (`rgb(96,26,10)`, ratio `0.897`, score `33.2`) over a `0.05 s` full-screen snap. | **Defect:** `0.05 s` snap + saturated red right after `Canvas.sunFrame` (see 3.3). |
| **`Manga.boom` bubble** | `BlazingSunShow.luau:72`, `MangaFx.luau:85-104` | **Passes WCAG/BT.1702** (single 0.51 s beat, ~19% screen area < 25% limit). | **None.** White/black. | **Defect:** `0.08 s` Back pop-in, `0 s` destroy, ignores `ReducedFlashes`. |
| **`Manga.streaks`** | `SupernovaShow.luau:69`, `MangaFx.luau:107-123` | **Likely below 25% area** (thin translucent teal streaks; unverified in Studio). | **None.** Teal. | **Defect:** Re-cuts at **30 Hz** (`MangaFx.luau:44`), violating the `<= 3 Hz` pattern-change limit. |
| **`Ink.splatter`** | `BlazingSunShow.luau:117`, `InkFrames.luau:26-50` | **FAILS burst limit** as beat 1 of a 4-beat, `0.22 s` full-screen burst (~9–13 Hz local rate). | **HIGH RISK — FAILS WCAG/BT.1702/Ofcom/Harding red flash.** 80 blobs of `rgb(222,18,10)` (ratio `0.988`, score `230.8` = 11.5x WCAG limit) re-cut at **30 Hz**. | **Defect:** `0 s` snap, 30 Hz re-cut, and `ReducedFlashes` halving (`MangaFx.luau:39`) inserts a `0.030 s` black gap that adds flashes. |
| **`Ink.shards`** | `BlazingSunShow.luau:118`, `InkFrames.luau:53-79` | **FAILS burst limit** as beat 2 of the `0.22 s` burst (`\Delta L` up to `+0.999` over black void). | **MODERATE RISK.** 12 of 48 sticks are saturated red (`rgb(225,40,20)`, ratio `0.964`, score `231.9`) re-cutting at **30 Hz**. | **Defect:** `0 s` snap, 30 Hz re-cut, `ReducedFlashes` gap bug. |
| **`Manga.groundFlash`** | `BlazingSunShow.luau:119`, `MangaFx.luau:65-82` | **FAILS burst limit** as beat 3 of the `0.22 s` burst (full-screen 66% black / 34% pure white, `|\Delta L| = 0.999`). | **None.** Black/white. | **Defect:** `0 s` snap, 30 Hz re-cut, `ReducedFlashes` gap bug. |
| **`FireStorm` (`Storm.engulf`)** | `BlazingSunShow.luau:120`, `FireStorm.luau:57-111` | **FAILS burst limit** at `+0.22 s` (`0 s` snap to `B=+0.45`, `\Delta L = +0.784` mid-grey / `+0.999` void); cooling tail (`2.45 s`) is slow and not a flash. | **Low** on the grade (`TintColor` near white/yellow), **moderate** on crimson smoke/puffs (not oscillating >3 Hz). | **Defect:** `0 s` snap on (`FireStorm.luau:101-104`), `0 s` hard destroy at `+2.67 s` (`FireStorm.luau:110`), sparks jump at 12 Hz (`FireStorm.luau:85`). |
| **`Canvas.emerge`** | `BlazingSunShow.luau:121`, `FireCanvas.luau:35-56` | **Passes** (single `0.30 s` hold, silhouette `< 25%` screen area). | **Flagged colour** (`rgb(120,14,6)`, ratio `0.968`, score `58.1`), but `< 25%` area and non-oscillating. | **Defect:** `0 s` snap on/off; `FireCanvas.luau:54` tweens `BackgroundTransparency` from `1` to `1` (no-op). |
| **`Canvas.wash`** | `BlazingSunShow.luau:122`, `FireCanvas.luau:59-70` | **Not a >3 Hz flash alone** (single `0.45 s` fade out), but snaps on at `0 s` directly on top of `FireStorm`'s `0 s` destroy (`+2.67 s`). | **Flagged.** Right third is `rgb(200,45,12)` (ratio `0.951`, score `175.3`), full height, `0 s` snap on. | **Defect:** `0 s` snap on (`FireCanvas.luau:64`); chains into `Canvas.sunFrame` within `0.45 s`. |
| **`Canvas.sunFrame`** | `BlazingSunShow.luau:123`, `FireCanvas.luau:73-95` | **Not a >3 Hz flash alone** (single `0.42 s` beat), but snaps on (`+3.12 s`) and snaps off (`+3.54 s`). | **Flagged.** Full-screen `rgb(165,70,12)` (ratio `0.853`, score `99.6`), `0 s` snap on/off. | **Defect:** `0 s` snap on and hard destroy from `0.7` opacity (`FireCanvas.luau:93-94`). |
| **`NovaInk.dome` / `burst` / `streaks`** | `SupernovaShow.luau:121-123`, `NovaInk.luau:16-128` | **FAILS WCAG/BT.1702/Ofcom/Harding.** Three full-screen black/white inversions (`\Delta L = 0.998`) inside `0.23 s`; under `ReducedFlashes`, gaps turn this into **3 full dark-white-dark flashes in `0.23 s`** (~13 Hz burst). | **None.** Pure black/white. | **FAILS Harding/BT.1702 spatial pattern rule:** `NovaInk.streaks` draws 96 vertical high-contrast black/white stripes (limit is 5 pairs); `dome` and `burst` draw 230–320 dense strokes re-cutting at **30 Hz**. |
| **`Manga.fill` whiteout** | `SupernovaShow.luau:141`, `MangaFx.luau:126-137` | **Not a flash.** Single slow cycle (`1.10 s` Sine In, `0.45 s` hold, `0.35 s` Quad Out; `1.90 s` total, ~0.5 Hz). | **None.** Pure white. | Exceeds `LuminanceCap = 0.05` (`+0.958` over teal void; `+0.163` under `ReducedFlashes`), though slow and non-reversing. |

### 3.3 Where the Red-Flash Rule Could Still Apply

Even when slow scene grades are separated from rapid flashes, the WCAG / ITU-R BT.1702 / Ofcom red-flash rule still applies in three concrete places:

1. **Blazing Sun release burst (`+0.00 s` to `+0.22 s`):** `Ink.splatter` (`InkFrames.luau:31`, `rgb(222,18,10)`, ratio `0.988`, score `230.8`) and `Ink.shards` (`InkFrames.luau:63`, `rgb(225,40,20)`, ratio `0.964`, score `231.9`) re-cut at 30 Hz and alternate against opaque black and warm white inside 0.22 s. This is the highest photosensitive-seizure risk in the project and must be fixed regardless of any mood-grade change.
2. **Back-to-back red overlays inside one 1-second window (`+2.67 s` to `+3.55 s`):** `Canvas.wash` (`+2.67 s`, crimson stop score `175.3`), `Canvas.sunFrame` (`+3.12 s`, full-screen orange-red score `99.6`, hard-cut off at `+3.54 s`), and `Stage.tint` (`+3.55 s`, `rgb(96,26,10)`, score `33.2` over `0.05 s`) stack three saturated-red screen edges inside `0.88 s`. Replacing their 0 s snaps with eased fades and pulling their colours below the `0.80` red ratio removes this chain risk.
3. **Full-strength `Duotone` (`100%`) or overlapping casts:** Authored `Duotone` sits at linearised red ratio `0.778–0.796` (one step from `0.80`). If `Duotone` ran at 100% and a player interrupted or re-cast rapidly, or cast inside a red-lit area, it could produce saturated-red transitions. Capping mood grades at `MoodLuminanceCap = 0.55` drops `Duotone` to `68.6%` (`red ratio 0.62–0.63`), and enforcing a `1.0 s` minimum hold between opposing mood shifts keeps any red shift far below 3 Hz.


---

## 4. Recommended Settings

### 4.1 Two-Tier Budget in `src/shared/EffectsPreference.luau`

**Recommendation:** Split `src/shared/EffectsPreference.luau` into two tiers instead of raising `LuminanceCap` globally.

1. **Tier 1 — Flashes, pulses, and transient overlays (keep unchanged):**
   - `Effects.LuminanceCap = 0.05` (`src/shared/EffectsPreference.luau:25`)
   - `Effects.MinRamp = 0.35` (`src/shared/EffectsPreference.luau:26`)
   - `Effects.Steepest = 2.4 / 1.055` (`src/shared/EffectsPreference.luau:27`)
   - `Effects.FlashFloor = 0.35` (`src/shared/EffectsPreference.luau:19`)
   - `Effects.gradeAmplitude(grade)` (`src/shared/EffectsPreference.luau:118-123`) stays unchanged for `Screen.pulse`.
   - Applies to: `Screen.pulse`, `Screen.frame`, `Fx.flash`, and all transient impact overlays (`InkFrames`, `NovaInk`, `Manga.groundFlash`, `Manga.boom`, `Manga.streaks`).

2. **Tier 2 — Slow, non-reversing scene mood grades and dissolves (add):**
   - `Effects.MoodLuminanceCap = 0.55` — maximum worst-pixel modelled $|\Delta L|$ allowed for `Screen.settle` and slow full-screen dissolves (`Manga.fill`, `FireStorm` sustained grade).
   - `Effects.MoodMinRamp = 0.40` — shortest ramp in seconds for any mood-tier transition (keeps any rise-and-fall cycle `>= 0.80 s`, or `<= 1.25 Hz`, and eliminates `0.04 s` / `0.05 s` snaps).
   - `Effects.MoodMinHold = 1.0` — minimum seconds before a mood grade may reverse luminance direction (caps opposing transitions at `<= 0.5` pairs/s, 6x below WCAG's 3 flashes/s limit).
   - `Effects.MoodRedCeiling = 0.75` — maximum linearised red ratio $R_{\text{lin}} / (R_{\text{lin}} + G_{\text{lin}} + B_{\text{lin}})$ on neutral/daylight probes after grading (keeps every mood grade below WCAG's `0.80` saturated-red definition).
   - `Effects.MinRecut = 0.35` — shortest interval between geometry re-cuts in `Manga.animate` and any 2D overlay (`<= 2.86 Hz`, matching `MinRamp` and replacing `task.wait(1 / 30)`).
   - Add `Effects.moodDelta(grade)` (evaluates worst-pixel $|\Delta L|$ and neutral/daylight red ratio using the exact display-space model in `tools/test_photosensitivity.luau:281-314` over a compact probe grid) and scale `Screen.settle` to the largest share `<= 1` whose modelled delta fits within the mood room (`<= Effects.MoodLuminanceCap`) and whose red ratio stays `<= Effects.MoodRedCeiling`, then multiply by `Effects.flash(1)` (`0.35` under `ReducedFlashes`).

**Rule in plain English:** A transient flash, pulse, or impact overlay may move pixel luminance by at most `0.05` over `>= 0.35 s`. A slow scene mood grade or dissolve may move worst-pixel luminance by up to `0.55` only when its ramp lasts `>= 0.40 s`, it does not reverse direction within `1.0 s`, and it keeps neutral/daylight linearised red ratio `<= 0.75`.

- **Reason:** Under WCAG 2.3.1, ITU-R BT.1702, Ofcom, and Harding FPA, a single slow eased colour grade is not a flash. Using the exact display-space model removes `gradeAmplitude`'s 3x to 4x over-estimation while keeping the strict `0.05` cap on everything that pulses or flashes.
- **Cost:** Adds 5 constants and one small probe helper (~40 lines) to `EffectsPreference.luau`, separates mood-grade room tracking from flash-overlay room tracking in `ImpactFrame.luau:38-95`, and updates 5 budget assertions in `tools/test_photosensitivity.luau`.

### 4.2 Authored Look Kept Per Effect

| Effect | Tier | Share Kept Today (Default) | Recommended Share Kept (Default / `ReducedFlashes`) | Modelled $\Delta L$ (Mid-Grey / Daylight / Worst Pixel) | Linearised Red Ratio (Mid / Day) |
| --- | --- | --- | --- | --- | --- |
| **`Duotone`** (`BlazingSunShow`) | Mood (`settle`) | 2.03% | **68.6%** / **24.0%** (`B=-0.027, C=0.412, S=-0.686, Tint=(255,162,123)`) | `-0.1234` / `-0.2861` / `0.5500` | `0.620` / `0.629` (safe `< 0.75`) |
| **`Ember`** (`BlazingSunShow`) | Mood (`settle`) | 2.60% | **90.7%** / **31.7%** (`B=-0.181, C=0.499, S=-0.272, Tint=(255,178,133)`) | `-0.1897` / `-0.4279` / `0.5500` | `0.550` / `0.597` (safe `< 0.75`) |
| **`TealVoid`** (`SupernovaShow`) | Mood (`settle`) | 5.98% | **100.0%** / **35.0%** (full authored values) | `-0.0929` / `-0.1462` / `0.1952` | `0.200` / `0.195` (zero red risk) |
| **`White`** (unused grade, via `settle`) | Mood (`settle`) | 1.56% | **36.7%** / **12.8%** (`B=0.367, C=-0.073, S=-0.367`) | `+0.4609` / `+0.2115` / `0.5500` | `0.333` / `0.333` |
| **`White`** (unused grade, via `pulse`) | Flash (`pulse`) | 1.56% | **1.56%** / **0.55%** (unchanged) | `+0.0148` / `+0.0286` / `<= 0.05` | `0.333` / `0.333` |
| **`FireStorm` grade** (routed to mood) | Mood (`settle`) | 100% (uncapped) | **54.7%** / **19.1%** peak (`B=+0.246, C=+0.301, S=+0.191`), `0.40 s` ease in/out | `+0.4114` / `+0.2115` / `0.5500` | `0.347` / `0.333` |
| **`Manga.fill` whiteout** (`SupernovaShow`) | Mood dissolve | 100% (uncapped) | **73.7%** peak opacity (`Transparency = 0.263`) / **25.8%** reduced, `>= 0.40 s` legs | `+0.5500` over teal void | `0.333` / `0.333` |
| **`Fx.flash` dark ball** (`Sun` / `Nova`) | Flash | 100% of cap (0.05) | **Unchanged** (peak opacity `0.05` / `0.0175` reduced, `>= 0.35 s` legs) | `-0.0158` / `-0.0719` (`<= 0.05` linear) | Non-red |
| **`Screen.frame`** (unused) | Flash | 100% of cap (0.05) | **Unchanged** (stacked opacity `0.022` / `0.0077` reduced, `>= 0.35 s` legs) | `<= 0.05` worst pixel | Ink-dark |
| **`InkFrames` / `NovaInk` / `Manga.groundFlash`** | Flash | 100% (uncapped defect) | **Capped to flash tier** (`<= 0.022` stacked ink opacity, `>= 0.35 s` single eased envelope, no 30 Hz re-cut) | `<= 0.05` worst pixel | Non-red (`< 0.75`) |

### 4.3 Changes to `tools/test_photosensitivity.luau`

**Checks that WOULD change (5 existing assertions):**

| Check ID (`path:line`) | Current Assertion | New Assertion | Reason |
| --- | --- | --- | --- |
| **`A-04`** (`tools/test_photosensitivity.luau:413`) | `peak <= CAP + EPS` (`0.05`) for `Screen.settle` | `peak <= MOOD_CAP + EPS` (`0.55`) and `redRatio <= 0.75` for `Screen.settle` | Moves slow one-way `settle` grades to the mood tier while enforcing the red ceiling. |
| **`A-10`** (`tools/test_photosensitivity.luau:494`) | `peak <= CAP + EPS` (`0.05`) for overlapping `settle`s | `peak <= MOOD_CAP + EPS` (`0.55`) for overlapping `settle`s | Keeps overlapping mood settles sharing one `0.55` cap so two casts cannot double it. |
| **`A-12`** (`tools/test_photosensitivity.luau:530`) | `peak <= CAP + EPS` (`0.05`) for Blazing Sun `settle` sequence | `peak <= MOOD_CAP + EPS` (`0.55`) and `peak >= 0.45` | Allows `Duotone`/`Ember` to recover look and prevents a future change from re-crushing them. |
| **`A-13`** (`tools/test_photosensitivity.luau:541`) | `peak <= CAP + EPS` (`0.05`) for Supernova `settle` sequence | `peak <= MOOD_CAP + EPS` (`0.55`) and `peak >= 0.15` | Allows `TealVoid` (`0.1952`) at 100% authored strength and confirms it remains visible. |
| **`B-14`** (`tools/test_photosensitivity.luau:734-741`) | `base + STEEP * stack <= CAP + EPS` (`0.05`) with `Screen.settle(..., White, 0)` | Split into two checks: (1) `Screen.pulse(..., White, 1, 0.4)` + `Screen.frame` stays `<= 0.05` (`CAP`), and (2) `Screen.settle(..., White, 0)` + `Screen.frame` keeps `base <= 0.55` and `STEEP * stack <= 0.05`. | Mood grades and flash overlays hold separate budgets, while a pulse and a frame still share `0.05`. |

**New checks to ADD in `tools/test_photosensitivity.luau`:**
- **`P-06`:** Verify `Effects.MoodLuminanceCap == 0.55`, `Effects.MoodMinRamp >= 0.40`, `Effects.MoodMinHold >= 1.0`, `Effects.MoodRedCeiling <= 0.75`, and `Effects.MinRecut >= 1 / 3`.
- **`A-14`:** Verify rapid reversal cooldown (`Screen.settle` reversing direction within `< 1.0 s` defers or clamps to `MoodMinHold`).
- **Section `F` (uncapped showcase controllers):** Run `Manga.animate`, `InkFrames`, `NovaInk`, `MangaFx`, `FireStorm`, `FireCanvas`, `VoidStage.void`/`tint`/`bloom`, and `Manga.fill` under the same virtual clock to assert zero 0 s snaps, zero `> 3 Hz` re-cuts, no saturated red (`>= 0.80`) on full-screen overlays, and `<= 5` high-contrast stripe pairs.

**Safety-critical checks that MUST NOT change (keep exact thresholds):**
- **`P-01` to `P-05`** (`tools/test_photosensitivity.luau:368-386`): `LuminanceCap == 0.05`, `MinRamp >= 1/3 s`, `Neutral == 0`, `gradeAmplitude` never understating modelled luminance, and `FlashFloor` in `(0, 1)`.
- **`A-01`, `A-02`, `A-03`, `A-05`, `A-06`, `A-07`, `A-08`, `A-09`, `A-11`** (`tools/test_photosensitivity.luau:397-511`): no direct channel writes, smooth eased ramps `>= 1/3 s` (never relaxed), `ReducedFlashes` scaling all 4 channels by `FlashFloor`, `Screen.pulse` capped at `0.05` even when two pulses overlap, and clean eased fade-out when a cast ends.
- **`B-00` to `B-13`** (`tools/test_photosensitivity.luau:624-727`): no full-viewport bright layer, no opaque layer `>= 0.5`, no white visible layer, ink-dark colours (`L <= 0.06`), stacked `STEEP * stack <= 0.05`, zero geometry rebuilds, `<= 3` pattern changes/s, starts/ends clear on one eased envelope `>= 1/3 s`, `ReducedFlashes` scaling, and eased teardown on interrupt.
- **`C-01` to `C-05`** (`tools/test_photosensitivity.luau:791-795`): `Fx.flash` creates no `Light`, never uses `Neon` or bright colour, caps opacity at `0.05` (`0.0175` reduced), and eases `>= 1/3 s`.
- **`D-01` to `D-04`** (`tools/test_photosensitivity.luau:854-857`): `Fx.lightning` re-cuts `<= 3` times/s, holds steady brightness, and hides cleanly.
- **`E-01` to `E-05` and `Z-01`** (`tools/test_photosensitivity.luau:944-996`): exported signatures, palettes, call-site arity, `FireCanvas` silhouette compatibility, and zero runtime callback errors.

### 4.4 Defects and Smallest Fixes for Every Uncapped Effect (Section 1.2)

Each item below is a concrete defect because it bypasses `EffectsPreference` today. Give one minimal fix per defect.

| # | Defect & Location (`path:line`) | Quoted Code Line | Smallest Fix | Visual Cost |
| --- | --- | --- | --- | --- |
| 1 | **`Manga.animate` re-cuts at 30 Hz and creates black-void flash gaps under `ReducedFlashes`** (`src/client/Controllers/MangaFx.luau:39,44`) | `if Effects.reducedFlashes() then seconds *= 0.5 end` / `task.wait(1 / 30)` | Remove the `seconds *= 0.5` duration halving (scale opacity instead via `Effects.flash(1)`), replace `task.wait(1 / 30)` with `task.wait(Effects.MinRecut)` (`0.35 s`, so short overlays draw once and never re-cut), and wrap every `animate` GUI in an eased fade-in and fade-out of `>= Effects.MinRamp`. | Removes jittery smear redraws; stops `ReducedFlashes` from making strobes worse. |
| 2 | **`Ink.splatter` 0 s snap + 80 saturated blood-red blobs re-cutting at 30 Hz** (`src/client/Controllers/InkFrames.luau:29-39`, `src/client/Controllers/BlazingSunShow.luau:117`) | `for n = 1, 80 do drops[n] = Manga.blob(back, rgb(222, 18, 10)) end` | Replace the `0.05 s` opaque snap with a single `Screen.frame`-style faint ink wash (`<= 0.022` stacked opacity, `>= 0.35 s` eased in/out, no opaque `back` fill) and shift drops to warm ember `rgb(220, 125, 40)` (red ratio `0.76`, or darkened ink `<= 0.06` luminance). Remove the `0.055 s` / `0.115 s` rapid frame chain in `BlazingSunShow.luau:117-119` so only one release overlay runs at a time. | Loses the 3-frame hard-cut anime strobe; keeps a readable starburst silhouette cue. |
| 3 | **`Ink.shards` 0 s bright white snap + saturated red sticks** (`src/client/Controllers/InkFrames.luau:57-63`, `src/client/Controllers/BlazingSunShow.luau:118`) | `local back = full(gui, rgb(250, 232, 214))` / `rgb(225, 40, 20)` | Fold into the single eased release overlay (or drop the opaque bright `back` and glow discs, cap stick opacity under `LuminanceCap`, replace `rgb(225, 40, 20)` with amber `rgb(230, 145, 50)`, and ramp `>= 0.35 s`). | Removes the bright white spike between `splatter` and `groundFlash`. |
| 4 | **`Manga.groundFlash` 0 s full-screen black/white split snap** (`src/client/Controllers/MangaFx.luau:68-74`, `src/client/Controllers/BlazingSunShow.luau:119`) | `local back = box(gui, INK)` / `local band = box(back, WHITE)` | Remove from the `0.22 s` burst chain or convert to a faint ink silhouette band capped at `LuminanceCap / Steepest` (`0.022` opacity) with `>= 0.35 s` eased rise and fall. | Eliminates the 3rd full-screen hard cut inside `0.22 s`. |
| 5 | **`FireStorm` (`Storm.engulf`) 0 s `Brightness = +0.45` snap, 0 s destroy, and 12 Hz sparks** (`src/client/Controllers/FireStorm.luau:59-61,85,101-110`) | `grade.Brightness = blowout * heat` / `local seed = n * 13.7 + math.floor(t * 12 + n) * 0.37` / `grade:Destroy()` | Route `FireStorm`'s `ColorCorrectionEffect` through `Screen.grade` / `Screen.settle` (mood tier: capped at `0.55` worst-pixel $\Delta L$, i.e. `54.7%` peak, eased in over `0.40 s` and eased out over `0.40 s` instead of `grade:Destroy()`), fade `blur.Size` and puff/spark `Transparency` over `0.40 s` at both ends, and change `math.floor(t * 12 + n)` to smooth continuous `t * 2` motion so sparks drift instead of jumping at 12 Hz. | Slightly softer opening frame (`0.40 s` bloom into fire); keeps the full 3D firestorm body and cooling arc. |
| 6 | **`Canvas.emerge` 0 s snap + broken no-op fade tween** (`src/client/Controllers/FireCanvas.luau:41-55`) | `layer.Size, layer.BackgroundTransparency = UDim2.fromScale(1, 1), 1` / `Kit.tween(trove, layer, seconds, { BackgroundTransparency = 1 })` | Capture the `ViewportFrame` returned by `Screen.silhouette` (`line 43`) and tween `viewport.ImageTransparency` (starting at `1`) and the eye frames' `BackgroundTransparency` in over `0.35 s` and out over `0.35 s` (extending the `0.30 s` window in `BlazingSunShow.luau:121` to `0.70 s` inside the `2.45 s` storm), and shift tint from `rgb(120, 14, 6)` (`0.968`) to `rgb(110, 58, 22)` (`0.756`, or `rgb(100, 60, 25)` `< 0.75`). | Silhouette fades smoothly through the firestorm instead of popping in/out. |
| 7 | **`Canvas.wash` 0 s opaque snap + saturated crimson stop** (`src/client/Controllers/FireCanvas.luau:64-68`, `src/client/Controllers/BlazingSunShow.luau:122`) | `f.BackgroundTransparency = if Effects.reducedFlashes() then 0.5 else 0` / `ColorSequenceKeypoint.new(1, rgb(200, 45, 12))` | Start `f.BackgroundTransparency = 1`, ease in over `Effects.MoodMinRamp` (`0.40 s`) to peak transparency `0.45` (capped to mood budget; `0.80` under `ReducedFlashes`), then ease out over `0.45 s`; replace crimson stop `rgb(200, 45, 12)` (`0.951`) with warm amber-orange `rgb(200, 120, 40)` (red ratio `0.73`). | Loses the sudden opaque yellow-crimson slap at `+2.67 s`; keeps a smooth warm golden wipe. |
| 8 | **`Canvas.sunFrame` 0 s snap on/off + saturated red-orange backdrop** (`src/client/Controllers/FireCanvas.luau:77,93-94`, `src/client/Controllers/BlazingSunShow.luau:123`) | `back.Position, back.Size, back.BackgroundColor3 = ..., rgb(165, 70, 12)` / `Kit.tween(trove, back, seconds, { BackgroundTransparency = 0.3 }, ...)` / `g:Destroy()` | Start `back` and child shapes at `Transparency = 1`, ease in over `0.40 s` to max opacity `0.55` (scaled by `Effects.flash(1)`), ease out to `1` over `0.40 s` before `g:Destroy()`, and shift backdrop from `rgb(165, 70, 12)` (`0.853`) to `rgb(165, 98, 32)` (`0.734`). Overlap gently with `Canvas.wash` fade-out so there is no snap gap. | Slightly longer, softer sun-disc transition into the eyes beat. |
| 9 | **`Stage.tint` 0.05 s saturated-red wall snap** (`src/client/Controllers/VoidStage.luau:125-127`, `src/client/Controllers/BlazingSunShow.luau:135,146`) | `if cast.Bag.Void then Stage.tint(cast.Trove, cast.Bag.Void, rgb(96, 26, 10), 0.05) end` | Clamp `seconds` in `Stage.tint` to `math.max(Comfort.MoodMinRamp, seconds)` (`0.40 s`) using `Enum.EasingStyle.Sine, Enum.EasingDirection.InOut`, and shift `rgb(96, 26, 10)` (`0.897`) to `rgb(96, 52, 18)` (`0.743 < 0.75`). | Smooth ember backdrop glow with no abrupt red snap. |
| 10 | **`Stage.void` 0 s drop to black/teal void and 0 s world restore** (`src/client/Controllers/VoidStage.luau:99-134`, `src/client/Controllers/BlazingSunShow.luau:76,150`) | `local wall = Kit.part(folder, "VoidWall", color, ...)` / `Stage.remove(cast.Bag.Void)` | Spawn void walls at `Transparency = 1` and tween to `0` over `Comfort.MoodMinRamp` (`0.40 s`) before hiding world parts, and on `Stage.remove` (when not covered by Supernova's whiteout) unhide the world behind the walls and tween wall `Transparency` from `0 -> 1` over `0.40 s` before destroying them. | Replaces two harsh 1-frame full-screen luminance jumps (`-0.788` / `+0.788` in daylight) with a `0.40 s` fade. |
| 11 | **`Stage.bloom` hard destroy + missed `Comfort.flash` on Supernova release** (`src/client/Controllers/VoidStage.luau:137-143`, `src/client/Controllers/SupernovaShow.luau:103`) | `local b = Kit.add(trove, Instance.new("BloomEffect"))` / `Kit.tween(cast.Trove, cast.Bag.Bloom, 0.6, { Intensity = 0.45 })` | Register a cleanup function in `Stage.bloom` (same pattern as `Screen.grade` at `ImpactFrame.luau:105-112`) that tweens `Intensity` to `0` over `Comfort.MinRamp` (`0.35 s`) before `b:Destroy()`, clamp `seconds` to `>= Comfort.MinRamp`, and wrap `0.45` in `Comfort.flash(0.45)` at `SupernovaShow.luau:103`. | Zero visual loss during the spell; smooth bloom fade-out on cancel or finish. |
| 12 | **`Manga.boom` 0.08 s pop, 0 s cut, ignores `ReducedFlashes`** (`src/client/Controllers/MangaFx.luau:102-103`) | `Kit.tween(trove, holder, 0.08, { Size = ... }, Enum.EasingStyle.Back)` / `holder.Parent:Destroy()` | Use `math.max(Effects.MinRamp, 0.35)` with `Enum.EasingStyle.Sine` for scale/opacity fade-in and fade-out, cap bubble opacity under `Effects.flash(1)` (`0.35` reduced), and destroy only after fade-out completes. | Softer manga bubble entrance/exit; text stays readable. |
| 13 | **`Manga.streaks` 30 Hz pattern re-cut** (`src/client/Controllers/MangaFx.luau:107-123`, `src/client/Controllers/SupernovaShow.luau:69`) | `animate(trove, gui, seconds, function() ... end)` | Fixed automatically by Defect #1 (`MinRecut = 0.35 s` + eased fade); optionally animate streak `Position` smoothly with a single `Kit.tween` slide instead of random 30 Hz jumps, keeping smooth swoop motion without strobing. | Cleaner, smoother camera-swoop motion streaks. |
| 14 | **`NovaInk.dome`, `NovaInk.burst`, `NovaInk.streaks` 0.23 s full-screen B/W strobe + 96 vertical stripes** (`src/client/Controllers/NovaInk.luau:16-128`, `src/client/Controllers/SupernovaShow.luau:121-123`) | `Kit.after(cast.Trove, 0.36, function() Ink.dome(...) end)` / `for n = 1, 96 do streaks[n] = ...` | Replace the 3-frame `0.23 s` black/white inversion chain with **one** `Screen.frame`-style ink overlay (`<= 0.022` stacked opacity, no opaque white/black `back` fill, `>= 0.35 s` eased rise and fall, zero 30 Hz re-cuts). In `Nova.streaks`, reduce high-contrast parallel bars to `<= 4` soft low-contrast translucent ribbons (below ITU-R/Harding's 5 stripe-pair pattern limit) and remove the dense 230–320 black/white hatching strokes in `dome`/`burst`. | Removes the anime negative-flash strobe and stripe-pattern hazard; keeps the 3D cyan pillar, ring, and soft ink silhouette accent. |
| 15 | **`Manga.fill` whiteout exceeds mood luminance cap at 100% opacity** (`src/client/Controllers/MangaFx.luau:126-137`, `src/client/Controllers/SupernovaShow.luau:141`) | `local peak = 1 - Effects.flash(1)` / `Manga.fill(cast.Trove, WHITE, 1.1, 0.45, 0.35)` | Cap peak opacity to `0.73` (`peak = 1 - 0.73 * Effects.flash(1)`, i.e. `BackgroundTransparency = 0.27` default / `0.745` under `ReducedFlashes`, keeping $\Delta L \le 0.55$ over the teal void) and clamp `fadeIn` and `fadeOut` to `math.max(Effects.MoodMinRamp, ...)` (`0.40 s`). | Keeps 73% of the slow whiteout dissolve while bringing it inside the mood-tier budget. |


---

## 5. Studio Capture Plan

Code-level modelling cannot capture Roblox tone mapping, 3D `Neon` emission (`VoidStage` walls, `FireStorm` puffs, `Supernova` pillar), `BloomEffect` halation, or real on-screen pixel coverage. Until the capture below passes, rendered safety remains **unverified**.

### 5.1 Scenarios to Capture (60 fps, Fixed 1920x1080 Viewport)

Capture every scenario twice — once with `ReducedFlashes = false` and once with `ReducedFlashes = true` — in **two arenas**: the brightest daylight arena and the darkest shadowed arena.

1. **Isolated effect checks (one effect at a time):** `Duotone`, `Ember`, `TealVoid`, `Stage.void` fade-in/out, `Stage.bloom`, `FireStorm`, `Manga.fill` whiteout, `Fx.flash`, and the reworked release ink overlay.
2. **Full `BlazingSunAwakening` sequence:** `t = 0` through `FINISH + 2.0 s` (~`15.7 s`), caster client.
3. **Full `CelestialSupernova` sequence:** `t = 0` through whiteout teardown (~`12.5 s`), caster client.
4. **Interrupted casts:** cancel Blazing Sun mid-`FireStorm` (`+1.0 s`) and Supernova mid-windup (`+2.0 s`) to confirm eased fade-out with zero hard-cut snaps.
5. **Overlapping / back-to-back casts:** trigger two mood settles or a quick re-cast to verify the shared `0.55` mood budget and `1.0 s` reversal cooldown.
6. **Nearby observer client (multiplayer check):** record a second client standing beside the caster during both spells to confirm world VFX and `Fx.flash` stay safe for bystanders.

### 5.2 How to Record (Two Synced Streams, No Production Code Added)

1. **Stream A — 60 fps viewport video capture (pixel ground truth):**
   - Lock Studio Play viewport to a fixed 1920x1080 region with VSync on and Studio chrome cropped out.
   - Record lossless or high-bitrate 60 fps video (OBS or Studio capture) and extract raw RGB frames with ffmpeg for offline analysis.
2. **Stream B — Temporary client telemetry log (beat ownership):**
   - Run a temporary, uncommitted client LocalScript bound to `RunService.RenderStepped` (60 Hz) during the test run.
   - Each frame, append one record in memory containing: frame index, `os.clock()` timestamp, active spell beat label (startup, void, release, storm, wash, sunFrame, eyes, fists, whiteout, finish), live `ColorCorrectionEffect` properties (`Brightness`, `Contrast`, `Saturation`, `TintColor`), `BloomEffect.Intensity`, active `ScreenGui` names and opacities, and `EffectsPreference` state.
   - Dump the buffered CSV/JSON to Output when the sequence ends (writing in memory avoids disk stutter during the 60 fps run).
   - Sync Stream A and Stream B with a small non-flashing corner frame counter or cast-start cue so every luminance spike in the video traces back to one exact effect.

### 5.3 Per-Frame and Sliding-Window Measurements

Run an offline frame analyzer over the 60 fps PNG/RGB frames from Stream A, synced to Stream B beat labels:

1. **Frame-by-frame relative luminance:**
   - Linearise every pixel `(R, G, B)` with the WCAG sRGB formula (`tools/test_photosensitivity.luau:281-287`) and compute $L = 0.2126 R_{\text{lin}} + 0.7152 G_{\text{lin}} + 0.0722 B_{\text{lin}}$.
   - Record **whole-viewport mean $\bar{L}_k$** and a **4x4 grid of 16 tile means** (each tile = 6.25% of screen area; 4 tiles = 25%). Tile means catch split-screen effects (like `Manga.groundFlash` or `Canvas.wash`) whose top and bottom cancel out in a full-frame average.
2. **Per-effect delta:**
   - For each isolated effect and each beat in the full sequence, measure baseline $\bar{L}$ before the beat, peak $\bar{L}$ during the beat, ramp duration in frames (at 60 fps, `0.35 s = 21 frames`, `0.40 s = 24 frames`), and max single-frame step $|\bar{L}_k - \bar{L}_{k-1}|$.
3. **Peak-to-trough delta and flash rate per 1-second sliding window (60 frames):**
   - Over every consecutive 60-frame window, compute $\max(\bar{L}) - \min(\bar{L})$ (whole viewport and worst 4-tile cluster).
   - Count opposing luminance transitions (bright-to-dark-to-bright or dark-to-bright-to-dark) whose amplitude is `>= 0.10` (WCAG threshold) and `>= 0.05` (project flash cap) across `> 25%` of pixels (or `>= 4` tiles).
   - Record minimum elapsed frames between opposing extrema (verifies `>= 21` frames for flash ramps and `>= 60` frames hold for mood reversals).
4. **Red-channel saturation check (per frame and per 60-frame window):**
   - For every pixel, compute linearised red ratio $r = R_{\text{lin}} / (R_{\text{lin}} + G_{\text{lin}} + B_{\text{lin}})$ and WCAG red score $S_R = \max(0, (R_{\text{lin}} - G_{\text{lin}} - B_{\text{lin}}) \times 320)$.
   - Record the **percentage of viewport pixels with $r \ge 0.80$**, mean $r$ across the viewport and worst 4-tile cluster, and the 60-frame peak-to-trough $\Delta S_R$ across `> 25%` of screen area.
5. **Spatial-pattern stripe check (release overlays):**
   - Sample horizontal and vertical luminance cross-sections across the frame midline during release beats and count high-contrast (`\Delta L \ge 0.10`) light-dark stripe pairs.
   - Where available, also pass the 60 fps clips through Harding FPA or PEAT as an independent check.

### 5.4 Pass Criteria

| Check | Pass Threshold |
| --- | --- |
| **General flash rate (WCAG / BT.1702 / Ofcom / Harding)** | `0` windows with `> 3` flashes/s (target: `<= 1` cycle/s everywhere, `0` opposing pairs with amplitude `>= 0.10` inside `1.0 s`). |
| **Red-flash rule (WCAG / BT.1702 / Ofcom / Harding)** | `0` windows with opposing saturated-red transitions (`r >= 0.80`, $\Delta S_R > 20$) over `> 25%` of viewport; viewport mean $r < 0.75$ during all mood grades. |
| **Spatial patterns (ITU-R BT.1702 / Harding FPA)** | `<= 5` high-contrast light-dark stripe pairs on every frame. |
| **Flash tier (`Screen.pulse`, `Screen.frame`, `Fx.flash`, release overlays)** | Rendered `|\Delta L| <= 0.05` (`<= 0.0175` with `ReducedFlashes`), smooth ramp `>= 21` frames (`0.35 s`), zero 1-frame snaps `> 0.05`. |
| **Mood tier (`Duotone`, `Ember`, `TealVoid`, `FireStorm`, `Manga.fill`, `Stage.void`)** | Rendered `|\Delta L| <= 0.55`, smooth ramp `>= 24` frames (`0.40 s`), `>= 60` frames (`1.0 s`) between opposing reversals, and grades remain visibly distinct (no regression back to `~0.005` delta). |
| **Teardown & bystanders** | Interrupted casts ease back over `>= 21` frames with `0` snap-off spikes; observer client records `0` flash or red-flash breaches. |
