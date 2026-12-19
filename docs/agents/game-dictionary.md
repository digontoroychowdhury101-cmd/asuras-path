# Game dev dictionary (Hypercho)

Creator, 19 Dec 2026: use the Hypercho Game Dev Dictionary when coding. Look a technique up before
you name it or pick its numbers, and start from the entry's typical values, then tune on film.

It is a reference, read over HTTP. Nothing is installed: no MCP server and no CLI download.

## Look up

- One entry, with "what" and "implement" notes: `curl -s "https://api.hypercho.com/dictionary/games?slug=hit-stop"`
- Search: `curl -s "https://api.hypercho.com/dictionary/games?q=camera+shake"`
- One category: `curl -s "https://api.hypercho.com/dictionary/games?category=game-feel&limit=1000"`
- Categories: `curl -s "https://api.hypercho.com/dictionary/games?categories=1"`
- A plain list call returns 50 terms and `limit=1000` stops at 200, so list by category. On 19 Dec the
  28 categories held 411 terms. A local slug list is in `work/orch_v/hypercho_terms.txt`.

## Rules

- Our rules win where they disagree: the creator's decisions in `CLAUDE.md`, the fairness rules in
  `work/orch_v/PHASE2_RULES_2026-12-19.md`, the 60 fps floor, and anything measured on our own takes.
- Most entries describe Unreal or Unity. Check the Roblox way first (`get_best_practices`, the Roblox
  skills), and use the entry for the idea and the starting numbers.
- Do not paste entries into this repository. Name the slug in a comment or commit message instead.
- Send only the slug or search words. Nothing about the project or the creator goes in the request.

## Where to start

| Work | Slugs |
|---|---|
| Combat feel | hit-stop, input-buffering, animation-canceling, knockback, screen-shake, invincibility-frames, telegraphing, hitbox, cooldown |
| Boss movement | additive-animation, secondary-motion, follow-through, anticipation, foot-ik, procedural-animation, root-motion, motion-warping |
| Camera | camera-smoothing, camera-dead-zone, camera-look-ahead |
| Effects | impact-effects, flipbook-animation, trail-renderers, soft-particles, particle-systems, debris |
| Sound | footstep-surfaces, reverb-zones, audio-occlusion, dynamic-mixing, adaptive-music, ambient-soundscape |
| Forest and sky | height-fog, god-rays, aerial-perspective, ground-cover, procedural-scattering, foliage-translucency, dithered-lod-transition, grass-instancing |
| World and landmarks | set-dressing, environmental-storytelling, silhouette-readability, scale-reference, value-hierarchy, level-streaming |
| Interface | hud, diegetic-ui, off-screen-indicators, damage-numbers |
| Progression and rolls | xp-curve, loot-tables, pity-timer, pseudo-random-distribution, difficulty-curve |
| Performance | frame-budget, frame-pacing, draw-call-batching, overdraw, distance-culling, texture-streaming |
| Networking | authoritative-server, client-side-prediction, lag-compensation, entity-interpolation |
