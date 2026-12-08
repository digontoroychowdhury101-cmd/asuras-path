# VFX cost audit: slam v8 and the three hero v8 moves

9 Dec 01:46, perf-lag. Read-only static review of styl-vfx's working copies, as they stood at 01:40:
`prototype/client/InkDraw.luau` (the default slam look; already carries some v9 edits) and `client/HeroFx.luau`
(inkX, dash, ascend). Counts come from the builders' loops at full density. Nothing here was measured in Studio, so
the overdraw and Lua figures are estimates. The budgets are `specs/BOSSES.md` 5.4, `specs/PLAYER.md` and
`specs/KIT_API.md`. The live game's limits are also used: `SanguineRuntime.Limits` (192 parts, 120 particles/s) and
`PresentationAssets.Limits` (Shards 96, Bursts 16).

## ColossalHammer slam (InkDraw), one cue, alive about 6.5 s (1.8 windup + 2.5 wave + 2.2 linger)

| Item | Count | Where | Spec |
|---|---|---|---|
| BaseParts | 10 Parts + 380 WedgeParts | needle fan 24 x 12 = 288; crater shards 9 x 4 = 36; wave ridge 14 x 4 = 56 | 16 radial shards; ridge "4 to 6 every 10 studs" |
| Beams / Attachments | 148 / 326 | tell 32, band 48, needle cores 24, ridge halos 14, crater halos 9, cards 21 | none stated |
| ParticleEmitters | 61 | 40 on the 20 wave riders | |
| Live particles | windup ~100; peak ~200 at +0.2 s | burst 82 (sparks 26, flakes 22, fling 18, smoke 14, stars 2), riders ~89, embers and wisps ~36 | KIT_API proposes 150 |
| Lights, guis, post | 1 PointLight (range 16, no shadows), 4 SurfaceGuis at 512x512 + 4 ImageLabels, 1 ColorCorrectionEffect | spiral discs redraw every frame while they turn and fade | |
| Decals, Trails | 0, 0 | | |
| Frame hooks | 1 shared PreRender apply (TelegraphPlayer) + 1 BindToRenderStep shake (0.35 s) | | |
| Lua per frame | ~1,000 to 1,700 property writes; ~150 `NumberSequence.new` | every wedge gets at least a Transparency write each frame, even hidden; 3 writes when shown | |
| Build | ~900 instances made in the cue's first frame, all destroyed at the end | no reuse | |

Overdraw at the impact frame (0 to +0.07 s), for a camera within 30 studs:
- About 10 stacked transparent layers over the centre of the screen: the plain star (56 studs; the spec says 26), the inked star (38 studs), the flare, three dome cards, the ink flick, 2 or 3 needle sheaths per pixel, and smoke.
- The two star particles cover the whole screen at melee range.
- Five more ground layers lie under the burst: splash, crater, cracks, crack ink and the one-frame 44-stud spike ring.
- 192 of the needle wedges are transparent Neon. Transparent parts are depth-sorted and not instanced.

## Hero moves (HeroFx), one spawn each

| Move | Life | Parts | Beams | Emitters | Particles (peak) | Spec cap | Other | Hooks per spawn |
|---|---|---|---|---|---|---|---|---|
| inkX (hit) | 0.6 s | 1 | 9 | 2 | 25 burst | 4 to 8 per hit (PLAYER 3.x) | | 2 (RenderStepped + shake bind) |
| dash | 0.75 s | 12 | 39 | 4 | 52 burst | 10 (PLAYER 5.1) | | 2 |
| ascend (ultimate) | 4.0 s | 9 | 65 | 5 | ~136 (inward 55 in the charge, then 40 + 42 + 54 on release) | 60 world (KIT_API, 4.14/4.15) | 1 PointLight, 1 ColorCorrectionEffect | 2 |

- Ascend's overdraw at release: 4 vortex spiral cards (18 studs), 3 pillar beams, the core glow, 16 needles and 14 strands, all camera-facing. That is 8 or more large layers for a camera within 15 studs.
- inkX and dash are cheap in instances. Their cost is particles over the spec cap.

## Four players and a boss at once, one client

Take the worst case: Bull's slam with four ascends on screen, since the prototype plays every effect on every client.
- 426 parts. That is 2.2 times the live runtime's 192-part ceiling, and the needle wedges alone are 3 times the 96-shard limit.
- 408 Beams, 81 emitters and about 750 live particles (the spec proposals add up to 150 + 4 x 60 = 390).
- 5 ColorCorrectionEffects on one camera. The spec makes ultimate grades caster-only (rule 6).
- 5 shake binds, each writing camera.CFrame. Stacked, they exceed Rule 12's 0.4-stud cap for bystanders.
- 9 frame callbacks.
- About 400 sequence allocations per frame.

Four inkX hits a second on top of a slam add little. The slam itself is the cost.

## The three biggest costs and a rule for each

1. **Needle fan as wedge crosses: 288 WedgeParts per slam**, rebuilt and written every frame for 6.5 s.
   - *Rule:* draw each needle as Beams only: the v9 ink core plus one glow sheath, 48 Beams in place of 288 parts.
   - Cap the fan at 16, as the spec says.
   - Write a hidden part once, then skip it until it is shown again; a dirty flag per item does this.
   - Keep the 92 crater and ridge wedges, but build them from the pool below.
2. **Per-frame churn: ~1,000+ writes and ~150 new NumberSequences per slam, per frame.**
   - *Rule:* prebuild transparency sequences in 32 opacity steps and look them up.
   - Write a property only when its value changes.
   - Each phase updates only its own parts: the tell and spiral in the windup, the band and ridge while a front exists.
   - Run one shared driver per client for every live effect. HeroFx's per-spawn RenderStepped and shake binds fold into it.
   - Use one shake accumulator, clamped to Rule 12 (0.4 studs for bystanders, distance-scaled).
3. **Particles and overdraw over budget**: slam ~200 against 150, ascend ~136 against 60, dash 52 against 10, inkX 25 against 4 to 8.
   - *Rule:* keep one client-wide live-particle budget in EffectsPreference, 300 for example, and set each spawn's density to `min(preference, budget left / its peak)`.
   - Halve the riders: 10 attachments, about 45 live.
   - Cap camera-facing cards at 26 studs, the spec's star size, and shrink them with camera distance under 30 studs.
   - Play other players' moves at bystander scale: no grade, density 0.5, the KIT_API caps of a 10-stud orb and a 48-stud column for 1.8 s.

**Pooling:**
- Build one slam rig per boss per client when the fight starts, and reset it for each cue rather than making ~900 instances in the cue frame. Keep a second rig for overlaps.
- Pool the hero effects per player: one rig per move kind, reused.

## Not covered
- No Studio frame timing. These are counts from source.
- A focused-window capture of one slam, then 4 players plus a slam, would turn the estimates into milliseconds. That needs a Studio slot.
- RobloxDraw and EmberDraw, the other two looks, are not audited. Slam v9 is in progress and may change these counts.
