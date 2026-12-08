# Anime VFX and animation pipelines: research for the VFX pass

8 Dec 2026. Asked for by the creator: study yorusdevs (YouTube) and @momentumcash (TikTok), look at the VFX and animation packs shared on Discord and elsewhere, understand the style, then iterate. This is a companion to [VFX_STANDARD.md](VFX_STANDARD.md), which says what our effects must look like. This file says **how to make them and how to iterate**, what the two creators teach, and which packs and tools our licence rules allow.

See also [DISCORD_FINDINGS.md](DISCORD_FINDINGS.md): what the YorusDevs, Patrick's Brain and Vanta Studios servers offer the whole game (model sheets, simulated-player tests, game feel, critic agents), with licence verdicts for every repo found there. The flipbook packer from this file's iteration loop is `tools/vfx/make_flipbook.py` ([docs/vfx/MAKE_FLIPBOOK.md](../../../docs/vfx/MAKE_FLIPBOOK.md)).

**What was read**
- yorusdevs: 4 long videos, read from their full transcripts and descriptions, plus the channel's VFX search (13 results, the shorts repeat the long videos).
- @momentumcash: 8 videos. Captions were read from frames, or from the page's own subtitle file for one video. Nothing was downloaded, and no sign-in was used.
- Packs and licences: a Sonnet subagent's web search, with notes in section 5. Discord servers were not joined.

"photokraft" in the brief is **PhotoCraft** (github.com/storytold/photocraft): an open-source image editor written in Rust, under the Apache-2.0 licence, with an MCP server. yorusdevs uses a fork of it called Yorusphoto.

## 1. Who these sources are

- **yorusdevs** (YouTube, 4.4k subscribers, 139 videos) makes a Roblox sword game and an FPS almost entirely through Claude (Opus 5.5, Fable 5.2), Codex, Blender and Unreal. Every video is a workflow plus "what to tell your AI". It is the closest match to how this project works.
- **@momentumcash** ("Prompt Wizard", TikTok, 15k followers) posts 15–25 s Claude prompt recipes for Roblox devs. They are short and generic, but four apply to us: the Animation Critic Method, real footage as animation reference, the silhouette critic for models, and the "AI slop test".

## 2. yorusdevs VFX pipeline A: drawn textures, all white, layered

Video: "How Opus 5.5 drew every visual effect in my Roblox game" (youtube.com/watch?v=7VQpF5ERE0M). About 500 textures and 37 VFX packs were drawn with code; no image generator was used.

1. **Draw with code, not with an image generator.** A generator gives one flat picture with one colour and no timing. A good effect is layers, each with its own colour and timing. The agent drives PhotoCraft through its MCP: it writes each outline as a list of points, the editor fills it, and the agent screenshots the result.
2. **His slash rules (his own notes, which fixed the "banana"):**
   - no symmetry;
   - a thick head and a long thin tail;
   - edges torn *along the flow*, never with square bites;
   - small rips inside the shape so it reads as fast;
   - four separate layers: rim, body, hot core, glow.
3. **Everything is drawn white.** The game tints each layer (blue, fire, poison, void), so one drawing serves every kit. For us, one jade, crimson, ember, storm or sacred-gold kit is just a colour set over the same white sheets (VFX_STANDARD section 2).
4. **4x4 flipbook, 16 frames:** the effect grows in, lives, then breaks apart. Both ends of the shape taper to a point on every frame, because a flat end shows where the frame cuts it off.
5. **In game:** the layers are stacked on the actual swing and played together. The same method covers hits, smoke, ground marks, lightning and tornadoes.
6. **What the AI gets wrong, and his checks:**
   - It has no taste and will say "done" too early. One of his notes on a ring was that it looked like Nintendo 64.
   - Paint that touches the canvas edge shows as a visible box. Keep everything at least 4 px from the edge, and check every sheet.
   - **Red drops on a red slash read as blood, and he got a Roblox account warning for it.** Red is only ever glow, flame or smoke, never droplets. This matters for our Asura crimson kit.

## 3. yorusdevs VFX pipeline B: simulate, film, matte, flipbook

Video: "Best AI method for VISUAL EFFECTS for roblox or any game" (youtube.com/watch?v=DKJsMwCeQRM). 29 effects were made in one day; the explosion took 8 attempts and most took 1–2.

1. **Start from a real reference video.** The agent watches it frame by frame at 0.1 s, writes down everything it sees, and is told to reach the reference's quality, not to copy what already exists. (Our nine refNN clips are exactly this; see VFX_STANDARD.)
2. **Build the effect in a real VFX tool, then bake it.**
   - He uses Unreal Niagara. Unreal's Python cannot author Niagara directly, so the agent builds through Unreal's legacy-Cascade converter. A headless tool opens Unreal, builds the effect, steps time, renders every frame and closes, keeping every take.
   - **Our equivalent:** Blender. Unreal is not installed on this PC, and Blender is already driven headless and through the MCP. EEVEE with a toon shader, geometry nodes or particle systems gives the same "real 3D, flattened by the camera" result.
3. **The anime look rules (the core of the style):**
   - **Flat colour in three tones, lit from one side,** like cel shading: white and yellow at the centre, red and orange outside, cooling to near black.
   - **Lumpy outlines with holes eating into them,** so smoke breaks apart like clouds rather than fading.
   - **Light at full strength from the first frame, then it cuts.** It never fades, which is what makes it hit hard. This agrees with VFX_STANDARD rule 1.
   - **Real 3D shapes:** lobes, domes and petals that fly outward. The camera flattens them into frames. His "ice dome" is a flat picture that draws a ball on itself.
4. **The black-and-white matte trick.** Transparent effects can't be filmed directly, so each frame is rendered twice: once on black and once on white.
   - Per pixel, alpha = 1 − (white − black), and colour = black ÷ alpha.
   - The result is a clean cutout that keeps both the dark streaks and the soft glow.
   - This is how we can keep **dark cores inside bright glow** (VFX_STANDARD rule 2) in a sheet with an alpha channel.
5. **Sheets:**
   - 16 frames on one 4x4 sheet, played as a ParticleEmitter flipbook. A 48-frame explosion is three sheets played in sequence.
   - Play 16 frames at 20–30 fps.
   - A loop blends its last frames into its first.
   - A one-shot starts on frame 2, because frame 1 is left over from the warm-up.
   - An aura's edge is a new shape on every frame, which is what makes it crackle.
6. **Big powers (waves) are 3D meshes, not sheets.**
   - A flat sheet is a thin line from behind, so each wave piece switches to a new shape every few frames. It flashes rather than bounces.
   - Around it go the sub-effects: shock rings, dust, wind lines and sparks.
   - The head of a wave gets a 3D shield shape (six glass blades from a Blender script), a white-hot ball behind it, and a glowing source at the hands, so the wave never starts from a flat end.
7. **Slashes ride the blade.** Track the blade's tip and guard through the swing and lay the slash between them, rebuilt every frame so there is never a gap. Our Sanguine crescent and weapon trails should follow this.
8. **His failures, which are useful warnings:**
   - The aura edge took nine tries. It came out spiky, then hair-thin, then too literal a copy of the reference picture.
   - Particle Size scaling: he found the rendered particle twice the size he expected ("size is half its width"), which left the aura's feet under the floor. Measure one particle in Studio before sizing a kit.
   - Unreal left a crash window open after every run until the tool learned to clean up after itself.
   - A wind effect looked like a gun sight from behind.

## 4. Animation pipelines (yorusdevs and @momentumcash)

| Method | Source | What it does | Our verdict |
|---|---|---|---|
| Retarget existing clips | yorusdevs, "How I made all my Roblox sword animations" (X8L-mP92zcA) | Export every bone of an Unreal-mannequin clip (71 bones) frame by frame with headless Python, then fold it onto R15's 15 parts. Put the hands on the weapon first, then bend the arms to reach it. Check every frame for the blade passing through the body: 1,700 bad frames fell to 67. The sword path is part of the clip data, so the server's hit uses the same blade the player sees. | **Adopt the method**, with sources limited to CC0, CC-BY or MIT clips (section 5). The hands-first IK, blade-body check and server blade path all fit Combat Systems. |
| FreeMoCap | same video; freemocap.org | Free multi-camera markerless capture to a Blender skeleton. Point each R15 part at the tracked dots, put the lowest foot on the floor every frame, and keep the last good bend when an arm is straight. | **Allowed as a local tool** (AGPL-3.0 tool; its output is ours). Needs 2–3 cameras and the creator's own filming. |
| RGB MoCap + "Keyframe Coach" | yorusdevs, "BEST NEW AI for character ANIMATIONS" (Q3OczJ2nV-A) | Capture from one video. The cleanup pass is the useful part: plant feet where they touch the ground; lift swing feet a little; remove one-frame twitches (one frame flipped an arm 130°); check every frame for teleports and interpenetration. | **Copy the cleanup checks into our animation tests.** Capture is not usable: the app is MIT, but most of its models (SMPL-X and others) are non-commercial. His R6 "fake joint" trick slides the arm block toward the elbow, which **breaks our joint-chain rule** (no limb translation). Do not use it. |
| Kimodo (NVIDIA) | yorusdevs, "Roblox's New AI vs NVIDIA's FREE AI Animations" (pfxclxnZYxs) | Text to motion on our own PC (77 joints). He retargets by pointing each R15 part at its joints, scaling by leg length and standing the feet on the floor. Smoother than Roblox's model. Needs a GPU and Meta's Llama 3 text model. | **Possible.** The code is Apache-2.0; the SOMA-RP weights use the NVIDIA Open Model License, which allows commercial use. The SMPL-X weights are R&D-only, so excluded. Llama 3 has its own licence. Creator decision before installing. |
| Roblox "generate animation" (Studio beta, via the Studio MCP) | same video | R15 clips straight from a prompt. Bigger and more dramatic, but rough. A head went through the floor. | Every clip is **saved to the account** (like generate_mesh). Fine for a reference pose, not for shipping. |
| Video model as reference (Kling) | Q3OczJ2nV-A | Generate a clean reference video when no real one exists. Grey mannequin with visible joints, one continuous shot, a still camera at waist height to the side, the whole body in frame. Start and end on the same pose so the clip loops. | Paid service. **Skip** unless the creator wants it. The framing rules still apply to any reference we film or pick. |
| **Animation Critic Method** | @momentumcash, "The Animation Critic Method" (193k views) | Claude builds the clip in Blender. A *separate* critic agent reviews it frame by frame for stiff movement, awkward poses and unnatural transitions. Claude fixes the keyframes and curves, and the loop repeats until the critic passes it. | **Adopt.** It matches our agy video critique. One commenter notes that telling the agent "this is a 2/10, make it 9/10" raises the bar. |
| Real footage first | @momentumcash, "Make Your Roblox Animations 10x Better" | Study real footage of the move; write down keyframes, timing and body positions; build from that in Blender. | **Adopt.** Same as yorusdevs step 1, and our CLAUDE.md animation rules already ask for a reference pack study. |
| IK for life | @momentumcash, "Make Your Game Feel Like GTA 6" (129k) | IK feet on uneven ground, heads turning toward nearby things, hands adjusting on interaction. | Useful for Combat Systems. Note from memory: in Studio our R15 joints run on AnimationConstraint, and foot placement does not run there yet. |
| Silhouette critic for models | @momentumcash, "The Ultimate 3D Model Workflow" | Reference image, then a clay model, then critic agents compare both silhouettes until shape and proportion match, then textures. | Already our method (0XKENSE1_NOTES, silhouette IoU). |
| AI slop test | @momentumcash (212k) | A sub-agent plays as a sceptical 16-year-old who assumes the game is AI-made and lists every giveaway: generic UI, mixed art styles, models that don't fit. Fix the biggest giveaways first. | **Adopt as a VFX review pass:** ask the critic which effects look like default Roblox parts. That was the creator's complaint about the hammer slam. |

## 5. Packs and licences (strict reading of our rules)

Full table with source links: [PACKS_LICENCES.md](PACKS_LICENCES.md) (Sonnet subagent, 8 Dec). Summary:

- **We may import:**
  - Kenney Particle Pack, CC0 (kenney.nl/assets/particle-pack): glows, sparks, rings, smoke.
  - Kenney Smoke Particles, CC0 (confirm on the page before import).
  - Brackeys VFX Bundle, CC0 as stated (brackeysgames.itch.io/brackeys-vfx-bundle). It repackages Kenney, Picster, Thomas Iché and CodeManu, so check each file's original source.
  - Individual OpenGameArt listings marked CC0, one at a time. Most are pixel art, so they suit us poorly.
- **Creator decision:** Quaternius animations use a permissive custom licence (commercial use allowed, no resale) that is not CC0, CC-BY or MIT by name.
- **Reference only, never import:**
  - every Discord pack (no licence text, usually just "free to use");
  - the DevForum flipbook and mesh packs, VFX Forge, Sine VFX, the 1000-texture plugin and Beziers (paid or no licence);
  - BuiltByBit packs (paid);
  - Creator Store VFX (barred);
  - Mixamo, the Bandai Namco and Rokoko clips, and RancidMilk/CMU (non-commercial or unclear).
- **No free anime combat VFX or animation pack passes our rules.** We make our own, which pipelines A and B make practical.
- **Tools, which are allowed locally:**
  - PhotoCraft (Apache-2.0); Krita or Photopea for painting;
  - Blender plus a sprite-sheet add-on (GPL tools are fine);
  - ImageMagick `montage` for sheets;
  - FreeMoCap (AGPL-3.0);
  - EmberGen is paid (about $300), so no.
- Roblox limits:
  - images upload at a maximum of 1024x1024;
  - flipbook layouts are Grid2x2, 4x4 or 8x8; a 4x4 sheet at 1024 gives 256 px frames;
  - leave padding between frames to stop edges bleeding.

## 6. How we iterate (proposed loop for styl-vfx and Combat Systems)

One effect at a time, named by the refNN clip it recreates (VFX_STANDARD).

1. **Read the reference.** Write a frame-by-frame breakdown of the refNN clip at 0.1 s (agy, or Claude from `work/vfx-ref/frames/`): layers, each layer's start and end frame, shapes, tones and camera.
2. **Draw the textures** as white layers (rim, body, hot core, glow). Use code-drawn shapes for slashes, rings and shards (PhotoCraft MCP or Python with Pillow). Use Blender EEVEE toon renders for smoke, explosions and auras, filmed on black and on white and matted.
3. **Check every sheet automatically:**
   - nothing within 4 px of the edge;
   - both ends taper;
   - loops are seamless;
   - one-shots start on frame 2;
   - no red droplet shapes.
4. **Build in the VFX sandbox:**
   - stack the layers;
   - tint them per kit;
   - peak on frame 1, then cut;
   - use 3D meshes for waves and pillars, with shapes swapped every few frames;
   - lay slashes between the blade's tip and guard;
   - add sub-effects (shock ring, dust, sparks, ground decal), then the camera beat (flash or impact frame, FOV punch, shake, hit-stop).
5. **Critique, as the Animation Critic and slop test describe:**
   - record a matched-camera video beside the refNN frames;
   - a *separate* critic scores it 1–10 against the reference and names the worst three problems;
   - fix them and repeat, capped at three rounds per effect (from the 0xkense1 rule);
   - agy gives a second opinion on the video;
   - **the creator's eye is the final pass.** Numbers and critics alone produced the hammer slam the creator called terrible.
6. **Land it** only after the creator has seen the side-by-side.

## 7. Ten things to take from this

1. Draw VFX textures white and tint them in game: one sheet set, five kits.
2. Four separate layers per effect (rim, body, hot core, glow), each with its own timing.
3. Flat three-tone cel colour lit from one side, cooling to near black at the edges.
4. Light at full on frame 1 that cuts out instead of fading; outlines that break up with holes.
5. The black-and-white render matte, to keep dark cores and soft glow in one alpha sheet.
6. 4x4 sheets at 20–30 fps: loops blended, one-shots from frame 2, aura edges new every frame.
7. Waves and pillars as 3D meshes whose shapes flash between forms, wrapped in sub-effects.
8. Slashes laid between the blade's tip and guard every frame.
9. Animation from reference footage or licensed clips, then cleanup (planted feet, no twitches, no teleports, no blade through the body), then a separate critic loop. Never the R6 fake-joint slide.
10. Safety and licence checks: 4 px edge margin, red only as glow or flame, and only Kenney or other CC0 sources.

## Sources

- yorusdevs channel: youtube.com/@yorusdevs. Videos: 7VQpF5ERE0M (drawn VFX), DKJsMwCeQRM (Niagara bake), X8L-mP92zcA (sword animations, FreeMoCap), Q3OczJ2nV-A (RGB MoCap, Keyframe Coach), pfxclxnZYxs (Kimodo vs Roblox prompt-to-animation).
- @momentumcash: tiktok.com/@momentumcash. Videos 7709394346436480286 (Animation Critic), 7710896730773966111 (real footage), 7714532769426132255 (3D model workflow), 7716181168953101598 (IK), 7709030206668934431 (slop test), 7710828318739664158 (maps feel alive).
- Tool licences, checked on GitHub on 8 Dec 2026:
  - storytold/photocraft: Apache-2.0;
  - nv-tlabs/kimodo: Apache-2.0 code, with per-model weight licences in its README;
  - freemocap/freemocap: AGPL-3.0;
  - toyxyz/toyxyz_RGBMocap: MIT for its own code, with models under their own licences.
- Packs:
  - kenney.nl/assets/particle-pack;
  - brackeysgames.itch.io/brackeys-vfx-bundle;
  - quaternius.com/license.html;
  - devforum.roblox.com/t/advanced-impact-frames/2468478 (six impact-frame methods);
  - devforum.roblox.com/t/particles-flipbook-release/2029388 (flipbook limits).
