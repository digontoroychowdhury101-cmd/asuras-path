# VFX kit plan: the nine reference clips, the hammer slam, the shared kit

styl-vfx session, 8 Dec 2026, 16:55 AEDT. Written for the orchestrator to fold into the VFX standard. The clips and frames are third-party and stay in `work/vfx-ref/` (ignored). This file only describes them.

## What the nine clips have in common (Claude's read of the frames)

I watched every overview and stepped through the impact windows frame by frame: ref01 at 2.5–3.6 s, ref02 at 10.4–12.2 s, ref03 at 0.8–3.0 s, ref05 at 7.6–8.4 s, ref06 at 9.0–10.6 s, ref07 at 1.8–4.4 s, and ref08 at 0.8–1.6 s and 4.5–5.6 s.

1. **The impact is one or two overexposed frames, then everything peels away in layers.** ref08 at 4.9 s is a white bloom blob, ref05 at 7.8 s a full starburst, ref02 at 10.4 s an all-white frame and ref07 at 2.8 s a blown-out blue frame. Within 0.1 s the white drops back, and the shapes take over.
2. **Shapes are sharp and tapered, never round.** Each clip has its own:
   - ref08: spikes burst radially and needle-point at both ends.
   - ref01 and ref09: crescents and X-slashes.
   - ref05: a star flare whose horizontal ray is about twice as long as the others.
   - ref08: a flat star-polygon plate on the ground under the burst.
   - ref08: shock rings are partial arcs, two or three at a time. Each is thin and bright and thins further as it grows. They are never full donuts.
3. **Value runs white core, then saturated rim, then dark.** We keep the dark inside strokes only (cores, scorch, debris), never as an ink edge, rim or outline (creator, 9 Dec: "vfx should not look cartoonish by any means").
   - Dark-cored strokes: the black-cored X-slash with a violet rim (ref01), the ink-edged blue streaks (ref03), the black disc with an iridescent rim (ref05) and the dark-cored crescent swipe (ref08 at 5.0 s).
   - Dark debris flakes read against the bright burst: ref03 splinters, ref06 flakes, ref09 petals.
4. **Smoke reads as chunky lobes.** Grey wind puffs in ref01, brown dust clouds and dark-blue smoke lobes in ref07. We render ours soft and volumetric, lit from above, with no value bands and no hard edge (9 Dec ruling; toon sheets rejected).
5. **Layers are offset in time.**
   - Anticipation: ref05 has streaks orbiting inward; ref08 at 4.5–4.8 s has lightning crawling at the target before the hit.
   - Then come the flash, the burst, the rings with a lag of about 0.08 s between them, and the debris.
   - Last comes a residue that lingers: the black scorch trail in ref03 at 5.0 s, the shards in ref08 shrinking and sinking at 1.3 s, and dust in ref07.
6. **Pillars erupt from a ground ring and splash outward at the base** (ref02, ref06, and the gold pillar in ref04). The column is many thin vertical streaks, not one solid cylinder.
7. **Screen layers are reserved for the top moments.** These are the manga cut-in (ref04 at 5 s), the speed-line barrage (ref09 at 8–9 s), white flash frames (ref02) and whole-screen colour floods (ref06, ref09 at 11 s).

## Rules for adapting these to our game

- **Palette by meaning:**

  | Theme | Rim colour | Core |
  |---|---|---|
  | Player qi | jade | |
  | Asura and broken vows (Shen phase 2, Sanguine) | crimson | |
  | Stone, earth and the Titan's hammer | ember-bronze | dark-bronze ink |
  | Wyrm and lightning | storm blue | |

  Bronze is aged and dark, never green. Theme colour lives on rims and cores; white-hot centres and dark ink carry the value.
- **Boss warnings read by shape and timing, not colour alone.** The windup telegraph is a hairline ink-brush ring. It draws itself around the circle as the windup fills, and a closed circle means the strike is committed. The gather speeds up toward the commit, and brightness dips in the last 0.15 s, the beat of anticipation. Protan players get the same read from shape, motion and value.
- **A conflict with the 15:49 rules, settled this way:** "no black outlines" stays true for danger zones. The references' dark ink is used inside strokes (crescent cores, scorch trails, debris), never as an outline around a zone.
- **Photosensitivity:**
  - A flash frame lasts at most 2 frames and lifts brightness by at most 0.35, with no more than 3 flashes a second.
  - Whole-screen colour floods are never used on a boss warning.
  - Reduced effects turns flashes off and halves particle counts.
- **Budget:** about 150 live particles per slam, pooled parts, one RenderStepped connection per effect, everything cleaned up by the existing TelegraphPlayer lifecycle.

## Which reference goes to which move

Rows come from `outputs/research/vfx-standards/MOVE_INVENTORY.md`.

| Ref | What to take | Moves |
|---|---|---|
| ref08 | Radial shard burst, a star plate on the ground, staggered partial shock arcs, dome flash, shards sinking afterwards | ColossalHammer and GroundSlam; Titan WorldTremor and MagmaWake impact; Baize MeteorPounce landing; Odachi "ground-shattering"; player plunge and heavy ground arts |
| ref01 | X-slash or crescent with a black core lasting 1–2 frames, wind puffs, dash streak, spark burst, black smoke blobs | Every player swing (replaces the flat Sanguine crescent); parry cross; dash and dodge; hit sparks; Shen's cuts (HesitantMoon, WheelOfHeaven, RendingArc, AbbotSweep) |
| ref03 | A travelling blast with ink-edged streaks, splash debris, a scorch trail that lingers, a spiral | Shen BloodWave; lunges (PhantomDrift, Iron Charge, Quickstep); any travelling wave; scorch residue after ground hits |
| ref05 | Orbiting inward gather, crawling lightning, a collapse into a starburst | Windup charges for every boss perilous move; Wu SoulSpears gather; Wyrm charge; finisher or phase-break flare |
| ref02 | One white impact frame, a pillar erupting from a ground ring, shockwave at the base | Phase transitions (Sundered Host, Vow Unmade); boss intros; Celestial Supernova |
| ref04 | Crystal spike fan, portal ring, chains, a gold pillar over a vortex, starburst, manga cut-in | GuandaoSkyfall crown shards; grabs (CrimsonEmbrace, RidgeMaw, CryptHand: chains or hands); BossTeleport portal; Blazing Sun Awakening (pillar over vortex); cut-in on deathblows only |
| ref06 | Jade stylised flame shapes, flakes, a pillar with angular streaks | Player qi arts: Sutra of Mending, Jade Catalyst, qi awakening; the jade palette reference |
| ref07 | A strike column with chunky dust clouds and a blue lightning burst | Lightning Spear, Wyrm strikes, player aerial plunge; the dust clouds for every ground impact |
| ref09 | Multi-slash streak storm, petal shards, speed lines, a big burst at the end | Multi-hit chains (FlowingJian's 4 cuts, Wu flurries), player ultimates; speed lines for ultimates only |

## The ColossalHammer slam, rebuilt

The server timings stay as they are: 108-frame windup (1.8 s), wave at 26 studs/s out to 65 studs, and the hit checks. Only the look changes.

| Beat | Time | What draws | Reference |
|---|---|---|---|
| Windup | 0–1.8 s | Ember motes and short ink streaks spiral in to the hammer head, speeding up. A PointLight grows. Short crawling arcs flick on the ground at the target in the last 0.6 s. A hairline ink-brush ring draws itself around the impact point and closes at commit. Brightness dips at 1.65–1.8 s | ref05 gather, ref08 4.5–4.8 s |
| Impact | 1.8 s + 2 frames | White-hot starburst flare at contact; a 2-frame brightness lift with ColorCorrection | ref05 7.8 s, ref08 4.9 s |
| Burst | 1.8–2.2 s | 14–18 shards burst radially and point outward (bright core, ember-bronze rim). A dark-cored crescent follows the hammer's arc. A crater and star-crack plate sit on the ground. Dark flakes fly, soft dust puffs bloom, and the camera shakes (trauma squared) | ref08 4.9–5.1 s, ref01 X-slash, ref07 dust |
| Shockwave | 1.8–4.3 s | Three partial ring arcs with a lag of about 0.08 s between them, bright leading edge and ink tail, on the server's front radius. A shard ridge rises and sinks every few studs along the front, which is the physical danger cue. Soft dust rides the front | ref08 5.2–5.6 s and 0.8–1.3 s |
| Aftermath | to about 7 s | The crater and cracks cool from ember to dark bronze ink. Shards shrink and sink, dust settles, and a scorch residue fades. Cleanup follows | ref03 scorch, ref08 1.3 s |

## The shared kit (client Luau, one module per primitive)

All primitives sit under `VfxKit` and share one shape: `Kit.X.spawn(params) -> handle { step(t), destroy() }`. Each also has a pure timeline function, so Lune can test it like `SlamTelegraph.sample`.

| Primitive | Roblox build | Texture |
|---|---|---|
| Flash (impact frame) | ColorCorrection brightness and contrast pulse, 1–2 frames, capped; optional Bloom kick | none |
| Flare | Single-emit ParticleEmitter or a BillboardGui ImageLabel, scale-in then collapse | flare |
| Shards | Pooled flat cards (two crossed Beams or a thin MeshPart) aimed outward, scale in, then shrink and sink | shard (Blender crystal mesh later) |
| Crescent | A flat crescent card on the swing plane, lifetime 0.08–0.2 s, UV wipe | crescent |
| Shock ring | 3–6 Beam segments of a partial arc on radial attachments, staggered, expanding and thinning | ring_strip |
| Soft smoke and dust | ParticleEmitter flipbook (Grid4x4), lit, soft volumetric (no value bands); dust and smoke variants | smoke_puff_soft_4x4, dust_ring_soft_4x4 (kense, 9 Dec) |
| Sparks | ParticleEmitter with VelocityParallel and Squash, gravity | streak |
| Debris | Flake ParticleEmitter with rotation, plus pooled rocks on scripted arcs | flakes_4x4 |
| Ground plate | Flat card with crater and crack textures; cooling colour driven by Heat | crack_decal, crater_blot |
| Brush telegraph | Flat card with brush_ring; the reveal is a rotating mask from segment cards | brush_ring |
| Pillar | Cylinder card with a scrolling streak texture, a base ring and a splash | pillar_streaks |
| Lightning | A jagged polyline of thin Beams, regenerated every 2–3 frames | streak |
| Gather | Inward Sphere emitter plus orbiting streak Beams | streak |
| Shake | Trauma-squared camera offset (existing EmberDraw code) | none |
| SpeedLines and cut-in | ScreenGui lines, ultimates and deathblows only | streak |

## Textures

- **Who authors them (orchestrator 16:58):** the orchestrator authors the kit's texture set in `work/vfx-kit/textures/`. styl-vfx owns the Luau kit and the sandbox look. The kit swaps to the orchestrator's files as each lands.
- **Beam orientation:** a Beam stretches a texture's width along its length, so stroke textures used on Beams (shard, crescent, ring, lightning) are authored lying along X. Particle textures used with VelocityParallel (streak) point up.
- **Stopgap until then, procedural (Python/PIL):**
  - Everything is our own work, white or greyscale so Color tints it.
  - Output: `work/vfx-rework/textures/` with a contact sheet.
  - The set: shard, crescent, ring_strip, flare, streak, crack_decal, crack_lines, crater_blot, brush_ring, smoke_puff_soft_4x4, flakes_4x4, pillar_streaks.
- **Look-dev in Studio without uploading:** copy the PNGs to Studio's own `content/textures/asuras/` and reference them as `rbxasset://textures/asuras/*.png`. This works in that Studio only, never ships, and a Studio update wipes it.
- **Pass 2, Blender (Opus 5.5 under heavy.lock, blender-director and blender-modeler skills):**
  - soft volumetric smoke and dust flipbooks (made 9 Dec: kense's smoke_puff_soft, dust_ring_soft, ember_burst_soft2);
  - a crystal shard mesh;
  - a rock debris set;
  - the flake sheet.
- **Upload:** one batch with previews, sent to the orchestrator, then the creator's yes.

## Build order

1. Tonight before the 17:30 slot:
   - procedural textures (a Sonnet subagent, running);
   - the VfxKit primitives above, on EmberDraw's tested timeline;
   - the slam rebuilt on the kit;
   - Lune tests for the timelines.
2. The 17:30 slot:
   - the new slam at four beats, on grass and sand, beside the old look and beside the matching ref08 and ref05 frames;
   - a focused video of the full slam.
3. After the orchestrator's review and the creator's yes:
   - Blender pass 2;
   - the upload batch;
   - wiring into BossEffects behind the existing cue path;
   - verify_all;
   - commit.
4. Roll-out, following the inventory's "weakest, most seen" order:
   1. The impact cue for boss perilous strikes. BossAttackService.strike sends none today, so the kit needs a strike cue.
   2. Player weapon arts and heavies.
   3. Mob and miniboss ground telegraphs.
   4. Dash, landing and hit reactions.
   5. Feedback moments.

## Server cues the kit needs (for Combat Systems)

### 1. `BossStrike`, sent from `BossAttackService.strike` at the moment of contact

Send it with `Characters.Cue("BossStrike", id, payload)` after the hit loop, so `hits` is known. The `id` is the boss entity, as for `Telegraph`, so the client pairs the strike with the telegraph that came before it by `id` and `move`.

| Field | Value | Why the client needs it |
|---|---|---|
| `move` | `a.Id` | picks the move's recipe |
| `kind` | `a.Kind` | the shape family: circle, cut, thrust or lane, grab, sweep, tail |
| `element` | `a.Element` | picks the kit palette when a move overrides its boss's (ember, frost, storm, crimson) |
| `at` | `now`, server time of contact | starts the burst at the server's moment; late clients skip the burst (EmberLook rule: more than 0.25 s late) |
| `x`, `y`, `z` | the impact point on the ground | circle: the boss root on the ground; cut: root plus look times radius/2; thrust or charge: `current.Aim` |
| `ox`, `oz` | `current.Origin` | lanes, and the direction of cut crescents and shards |
| `yaw` | `math.atan2(look.X, look.Z)` of the root | crescent and slash orientation |
| `radius`, `arc`, `width`, `height` | `a.Radius`, `a.Arc`, `5` for lanes, `a.Height` | sizes the ring, crater, crescent and lane streak to the real hit shape |
| `hits` | the target ids hit this strike (an empty table if none) | hit-stop, a red hit flash and a heavier shake only on the struck player's client |

The palette per boss stays on the client: a table from boss id to kit. That keeps the server lean.

### 2. AIService telegraphs: add `kind`

Add `kind`, `radius`, `x` and `z`, and `impact` (server time) to `publishTelegraph` (:489) and `scheduleShockwave` (:737). The ground brush ring then draws for mobs and minibosses as well, not only on the HUD.
