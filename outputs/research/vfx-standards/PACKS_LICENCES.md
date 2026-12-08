# VFX and animation packs research (8 Dec 2026)

Method: web search plus page fetches. No downloads, no sign-ins, no Discords joined. Where a claim comes from a search summary and not a fetched page, it is marked (search). Licence column = what the asset's own page states.

## 1. Free VFX and animation packs and their licences

| Pack | URL | Price | Licence as stated | Passes our rule? |
|---|---|---|---|---|
| Kenney Particle Pack (80 sprites) | https://kenney.nl/assets/particle-pack | Free (optional donation) | CC0, per the page | YES. Soft glows, sparks, rings, smoke; good bases for rims and flashes |
| Kenney Smoke Particles (70 files) | https://kenney.nl/assets/smoke-particles | Free | CC0 (search) | YES (confirm on page when importing) |
| Brackeys VFX Bundle v1 (26 MB) | https://brackeysgames.itch.io/brackeys-vfx-bundle | Name your price (zero allowed) | CC0; page says attribution not required. Credits Kenney, Picster, Thomas Iché (flipbooks), CodeManu (spritesheets) | YES for the bundle as stated. It is a repackage, so check each source's own page before importing a given file |
| Unity "Free VFX image sequences and flipbooks" by Thomas Iché (28 sequences, 2016) | https://unity.com/blog/engine-platform/free-vfx-image-sequences-flipbooks | Free | Page says "some" sequences are CC0 and does not mark which. Links the CC0 1.0 deed | UNCLEAR per sequence. Only usable if a given sequence is confirmed CC0. The Brackeys bundle redistributes some under CC0, which helps but is second-hand. Photoreal fire and smoke, so mostly wrong for anime anyway |
| OpenGameArt CC0 explosion and smoke sheets (e.g. Fire Smoke Animations by Reactorcore) | https://opengameart.org/content/fire-smoke-animations | Free | CC0 on that listing (search). Pixel-art style | Passes, but wrong style. Check each listing's licence badge, since OGA mixes CC0, CC-BY, GPL and CC-BY-SA |
| Roblox DevForum "Open-Source Mesh Flipbook Pack" (Pew) | https://devforum.roblox.com/t/open-source-mesh-flipbook-pack/3635032 | Free (optional 10 Robux gamepass) | None stated. "Open source" in the title only | NO. Unclear. Study the technique only |
| Roblox DevForum "2 Free Realistic Flipbook Particle Explosions" | https://devforum.roblox.com/t/2-free-realistic-flipbook-particle-explosions/3035597 | Free | No formal licence. Author says no credit needed and "use it in any game" | NO. "Free to use" without licence text. Useful as proof that Blender Cycles with transparent background, to a sprite sheet, works |
| VFX Editor (DevForum, GitHub or Marketplace) | https://devforum.roblox.com/t/vfx-editor-all-your-vfx-needs-in-one/3103467 | Free (no price stated) | None stated on the post, tagged "opensource". The GitHub repo licence was not checked | TOOL ONLY, and licence unverified. Do not import its textures. Noted as the source of the EmitCount/EmitDelay attribute convention |
| "VFX animation plugin, library with 1000 textures, 480 flipbooks" | https://devforum.roblox.com/t/vfx-animation-plugin-library-with-1000-textures-480-flipbooks/3547230 | Paid, 3,000 Robux (about $7-8) | No licence for the textures. Author says they were gathered from "open source vfx" via RoVFX, licences not named | NO. Paid and unclear provenance |
| VFX Forge (zilibobi) | https://zilibobi.itch.io/vfx-forge and https://devforum.roblox.com/t/plugin-vfx-forge-an-advanced-custom-vfx-system/3867553 | Paid. Itch page no longer sells it, purchase moved to zili.dev/forge. Search showed $16.67 | No licence terms on the page | NO. Paid. Its docs (https://zilibobi.github.io/forge-docs/effects/particle) are fine to read as reference |
| Sine VFX (14k+ assets) | https://devforum.roblox.com/t/plugin-sine-vfx-a-vfx-plugin-for-roblox-studio-and-library-with-14k-assets/4803771 | $7 on Creator Store | None stated, asset source not stated | NO |
| Beziers / "Advanced VFX plugin 10,000+ assets" | https://devforum.roblox.com/t/beziers-advanced-modular-vfx-plugin-10000-assets-add-ons/4180222 | Paid (thread is the same lineage as the 1000-texture one) | Not stated | NO |
| BuiltByBit Roblox VFX packs (RPG & Combat Effects Pack $3.99, Kanji VFX pack $4.99, Ultimate VFX Pack, 100+ Combat VFX) | https://builtbybit.com/resources/roblox/animations-vfx/ | Paid. No free anime combat VFX pack found in search | Standard BuiltByBit EULA | NO. Paid |
| Roblox Creator Store VFX models | n/a | Free or paid | Roblox terms | NO. Barred by our rule |
| Discord-distributed packs | not inspected | varies | no licence text, typically "free to use" | NO by default. Could not verify without joining servers. Treat all as reference only |
| ZonitoVisuals flipbook previewer | https://devforum.roblox.com/t/zonitovisuals-a-flipbook-previewer-particle-library-plugin/2998271 | not checked | not checked | Unverified. Not recommended |

Animation and mocap sources

| Source | URL | Price | Licence | Passes? |
|---|---|---|---|---|
| Quaternius (Universal Animation Library 2, Universal Base Characters, others) | https://quaternius.com/ and https://quaternius.com/license.html | Free (Patreon optional) | NOT CC0. Quaternius Asset License v1.0: commercial use and modification allowed, no attribution needed, no resale or redistribution as standalone assets | BORDERLINE. Permissive custom licence, not CC0/CC-BY/MIT by name. Creator decision needed. Fine to study. Do not republish the clips as assets |
| RancidMilk "Massive Library of Free 3D Character Animations" (2,000+ clips from CMU mocap on a CC0 Quaternius model) | https://rancidmilk.itch.io/free-character-animations | Free | Use, modify, redistribute allowed, no resale as-is. Not plain CC0 (search). Underlying CMU terms not verified | UNCLEAR. Reference only until the CMU data licence is checked |
| Bandai Namco Research motion dataset (3,000+ BVH, includes fighting) | https://www.cgchannel.com/2022/05/download-3000-free-mocap-moves-from-bandai-namco-research/ | Free | Research and personal use (search). Licence files not read | NO for the game. Likely NC |
| Rokoko free fight animations (10 and 13 clips) | https://www.rokoko.com/resources/motion-library-10-free-fight-and-weapon-animations | Free | Not stated in results | UNCLEAR. Reference only |
| Mixamo | Adobe community thread: https://community.adobe.com/t/mixamo-discussions/mixamo-faq-licensing-royalties-ownership-eula-and-tos/td-p/13234775 | Free, Adobe account | Forum answers: usable in commercial games if embedded. Raw files must not be redistributed. Newer terms bar AI training | NO. Not CC0/CC-BY/MIT, and requires sign-in. Roblox ships clips as uploaded assets, which is a grey area. Skip |
| BuiltByBit R15 combat packs (Godly Warrior $19.99, Combat Moveset 69, Soul Sword 184, Cursed Combat 100) | https://builtbybit.com/resources/godly-warrior-animation-pack-r15.112908/ | Paid | EULA | NO. Paid. No free community R15 anime pack found |

Animation tools: Moon Animator 2 is paid, about $30 on the Creator Store (secondary sources: https://thetoolstrunk.com/how-much-is-moon-animator/). Apex Animator is a free plugin (https://devforum.roblox.com/t/plugin-free-apex-animator-physicslive-recording-dynamic-rig-parenting-face-animation-ikfk-many-more/4918289, licence not checked). Search found nothing named "STYL"; our project already uses STYL Pro per memory.

## 2. The anime Roblox VFX technique stack

Sourcing caveat: most community posts say how, but few state numbers. Items marked (search) came from search summaries, not a fetched page.

- **Flipbooks.** Roblox flipbook sheets must be square, power-of-two, 8x8 up to 1024x1024. Layouts are Grid2x2, Grid4x4, Grid8x8. Leave a little padding between frames to avoid edge bleed. Source: https://devforum.roblox.com/t/particles-flipbook-release/2029388. ParticleEmitter exposes FlipbookLayout, FlipbookMode, FlipbookFramerate, FlipbookStartRandom, FlipbookBlendFrames: https://create.roblox.com/docs/reference/engine/classes/ParticleEmitter. OneShot mode spreads frames across the particle lifetime (search, https://allthings.how/jujutsu-shenanigans-how-to-use-the-particle-emitter-in-the-skill-builder/).
- **Glow vs dark.** LightEmission brightens overlapping particles (additive-like); LightInfluence 0 ignores world lighting; ZOffset shifts depth; LockedToPart false leaves particles in world space (same docs page). The "black core, bright rim" look is built as two stacked emitters or meshes: a dark, LightEmission 0, opaque-ish core and a larger additive rim. I found no DevForum post that teaches this by name, so it is our synthesis, not a quoted practitioner recipe.
- **Mesh VFX.** Slashes are flattened or deformed meshes ("crescents") with an alpha texture, often animated in Blender then imported. A decal or texture script fades transparency. Guides: https://devforum.roblox.com/t/how-to-make-animated-slashes-20/1880010 and https://devforum.roblox.com/t/how-to-make-animated-slash-effects-with-only-blender/1794034 and https://devforum.roblox.com/t/crecent-sword-slash-effect/1113871.
- **Mesh shock rings.** Tweening a mesh Size makes it stretch and distort; commonly advised to use a mesh with correct bone/size scaling or a particle, and keep a separate invisible hitbox for damage (https://devforum.roblox.com/t/how-do-i-prevent-mesh-distortion/3172303).
- **Beam scrolling.** Beam.TextureSpeed moves the texture from Attachment0 to Attachment1, negative reverses. Rule of thumb from a thread: velocity = TextureLength x TextureSpeed. A beam off screen stops updating its offset (https://devforum.roblox.com/t/beam-texture-desyncing-bug/334457, https://create.roblox.com/docs/reference/engine/classes/Beam).
- **Scrolling on meshes.** Texture instances on meshparts can be offset to fake scrolling; native scrolling was a feature request (https://devforum.roblox.com/t/scrollable-textures-for-meshparts/2820890).
- **Mesh flipbooks.** Roblox has no native mesh flipbook; the community loops through textures on a mesh via a module (see Pew's pack above). Tooling: VFX Forge lists a "mesh flipbook importer."
- **Impact frames.** The best single thread lists six methods: Color Correction with saturation, then black or white Lighting; Highlights to recolour objects; hand-drawn frames made in Photopea; desaturated captured frames with sketch filters; two stacked Color Corrections; and a Creator Store pack. Source: https://devforum.roblox.com/t/advanced-impact-frames/2468478. Another thread notes Color Correction alone hides effects and only affects characters (search, https://devforum.roblox.com/t/recreate-impact-frame-and-chromatic-aberration-effect-in-roblox-studio/2892126). A drawn-frame approach flashes 1-2 ScreenGui images on a camera keyframe (search, https://devforum.roblox.com/t/how-could-i-implement-drawn-impact-frames/2591414).
- **Hit stop.** Practitioners set the AnimationTrack speed to 0 via AdjustSpeed(0) for a few frames, then restore. Pitfalls: it may continue a beat before freezing, and it did not pause with PlatformStand (search, https://devforum.roblox.com/t/how-to-freeze-animation-in-current-time/1295624, https://devforum.roblox.com/t/platformstand-animation-not-pausing-with-adjustspeed0/2094601).
- **Camera shake and FOV.** Open-source rig with shake and FOV tweening: https://devforum.roblox.com/t/open-source-in-game-camera-rig/1001900. A layered-camera-effects resource: https://devforum.roblox.com/t/motionfx-layered-camera-effects-shakes-impacts-injuries-overlays/4940819. Nullscape bell recreation ties FOV to shake strength: https://devforum.roblox.com/t/recreating-the-camera-shake-effect-of-the-bell-in-nullscape/4555948.
- **Emit convention.** A script walks GetDescendants(), and for each ParticleEmitter calls :Emit(EmitCount attribute), delayed by task.delay(EmitDelay attribute), falling back to Rate. EmitDuration also appears. The names are a community habit, not an engine API; VFX Editor 1.0.5 reads them (https://devforum.roblox.com/t/how-can-i-emit-particles-properly/3548786, https://devforum.roblox.com/t/vfx-editor-all-your-vfx-needs-in-one/3103467, https://vfxer.gitbook.io/plugin/attributes). Official burst tutorial: https://create.roblox.com/docs/tutorials/use-case-tutorials/vfx/use-particles-for-explosions. Remember particle emitters created only on the server do not replicate to clients in some setups (Pew's pack notes this).
- **Community plugins.** VFX Editor (free, GitHub), VFX Forge (paid), Sine VFX (paid, $7), the 1000-texture plugin (paid, $7-8), Beziers (paid), Moon Animator 2 (about $30). None of their texture libraries are licensed for us.

## 3. Making textures and flipbooks outside Roblox

- **Blender.** The explosion pack author above rendered Cycles with a transparent background, converted frames, then built the sheet in Photoshop with a sprite-sheet plugin. For anime smoke, render EEVEE with a toon/emission look into an image sequence. Blender Compositor or ImageMagick `montage` can tile frames into a grid (tool knowledge, not sourced). Blender add-ons: Sprite Sheet Generator is GPL v3, needs armature (https://extensions.blender.org/add-ons/sprite-sheet-generator/), Sprite Sheet Maker (https://extensions.blender.org/add-ons/sprite-sheet-maker/), Sequenced Bake. GPL add-ons are allowed as local tools under our rules.
- **Hand-painted.** Photopea is a free online Photoshop clone (named in the impact-frame thread); Krita is a free painter. Paint on black or transparent, export alpha PNG. Use a power-of-two sheet.
- **EmberGen (JangaFX).** Real-time smoke and fire sim with flipbook export. Search says about $300 perpetual, indie under $1M revenue, with older figures $199.99-$299.99; exporting needs a licence (https://80.lv/articles/jangafx-reduces-the-price-of-embergen-for-indie-users). Paid, so not for us.
- **Unreal Niagara baking.** Not researched in depth. Unity's VFX Toolbox sequencer built the Iché flipbooks.
- **Roblox limits.** 1024x1024 maximum flipbook texture; 8x8 grid maximum means 64 frames per sheet at 128x128 each if the sheet is 1024. Smaller sheets use less memory. Docs give no particle-count caps in what I fetched. Emitter budget: alive particles are about Rate x Lifetime (ParticleEmitter docs). Roblox image upload limits beyond flipbooks were not verified.

## 4. Top 10 techniques to adopt

1. Two-layer glow: dark LightEmission-0 core mesh or emitter plus an additive larger rim (our synthesis).
2. Hand-painted 8x8 flipbooks for smoke, slash and spark at 1024 or 2048-down-to-1024, painted in Krita or Photopea.
3. Mesh slashes and spirals made in Blender, with fading transparency and UV scroll; never tween mesh Size on distorted meshes without checking.
4. Beam TextureSpeed for lightning and spirals; keep off-screen beam desync in mind.
5. Impact frames as 1-2 frame ScreenGui drawn images, not Color Correction alone.
6. Hit stop via AdjustSpeed(0) with a short wait, with a duplicate frame after markers.
7. Camera shake plus FOV punch tied to hit strength.
8. A small EmitCount/EmitDelay attribute module so Blender- and Studio-authored VFX stay data-driven.
9. Highlight flashes on the target on hit.
10. Shock rings as short particle bursts or meshes with a separate hidden hitbox.

## 5. Packs we may legally import (strict reading)

- Kenney Particle Pack, CC0: https://kenney.nl/assets/particle-pack
- Kenney Smoke Particles, CC0 (confirm on the page): https://kenney.nl/assets/smoke-particles
- Brackeys VFX Bundle, CC0 as stated: https://brackeysgames.itch.io/brackeys-vfx-bundle (check the original source of each file before use)
- Individual OpenGameArt CC0 listings, case by case.

Borderline, creator decision: Quaternius Asset License (permissive, custom, not CC0/CC-BY/MIT by name).
Reference only, never import: everything else above.

Gaps: Discord packs, Roblox Creator Store licences, the Unity Iché per-sequence CC0 list, the VFX Editor GitHub licence, CMU mocap licence and any Niagara bake workflow were not verified.
