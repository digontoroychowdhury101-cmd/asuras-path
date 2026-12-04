# The Sleeper's Underhall: the Slumbering Titan's arena (brief, 4 Dec 2026)

The creator, 4 Dec 2026: "it should be an arena-style battle, thinking of some massive underground ruined temple/cave like structure … the way the slumbering titan activates or wakes up is by the player mistakenly thinking he is good … use all the lore we developed before … Baize should be similar but very different terrain and circumstances."

## Where

- **Site:** under the deep Bellwood highland shelf, `ReservedArenas.SlumberingTitan` at (-3950, 246, -3500).
  - The site survey found 8 studs of relief across the box. It is 330 studs off the Bamboo Shrine to Desecrated Cloister road and 340 from anything placed.
  - In Play, the surface there was bare meadow, which is why the open site was rejected. The hall below has no such limit.
- **Why Bellwood:** the Titan is mossed stone over a body of roots. Here the forest's roots come down through the ceiling and knot into his back, so he and the wood read as one organism.
  - The surface shows only a collapsed sinkhole ringed with roots, which keeps the reveal for the descent.
  - The salt pan (Saltreach) and the meadow both failed because nothing around him was made of what he is made of.
- **Not the Fallen Giant's Face basin.** That one, and the colossal temple, are the creator's Bellwood landmark (LANDMARK-BUILD-SPEC section 1). This hall is a separate place about 1.2 km south-west of it.
- **The campaign Sunken Crypt** (SunkenCryptLayout, Sanctuary Depths) stays as it is. That is the Sanctuary campaign's hall; this is the open world's.
- **Orchestrator decision, creator may overrule (4 Dec 2026, under the creator's standing rule on unanswered questions).** A Sonnet research pass compared three options and ranked the Bellwood underhall first:
  - **Bellwood underhall:** the best body and lore match, the only one that keeps the wake intact, and no conflicts.
  - **Under Saltreach, through the Canyon Tomb:** cheapest to build, but the same mismatch as before, and the Salt Compact tie is a single table cell.
  - **Amberfall, Frostmere, the Ashen Stair and Vesperhold:** each is taken by another sovereign or clashes in look.

  The research also suggested putting the entrance in the Fallen Giant's tunnel. I declined that: the tunnel is the creator's own reveal for the Sunken Temple. The sinkhole stays a separate find.

  Risks it named: the highest build cost (no existing entrance), the terrain void's effect on lighting and streaming, and the lore lines being proposals until the creator approves them. Fallback: the Canyon Tomb, with a root-and-moss dressing pass.

## The story (built from shipped lore; new lines are marked as proposals)

**Facts already shipped:**
- Shen set bowls for seven disciples and, before dawn, ate the six who held the pillar vows.
- The six were chained to the broken pillars as sovereigns.
- The Titan paid with his waking (`ArsenalCatalog.luau:94`).
- The player is the seventh, whose vow never held.
- Cracked offering bowls on stone posts are already in the world (M5-03 BowlMemoryService).
- The Bell Wardens keep the bells ringing because empty pillars open the Abyss.

**Names.** His display name follows the orchestrator's boss-name decision: **Cairn, the Unwoken Colossus** (boss-names/PROPOSAL.md Option 1). "The Sleeping Elder" is only what the pilgrims call him.

**Proposal: what the pilgrims believe.**
- The Bellwood's pilgrims call him **the Sleeping Elder**. They say the wood is green because he breathes under it.
- They leave ribbons on the roots and coins on his knees.
- They keep one bowl empty at his feet: "for when he is hungry".
- Nobody living remembers that he was a disciple, or what an empty bowl meant at Shen's table.

**Proposal: the wake (the player's mistake).**
1. **The approach.** The descent passes three pilgrim tokens, read with the existing ReadFind prompt (no reward):
   - a votive tablet: "He keeps the wood. Let him sleep";
   - a ribbon on a root: "Fed the Elder. Mother's cough is gone";
   - a Warden's note scratched into the stair: "Do not fill the bowl."
2. **The bait.** The last thing a player reads before the dais is the ribbon, the pilgrims' voice. The Warden's warning comes earlier and higher up, half covered in moss, so it reads as superstition.
3. **The act.**
   - The bowl at the Elder's feet has a server-checked prompt: **"Fill the Elder's bowl"**. It costs 10 Essence, an offering the player chooses.
   - The bowl rings once with a flat bell tone, the seventh bell's note (`NarrativeCatalog.luau:40`).
4. **The wake.**
   - A full bowl set before him is the dawn table. The chains on the broken pillar behind him go taut and the root curtain tears.
   - He rises and the fog gate seals.
   - One line from him, the first he has spoken since the Splintering (proposal): **"Seventh. Is it morning?"**
5. **After the fight.** The pillar shard falls quiet. Lin's existing "Six chains…" summons line covers the count.
   - A new tablet at the dais (proposal): **"He paid with his waking. You woke him."**
   - The pilgrims' ribbons stay. The bowl stays full.

Kindness is the trigger, and the player is the one who chooses it. That makes the fight their mistake, not a trap the game sprang. It also matches the game's rule that every remembrance is a road the player chose.

## The hall (art direction)

| Layer | Read |
|---|---|
| Sinkhole (surface) | Ragged collapse 60-70 studs across, in the forest floor. Bellwood roots pour over the lip. A broken stone stair spirals down the inside wall. Light falls in as a single shaft. |
| Descent | The stair follows the cave wall for one full turn, about 70 studs down. Root curtains hang from above, with votive ribbons and the three tokens. |
| The Underhall | A drowned temple hall about 240 × 240 studs inside a natural cavern, ceiling 80-110 studs. Two rows of colossal ruined pillars (some standing, some snapped, one fallen across the floor). Wet black rock above, pale carved granite below, moss where the drip lands. |
| The dais | North end: a stepped dais with the Elder seated, head bowed, hands on his knees. Behind him the **broken sealing pillar**, jade core split, with six chain anchors (five slack and broken, one taut into his back). The empty bowl on a post at his feet. |
| Light | The sinkhole shaft (cool daylight) on the dais; practical lamps: pilgrim candles in niches (warm, low); faint jade glow in the pillar crack. Underground cheatsheet: practical lamps, wet rock. |
| Water | A shallow pool (ankle deep, Terrain water) in the south third, the drip line. It stays out of the fight ring. |
| Fight ring | The arena box is 180 × 180 at floor level, with four standing pillars inside the ring as **real collision** (item 2: the wall stop must hold against pillars), and a clear 40-stud radius around the Titan's spawn. |

**Palette.** Granite grey-green (95,104,96); moss (74,96,52); root bark (78,62,48); jade (88,160,128) used only on the pillar core; candle (255,180,110); shaft (200,215,230).

**Mood words.** Hushed, wet, reverent, enormous; the dread arrives late.

## Production brief (blender-director)

- **Type:** environment, a modular cavern kit plus three landmark hero pieces.
- **Target:** Roblox, open world, PC and mobile.
- **Style:** realistic-stylised, matching the Bellwood kits (colonnade, root grip) and their procedural LOW → HIGH → bake method.
- **Budgets:**
  - Each upload sub-mesh under 18-20k tris, never decimated (kit and landmark rule), with 2048 maps.
  - Cave shell: 8-10 rock segments around a ring, each up to 2 × 18k.
  - Pillars: 3 variants (standing, snapped, fallen).
  - Hero pieces: the dais with the bowl post, the broken sealing pillar with chains, and the sinkhole lip with the root mass.
- **Collision:** walkable floors, stairs, pillars and the ring wall use Hull or PreciseConvexDecomposition. Roots, ribbons and candles get CanCollide false.
- **Export:** GLB, then the existing upload, registry and placement path (as for the Amberfall and Saltreach kits).
- **Pivot:** floor centre. Units are studs, Z up.
- **Animation:** none on the kit. The Titan is the existing rigged sculpt, posed seated (a new idle pose, not a new model).

### Skills

| Skill | Role |
|---|---|
| blender-director | Pipeline and budgets |
| blender-modeler | Blockout and collections |
| biome-worlds | Underground: practical lamps, wet rock. Arctic for Baize |
| environment-artist | Modular kit |
| procedural-modeling | Rock shells, pillars |
| materials / texture-workflow | Bake onto CC0 Poly Haven bases |
| lighting | Shaft, candles, jade |
| collision-proxy | Collision |
| asset-optimization | Budget check |
| genre-soulslike | Monumental dread |

### Phases

1. **Concept and lore.** This file, plus the Codex concept images (`inspiration/*.jpg`, Codex gpt-image) and an agy audit (`AUDIT.md`).
2. **Blockout.** Headless Blender, `tools/blender/landmarks/titan_underhall.py`. It holds the hall, the pillars, the dais, the sinkhole and the stair, with a Titan-scale proxy (about 20 studs tall at scale 3), a 5-stud player and the 180 × 180 ring. Output is preview renders in `blockout/*.jpg`.
3. **Kit pieces.** LOW → HIGH → bake, one piece per iteration, starting with the pillars (they gate item 2).
4. **Roblox.**
   - Carve the terrain void and the sinkhole. Place the kit, then move `ReservedArenas.SlumberingTitan` down to the hall floor.
   - Add the wake prompt and the seated pose.
   - Play-check the pillars (no phasing, the wall stop holds).

## Baize: similar but very different

| | Titan | Baize |
|---|---|---|
| Where | Under the Bellwood, in the dark | Frostmere, on the open ice: a wind-scoured glacial cirque around a frozen lake at the reserved Snowfields site (-2400, 614, -8200) |
| Light | Sinkhole shaft, candles | Hard white sky, blowing snow, long blue shadows; the aurora in phase 2 |
| Space | An enclosed hall with pillars, vertical | A wide, flat open ring with a sheer ice wall behind. Ice cracks to open water in phase 2 (crimson form) |
| What he paid | His waking | His voice |
| What the player believes | The Elder is a kindly saint who is hungry | Baize is a mute, grieving beast curled over a dead Ossuary sister's body under a silent bell tower frozen into the lake |
| The kind act | Fill the bowl | Hang the bell clapper the sister was carrying back in the bell, the "voice" she meant to return to him, and ring it |
| The wake | A full bowl is the dawn table | The bell gives back his voice. His first sound in centuries is a roar, and he turns on whoever rang it |
| Lore fit | The Bell Wardens' warning was right | The Ossuary Chapter wanted the dead buried, not rested. The sister broke their rule out of pity |

The two wakes share a shape (a kindness the player chooses, then a sovereign who wakes). The ground, the light, the open versus closed space and the object are all different.

## Antislop checks
- Each line of in-game text names one concrete thing and adds no explanation.
- There are no glowing runes unless the pillar's jade crack calls for them. There are no skulls as decoration. The candles have a reason to be there: pilgrims lit them.
- The hall's scale serves the fight. Pillars stand where they shape the player's movement, not in a symmetrical grid.
