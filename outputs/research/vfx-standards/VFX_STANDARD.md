# Asura's Path VFX standard

**Creator ruling, 9 Dec 2026 (about 02:20): "vfx should not look cartoonish by any means".** It overrides the toon direction of 8 Dec and every older line here that asked for ink outlines, cel bands or toon fills (draft 4, 9 Dec, rewrote rules 2, 9 and 14 and section 4 to match). No effect gets an ink rim, a flat colour band, a flat-filled shape or a cut-out edge. Daylight readability comes from value contrast: a darker, soft smoke or shadow body behind the bright cores, with intensity and timing. Stylisation lives in colour, timing, intensity, shape and one- or two-frame flashes, as in the nine clips, never in cartoon rendering. `make_flipbook --toon` stays in the tool but is not for game effects.

Draft 3, 8 Dec 2026, 18:12 (draft 1 was 16:55, draft 2 17:45). The orchestrator wrote it after watching the creator's nine reference clips. Draft 3 adds rule 14 from ref09, 16 more textures (78 in all) and agy's draft boss specs (`specs/BOSSES.md`). At 18:56 it gained rule 15 (matching sound and music for every effect, from the creator). At 18:22 it gained agy's draft player specs (`specs/PLAYER.md`) and the two textures they asked for (80 in all). Draft 2 added:
- the ink-outline rule (replaced 9 Dec by the value-contrast rule 9) and rules 10 to 13, from agy's frame breakdowns (`refs/refNN.md`);
- the texture set the orchestrator drew (section 4);
- styl-vfx's kit plan (`outputs/research/styl-vfx/VFX_KIT_PLAN.md`);
- the move inventory (`MOVE_INVENTORY.md`);
- who builds what (section 6).

This standard replaces two things:
- the intensity limits in the "VFX hierarchy and restraint" section of `outputs/art-direction-2026-10-25/ASURAS_PATH_VISUAL_DIRECTION.md` (its readability rules stay; see section 3);
- the Sekiro, Elden Ring, Black Myth and Monster Hunter reference list in the 15:49 styl-vfx rework brief.

**Source.** The creator set nine clips as "the standards for vfx" on 8 Dec at 16:41. Their instruction: "watch these and recreate them and adapt to fit our themes ... everything needs vfx from boss moves, character abilities etc."
- Local copies: `work/vfx-ref/src/ref01-09.mov`.
- Frames at 10 per second: `work/vfx-ref/frames/`.
- Sheets: `work/vfx-ref/sheets/`.
- The clips are third-party showcases. They stay in `work/` (git-ignored) and are never committed or uploaded. Every texture, mesh and script is our own.

The standard covers every effect in the game:
- boss moves and phase changes;
- player attacks, arts and abilities;
- movement;
- hit and world feedback.

## 1. The bar: what all nine clips do

1. **Peak on the first frame.** An impact is at full size and brightness on its first frame, with no fade-in. The core then collapses within 0.1 to 0.2 s, while the secondary layers linger for 0.4 to 1.0 s. (ref08 4.9 s: nothing at 4.8, a full burst at 4.9, the core gone by 5.1, ground swirls still turning at 5.5.)
2. **Dark against bright.** The clips put dark cores, streaks and smoke inside bright glow. The dark parts are soft volumes and wisps with real alpha falloff, never outlines or flat fills:
   - ref01's X-slash is two black hairlines inside a violet halo;
   - ref03's blast is threaded with navy ink streaks and black shards;
   - ref06 sets black silhouettes on a green flood;
   - ref08 slips a one-frame dark-indigo ribbon inside its white-cyan slam and its frost dome, so the additive glare never flattens into a white blob (agy, `refs/ref08.md` section 6). Ours is a soft, dark sumi-wash flick (`#252B30`, feathered edges) for one or two frames inside the brightest burst;
   - ref05 does the reverse at night: its matte-black singularity keeps its round silhouette through a thin white-lavender rim (agy, `refs/ref05.md` section 6). In dark scenes a dark core gets a soft bright halo; by day, glow gets a soft dark body behind it (rule 9).

   This two-tone contrast reads on any background.
3. **Layers staggered in time.** Each effect runs through these beats:
   - charge (gathering particles, swirl, held pose);
   - one or two flash or impact frames;
   - the main burst;
   - shock ring and ground decal;
   - sparks, shards and debris;
   - smoke;
   - lingering swirls and mist.

   No two layers start and end together.
4. **Sharp shapes.** Tapered crescents, star spikes, shards, speed lines and hairline cracks carry the effect. Round glows and mist sit only behind them.
5. **Anchored to the ground.** Star or ring decals, cracks, dust clouds at contact, and spikes that come out of the floor. The world reacts as well: ref05's gravity well tears floor slabs and dummies off the ground, which sells the pull better than particles moving inward.
6. **Screen and camera work as one beat.** Flash frames, black-and-white impact frames and speed lines, used in every clip. Ultimates add full-screen colour washes, a camera punch-in (FOV), shake and a hitstop on contact.
7. **Everything moves.** Swirls spin, spirals turn, bursts throw outward, beams converge and smoke rolls. Nothing sits still at full opacity.
8. **One hue family per kit.** Each kit is a white core, one saturated identity hue and one dark accent: violet (ref01, 02, 05, 09), blue-white (ref03, 08), green (ref06), magenta against electric blue (ref07), gold (ref04). A small warm streak inside a cool kit (ref05's amber band in a violet disc) adds depth and shows how fast it spins.
9. **Value contrast keeps bright effects readable in daylight (rewritten 9 Dec, creator ruling).** ref03 is shot against a bright sky and a mirror floor, and ref07 against a bright sea. Plain additive glow washes out there, and our maps are mostly daylit (Bellwood, Frostmere snow, Saltreach). The answer is value, not line work:
    - put a darker, soft body behind every bright core that must read by day: smoke, a shadow wash or a dark mist, LightEmission 0, with a real alpha falloff to its edge;
    - keep cores small and hot, and let intensity and timing carry the rest (a one- or two-frame peak, then the fall);
    - never draw an ink rim, an outline, flat cel bands, a flat-filled shape or a cut-out edge. The old `*_inked` texture variants and `smoke_toon_4x4` are retired for game effects.
10. **Three kinds of particle shape in one kit.** ref08 mixes three kinds:
    - hard faceted meshes (ice spikes);
    - crisp graphic icons (6-point snowflakes, thin 4-point cross-stars, a double-lined floor seal);
    - soft volumes (frost cloud, cold mist).

    A kit made only of soft round puffs looks generic, so every kit carries at least one hard and one graphic layer.
11. **Projectiles leave a wake.** ref08's orb crosses 35 studs in 0.35 s. Six rings spawn along its path, 0.05 s apart, then widen, spin and fade over 0.3 s, so a fast shot reads as a physical push of air rather than a dot. Every projectile in the game gets a wake: rings, a ribbon trail or stretched sparks.
12. **Everyday moves keep the screen clean.** ref08 is in-game footage of a player kit, and it uses no screen flash, no camera lock and almost no shake. Its flashes are lights and sprites at the point of impact. For everyday player moves in multiplayer:
    - flash in the world, not on the screen;
    - keep shake under 0.4 studs, decaying in under 0.2 s;
    - snap each phase in over about 0.1 s and hold it for 0.25 to 0.35 s;
    - dissolve into mist or motes with nothing left on the floor after about 2.5 s.

    Full-screen washes, impact frames, FOV punches and hitstop (rule 6) are for ultimates, boss signature moves and deathblows.
13. **Long moves open and close on matching shapes.** ref05's eight-second spell opens on a tilted ring at 1.4 s and closes on a larger one-frame tilted ring at 7.9 s, so it has a clear start and end. Its finish swaps the black core for a white 10-point starburst. That dark-to-light swap hits like an impact frame without a screen flash. Any move of three seconds or more gets these bookends.
14. **Ultimates tell a short story in acts.** ref09 runs 14.3 s in five acts. We keep its structure and cut it to 3.5 to 4.5 s:
    - the hue escalates through a one-frame white flash: Jade Qi into Asura Crimson, as Shen's corruption does;
    - every bloom has a dark anchor beside it: a soft dark sweep, a void, a shadow pool;
    - each act turns on a one-frame shape: a starburst, a spiked ring, a five-point star, a spoked wheel;
    - a quiet beat of about 0.3 s comes before the finale, so the finale reads larger;
    - petals and talismans may cross the lens only while the camera is locked (a solo finisher or a phase change), never during a boss's warning.

    Butterflies become lotus petals and paper talismans, and rainbow prism rays stay within gold, frost and crimson.
15. **Every effect ships with its sound, and big moments with music (creator, 8 Dec, received by 18:56: "all the vfx also require matching sfx and music as well").**
    - Each beat in a move's layer table gets a sound on the same frame: the windup's gather, the commit's whoosh, the impact's crack and boom, the wave's rumble and debris, the aftermath's settle. The sound beats in `specs/BOSSES.md` and `specs/PLAYER.md` are requirements, not notes.
    - Sounds are layered like the visuals: a sharp transient for the contact, a body for the weight, a tail of debris, ringing or dust. A big hit gets a short drop in the low end just before contact, the sound's version of the quiet beat.
    - Music follows the fight. Each boss has a theme and a phase-two variant (`BossMusic_<bossId>` and `BossMusic_<bossId>_P2`, which `BossMusic.luau` already reads). Ultimates, phase changes, deathblows and boss intros get short stingers timed to their one-frame shapes.
    - Sources: ElevenLabs SFX and Music inside the plan's included credits (never overage or top-ups; check usage first), or CC0 and CC-BY sounds credited in `assets/CREDITS.md`, as the project's earlier themes and effects were.

## 2. Our version: themes and palette

Each kit keeps the bar above and swaps the hue family and motifs for ours. The swatches come from the October art direction. Effects need brighter emissive versions, which the "glow" column gives (first guesses, tuned on screen).

| Kit | Dark accent | Swatch | Glow | Core flash | Motifs | Used for |
|---|---|---|---|---|---|---|
| Jade Qi | ink #252B30 | jade #668B7F | #5FE0B9 | #EFFFF8 | ink-brush strokes, calligraphy, lotus | the player's default arts and Qi skills |
| Asura crimson | black-red #1A0B0E | crimson #9E4041 | #FF3B4E | #FFE3E6 | broken seals, blood-memory threads, cracked talismans | bosses, phase breaks, broken vows |
| Ember and bronze | ink #252B30 | ember #D18A56 | #FFB066 | #FFF3DC | forge sparks, molten cracks, bell rims in aged bronze (never green) | the hammer, fire, forge bosses |
| Storm and frost | deep blue #13203A | cold sky #B7C6CA | #9FD0FF | #FFFFFF | lightning, frost stars, wind swirls | Sky Citadel, Frostmere, storm moves |
| Sacred gold | ink #252B30 | dull bronze #877151 | #FFD27A | #FFFBEA | prayer-bead chains, bell rings, a Buddha-light pillar | holy and monastery moves, Wu's court |

How the reference motifs become ours (first pass):
- ref01's black-cored X-slash becomes a brush-energy X: a soft dark wash core inside a jade or crimson glow, feathered dry-brush falloff (no hard edge or outline), one frame.
- ref09's floating petals become lotus petals.
- ref04's chains and coins become prayer-bead chains with bronze beads.
- ref04's gold pillar becomes a Buddha-light pillar over a lotus vortex.
- ref02 and ref06 fill the screen with one colour. Ours uses crimson for an asura awakening and jade for a Qi ultimate, with ink-black silhouettes.
- ref08's ice kit becomes the Frostmere frost kit.
- ref05's black hole becomes an asura void, with an ink sphere inside a crimson and bronze disc.

## 3. Rules kept from the art direction

- **Warnings read by shape and timing first.** A boss's warning is still readable in greyscale and with reduced effects. Colour is the second channel, never the only one.
- **Spectacle is for big beats.** Full-screen washes and impact frames are for ultimates, finishers, phase changes and boss signature moves. Ordinary hits get the burst, the ring and the sparks, with no screen takeover.
- **Clear the view.** Particles and debris go at the strike, not in front of the camera. The enemy's feet and the active weapon stay readable through the effect.
- **Flashes respect EffectsPreference.** Reduced-flash mode dims flash frames and washes and shortens shake.
- **PC quality first.** Mobile is deferred (creator, 8 Dec), so judge at PC quality.

## 4. Building it in Roblox

All effects come from one shared kit, `VfxKit`, so every move looks like the same game. styl-vfx owns the kit. Its plan, with the Roblox build of each primitive and its tested timeline, is `outputs/research/styl-vfx/VFX_KIT_PLAN.md`. In summary:

| Primitive | Built from | Reference |
|---|---|---|
| Slash crescent | curved Beam or crescent MeshPart with a soft dark-core texture; a glow layer around it; after-sparks | ref01, 07, 09 |
| Cross flash | two tapered hairline quads and a halo, one or two frames | ref01 |
| Impact burst | core flash, radial spike streaks, spark emitter, shock ring, smoke puffs | ref03, 08 |
| Shock ring and ground decal | expanding ring mesh, star or crack decal on the floor, dust | ref08 |
| Pillar | vertical beams and spiral, base ring, upward debris | ref02, 04 |
| Vortex and spiral | spinning spiral mesh or texture, inward particles | ref03, 04, 06 |
| Spikes and shards | shard meshes bursting from the ground or outward, Glass or Neon | ref04, 06, 08 |
| Lightning | jagged Beam chains between moving attachments that crawl | ref05, 07 |
| Smoke and dust | soft volumetric smoke flipbook (`smoke_wisp_4x4` or the soft re-bakes), shaded with real alpha falloff, no cel bands or dark edges; ground dust at contact | ref01, 07 |
| Orb and projectile | core, ring, trail, hit burst | ref04, 08 |
| Flare | four-point star flare with sparks | ref04, 05, 09 |
| Dash | wind-swirl rings, afterimage, streak | ref01, 08 |
| Petal and talisman drift | flipbook petals or paper scraps on curl noise | ref09 |
| Screen layer | flash frame, impact frame (black-white), speed lines, colour wash, vignette; builds on ImpactFrame and MangaFx | all |
| Camera | shake, FOV punch, hitstop | all |

**Textures (v1, 8 Dec 17:25; additions 17:33, 17:43, 18:00, 18:10 and 18:21).** The orchestrator drew 80 textures procedurally. They are our own work, with no third-party pixels.
- Generator: `work/vfx-kit/gen_textures.py` (numpy and PIL, deterministic).
- Output: `work/vfx-kit/textures/`, with a contact sheet at `work/vfx-kit/textures_preview.jpg`.
- They stay in `work/` until the creator approves the look. They then move to `tools/` and `assets/`, replacing the phase 5 masks from `tools/blender/build_vfx.py`.

Every texture is white or greyscale with alpha and is tinted through Color. Three kinds of layer:
- **Ink layers** (`*_core`, `void_disc`): LightEmission 0 with a dark Color.
- **Glow layers:** LightEmission 1.
- **Inked variants** (`*_inked`): retired 9 Dec (rule 9). They drew ink rims, which the creator ruled cartoonish; don't use them in game effects.

| Use | Textures | Notes |
|---|---|---|
| Beam and Trail strips (U runs along the beam, so they're drawn lying sideways) | `slash_strip`, `slash_line_core` and `slash_line_glow`, `brush_stroke` and `brush_stroke_glow`, `lightning_a` to `_d`, `energy_strip`, `cone_telegraph`, `speedlines_linear`, `needle_strip`, `flame_strip`, `ribbon_band`, `bead_chain`, `iron_chain_strip`, `dash_cone`, `lens_streak` | `energy_strip` tiles along V, for scrolling pillars. `cone_telegraph` is the floor corridor for lunges and thrusts (ref03). `ribbon_band` and `bead_chain` tile along U: orbiting energy ribbons (ref01, ref05) and prayer-bead chains (Shen's CrimsonEmbrace, Wu's BloodflameRitual; agy's `chain_link_strip`). `iron_chain_strip` also tiles along U: face-on links with side-on links passing through them, for the Chain Scythe's lights, Distant Snare and Reaper's Orbit (LightEmission 0, iron or bronze Color). `dash_cone` puts its bright point at U 1, on the fighter, and frays backward (ref07). `lens_streak` is a one- or two-frame flash for ultimates (ref04) |
| Particles (square) | `spark_streak` (head up, for VelocityParallel), `shard_a` to `_c` (tip up; their notches read as arrow cursors on Beams, so use the needles there), `needle_a` to `_c` (tip up), `impact_star` and `_glow`, `flare4`, `glow_disc`, `bubble_rim`, `void_disc`, `diamond_burst`, `slash_crescent_rim` and `_core`, `wind_arcs`, `spiral`, `snowflake6`, `cross_star`, `ink_wisp`, `salt_grit`, `blood_drop` | The crescent's leading point is at the left, with a hairline tail at the right. `snowflake6` and `cross_star` are ref08's crisp graphic motes (rule 10). `ink_wisp` (tip up) is rising ink debris after a blast (ref03); `salt_grit` is the Grave-Robber Captain's thrown salt. `blood_drop` (round head up, tail down, for VelocityParallel) is a droplet (its cel-lit shading and ink rim are retired 9 Dec, rule 9; it needs a soft-shaded redraw before use): crimson for flesh hits, bleed and deathblows, ink black for a sumi drop. All three use LightEmission 0 |
| Flipbooks (Grid4x4) | `smoke_toon_4x4` (retired 9 Dec: cel shading; use the soft smoke), `smoke_wisp_4x4` (torn edges, sparse translucent wisps, frays into rising strands; for puffs above about 4 studs), `lotus_petal_4x4` (tumble), `talisman_4x4` (a paper talisman turning end over end; its marks are lum 0.15, so tint it paper-pale) | Blender 8x8 versions are pass 2 in the kit plan |
| Ground (flat parts or decals) | `star_decal`, `seal_decal`, `crack_decal` and `_glow`, `shock_ring` and `shock_ring_broken`, `accretion_ring`, `ink_splash`, `scorch_trench` and `_glow`, `spike_ring`, `spoke_wheel` | `seal_decal` is the warning seal: double octagon, lotus petals, enso brush ring (section 6). `spike_ring` (twelve needles, long and short) is a one-frame launch or release ring (ref09 7.7 s). `spoke_wheel` is the temple-bell mandala for the supernova beat of ultimates and boss detonations (ref09 12.3 s). Both also work as camera-facing billboards. `scorch_trench` is the gouge a charge, dash or slam leaves (ref03): char tinted ink, with the `_glow` cracks cooling from ember on top |
| Mesh bands (ring, sleeve, cylinder and dome meshes) | `wind_ring`, `flame_sheet`, `swirl_shell` | `wind_ring`: U runs around the ring and tiles; the projectile wake (rule 11). `flame_sheet`: tongues up, tiles along U, for flame auras and pillars on cylinders (ref06, ref07). `swirl_shell` tiles both ways; scroll it on domes and spheres for vortex shells (ref06, ref07). It is opaque to its edges, so never lay it on a Beam, billboard or flat card (a grey square, slam v7); `swirl_shell_card` is the same swirl with a radial fade for those |
| Screen (one-frame beats only) | `speedlines_radial`, `halftone` | Ultimates, finishers and phase changes only |
| Inked variants (retired 9 Dec) | `impact_star`, `star_decal`, `seal_decal`, `slash_crescent`, `shock_ring`, `shard_a` to `_c`, `diamond_burst`, `snowflake6`, `cross_star`, `needle_a` to `_c`, `needle_strip`, `flame_sheet`, `spike_ring` | Not for game effects (creator, 9 Dec). Daylight readability comes from a soft dark body behind the glow (rule 9) |

**Performance.** Pool parts and emitters, cap the particles per effect, and clean everything up through the effect's owner.

## 5. How a move gets its VFX

1. Pick the reference beat it recreates (refNN at a time), and write the layer and timing table.
2. Build it from the kit in the sandbox.
3. Capture style frames and a video at gameplay camera. Put them beside the reference frames.
4. The orchestrator reviews first, then the creator. agy's critique is a second opinion only.
5. Run verify_all and commit through the normal landing.

## 6. Order of work and owners

**Which reference each move uses.** See the table "Which reference goes to which move" in the kit plan. It covers all 158 rows of `MOVE_INVENTORY.md`. Additions from agy's breakdowns:
- Lunges, thrusts and charges get ref03's floor corridor (`cone_telegraph`) as their warning.
- One-frame release beats (a haymaker's release, a finisher's contact) get ref03's diamond burst and halftone frame.
- Boss and mob ground warnings use ref08's crisp double-lined floor seal (`seal_decal`) with an inner ring closing inward. It replaces the 32-bar neon ring in `BossEffects.luau`.
- Baize's MeteorPounce, now a flat frost cylinder, gets the seal first. On impact it gets a ring of eight ice spikes and two spinning crescents (ref08 section 8).
- Dashes, air-dashes and the Catalyst and WarFan projectiles get ref08's ring wake (`wind_ring`), recoloured per region.
- Pulls and gravity wells draw their pull radius on the floor from the first frame. The core's quick 0.25 s contraction just before it bursts is the cue to dodge (ref05 section 8). They are boss ultimates and phase changes only, never fast melee.
- Beam lanes and cleaves (ref09 section 8): a narrow floor corridor with rising ink-and-bronze posts at its edges, wind lines tightening toward the centre line, then a one-frame five-point star and a bell chime about 0.15 s before the beam fires. The lane's width and the firing beat read in greyscale.
- Boss phase changes (Shen's Sundered Host first) use ref09's opening: an ink-brush rift that widens, eyes in the dark, and one black-on-white impact frame. A phase change is a shared beat, so a short camera hold is allowed there.
- agy's draft boss specs (`specs/BOSSES.md`, 56 rows) give each boss move its warning, layers, timings, sounds and missing cue fields. Its section 9 lists ten server cue gaps for Combat Systems.
- agy's draft player specs (`specs/PLAYER.md`, 102 rows) cover player combat, abilities, movement and feedback in the same format, with timings read from `WeaponSchema`, `SpellSchema` and `Tempo`. Its last table lists 14 missing client hooks and cue fields.

**Gate.** The creator approves one proof before anything rolls out: the ColossalHammer slam rebuilt on the kit, shot beside its reference frames, with its sound laid on the video's beats (rule 15). The earlier hammer look was rejected on 8 Dec.

| Order | Work | Owner |
|---|---|---|
| 1 | Textures v1; reviews; agy's clip study | orchestrator |
| 1 | `VfxKit` primitives and the slam proof in the sandbox (from the 17:18 Studio slot) | styl-vfx |
| 1 | Server cues: `BossStrike` from `BossAttackService.strike`, and `kind`, `radius`, `x`, `z`, `impact` on AIService telegraphs | Combat Systems (briefed 17:22) |
| 1 | The slam proof's sounds on its beats, laid on the v6 video; the audio plan for every spec row and each boss's music (`specs/AUDIO.md`) | elevenlabs-sfx (audio owner) |
| 2, after the creator's yes | Upload batch; the slam wired in through BossEffects; verify_all | styl-vfx |
| 2, after the creator's yes | Sound uploads for the slam; each move's sounds then follow its VFX through the same review | elevenlabs-sfx |
| 3 | Boss perilous strikes on the `BossStrike` cue, then each boss's signature moves | each boss's session: Wu and Twins, Wyrm, Titan, Shen (orchestrator) |
| 4 | Player weapon arts and heavies, then dash, landing and hit reactions | styl-vfx, with Combat Systems for cue fields |
| 5 | Mob and miniboss ground telegraphs | styl-vfx on Combat's telegraph fields |
| 6 | Feedback moments: level up, pickups, rest, objectives | game-ui |

Ultimates, finishers and phase changes, the screen-filling beats, come with each owner's step 3 or 4, inside the spectacle rule (section 3).

Per-clip breakdowns are in `refs/refNN.md`. agy watched each video and its full-size frames for these, on 8 Dec from 16:57.
