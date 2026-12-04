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
- Cracked clay bowls holding small personal objects already sit on stone posts in the world (M5-03, `BowlMemories.luau`).
- The bowls were set and the six eaten **before dawn**. At dawn only Shen's shadow remained (`NarrativeCatalog.luau:37`).

**Not shipped (proposal only).** The Bell Wardens are a proposed faction (`story-grimdark.md:105`). Whether resting the six opens the Abyss stays "the Bell Wardens' fear, not a fact" (`story-decisions.md:77`).

**Names.** His display name follows the orchestrator's boss-name decision: **Cairn, the Unwoken Colossus** (`outputs/research/boss-names/PROPOSAL.md`, Option 1, display names only). "The Sleeping Elder" is only what the pilgrims call him.
- The same decision gives Shen the display name Anselm. This brief keeps "Shen", as the lore documents do.
- The agy audit said PROPOSAL.md does not exist. It does, and the decision stands. The creator may overrule.

**Proposal: what the pilgrims believe.**
- The Bellwood's pilgrims call him **the Sleeping Elder**. They say the wood is green because he breathes under it.
- They leave ribbons on the roots and coins on his knees.
- They keep one cracked clay bowl empty at his feet: "for when he is hungry".
- Nobody living remembers that he was a disciple, or what an empty bowl meant at Shen's table.

**Proposal: the wake (the player's mistake).**
1. **The approach.** The descent passes three pilgrim tokens, read with the existing ReadFind prompt (no reward):
   - a votive tablet: "He keeps the wood. Let him sleep";
   - a ribbon on a root: "Left copper on his knee. Mother's cough passed";
   - a Warden's note scratched into the stair: "Do not fill the bowl."
   - Nobody before the player has filled the bowl. The ribbons and coins are left on him, not in it.
2. **The bait.** The last thing a player reads before the dais is the ribbon, the pilgrims' voice. The Warden's warning comes earlier and higher up, half covered in moss, so it reads as superstition: an order's fear, not proven truth.
3. **The act.**
   - The cracked clay bowl stands on a low post on the hall floor at the dais foot. It has a server-checked prompt: **"Fill the Elder's bowl"**.
   - The bowl is filled with water cupped from the drip pool, so it costs nothing and a player with 0 Essence cannot be locked out.
   - It rings once with a flat bell tone, the seventh bell's note (`NarrativeCatalog.luau:41`).
4. **The wake.**
   - A full bowl set before him is the supper table before dawn, the hour the six were eaten. He does not wake so much as rise in his sleep and walk to a meal.
   - The **one** iron chain from his shattered jade pillar shard into his back snaps taut, then breaks. His bronze ankle shackles drag. The root curtain tears and the fog gate seals.
   - One line, the first sound from him since the Splintering (proposal): **"The bowls are set."**
     - It never says "Seventh". The rule: "Say it in no text until Shen says it" (`story-decisions.md:12`).
5. **After the fight.** The pillar shard falls quiet. Lin's existing "Six chains…" summons line covers the count.
   - A new tablet at the dais (proposal): **"He paid with his waking. You set his bowl."**
   - The pilgrims' ribbons stay. The bowl stays full.

**Open items.** The Salt Compact's tie to a missing sovereign is a single table cell. It stays an open world-design item and this hall does not claim it.

**Orchestrator decision, creator may overrule (4 Dec 2026).** These follow the agy lore audit:
- the wake line;
- the free water offering;
- one chain instead of six anchors;
- the ribbon text.

Sonnet research was not needed, because each fix restores a shipped rule.

Kindness is the trigger, and the player is the one who chooses it. That makes the fight their mistake, not a trap the game sprang. It also matches the game's rule that every remembrance is a road the player chose.

## The hall (art direction)

| Layer | Read |
|---|---|
| Sinkhole (surface) | A ragged collapse about 50 studs across in the forest floor, with Bellwood roots pouring over the lip. It is an **oculus over the dais**: light and roots come through it, people do not. The way in is a narrow root-choked cleft 70 studs east. Its tunnel reaches a mouth 45 studs up the hall's east wall. |
| Descent | From the tunnel mouth, a continuous, wall-hugging gallery stair follows the east wall south and down 45 studs into the south vestibule at floor level, behind the reflection pool. It has no missing treads, no bridge over the hall, and a broken waist-high balustrade with a continuous invisible collider. Root curtains, votive ribbons, the three tokens and warm candle pools mark the turns. |
| The Underhall | A drowned temple hall about 240 × 240 studs inside a natural cavern. The ceiling is 60-68 studs over the nave and 74-78 at the sinkhole oculus, scaled to the real rig: about 20 studs standing, about 14 seated. Standing pillars are 46-54 studs tall, radius 4-4.5, on 11 × 11 plinths. Snapped pillars, loose drums and the one fallen shaft lie **outside** the fight ring, behind the colonnade or in the south vestibule. Wet black rock above, pale carved granite below, moss where the drip lands. |
| The dais | North end, wholly inside the ring: 44 wide × 28 deep × 4 tall in three gentle steps, seated centre about (0, 74). **The pose is the real hunched, antlered TitanSculpt rig, not the robed sage in the concepts.** His chin is tucked under the shoulder slab, the antlers tangle in the hanging roots, the right hand is planted on the dais and the left arm drapes over the knee. The ankles and bronze shackles show over the front edge. The **broken sealing pillar** stands on its own footing, offset east to about (22, 86), radius 6, 34-38 tall, with its jade core split. **One** iron chain runs from it, taut, into his back. The empty cracked clay bowl sits on a 3.2-stud post on the hall floor at the dais foot, about (0, 54). It does not collide and it shatters on the wake, so it never snags his 15.75 × 15.15 hull. |
| Light | The sinkhole shaft sits north-east at about (8, 72) and is angled so cool daylight crosses the bowl, his shoulders and antlers, and the sealing pillar. There are **at most 3 shadow-casting lights**: one shaft SpotLight 45-55 studs above the dais and two dais lights. The candles and the jade crack cast no shadows (range 18-28). The upper beam is a translucent Beam or mesh cone. A low cool fill (brightness about 0.4) keeps his silhouette readable. Underground cheatsheet: practical lamps, wet rock. |
| Water | A shallow reflection pool in the south third, the drip line, framing the reveal from the vestibule. It is a non-colliding water plane, not Terrain water, and stays out of the fight ring. |
| Shell | At least 12 studs (3 voxels) of watertight Terrain rock behind the kit, so voxel occlusion blocks OutdoorAmbient without lighting hacks. |
| Fight ring | The arena box is 180 × 180 at floor level (orchestrator arena size for the Titan, with a 6-stud margin). Only four standing pillars stand inside it, at about (±52, 18) and (±52, -46), each at least 60 studs from spawn. They are **real collision** with primitive Part colliders, and they are **registered in `BossBodies.pillars` for the Colossus**, so steering knows about them. Today that function returns `{}` for anything but Beast. That covers item 2: the wall stop must hold against pillars. A clear 40-stud radius is kept around the Titan's spawn, apart from the non-colliding bowl. He stands and steps down from the dais onto the floor with no teleport. |

**Palette.** Granite grey-green (95,104,96); moss (74,96,52); root bark (78,62,48); jade (88,160,128) used only on the pillar core; candle (255,180,110); shaft (200,215,230).

**Mood words.** Hushed, wet, reverent, enormous; the dread arrives late.

## Production brief (blender-director)

- **Type:** environment, a modular cavern kit plus three landmark hero pieces.
- **Target:** Roblox, open world, PC and mobile.
- **Style:** realistic-stylised, matching the Bellwood kits (colonnade, root grip) and their procedural LOW → HIGH → bake method.
- **Budgets** (modelled at target density from the start; kit geometry is never decimated):
  - Each upload sub-mesh is under 18-20k tris, with 2048 maps.
  - Cave shell: 3-4 reusable modular rock wall and ceiling slices of 6-12k tris each, rotated and mirrored around the ring.
  - Pillars: 3 variants (standing, snapped, fallen) of 4-8k tris each.
  - Hero pieces, at most 15k each: the dais with the bowl post, the broken sealing pillar with its one chain, and the sinkhole lip with the root mass. Chains total at most 8k.
  - Materials: 3-4 shared tiling 2048 PBR sets (wet cavern rock, Bellwood granite, moss and bark, corroded iron). Unique baked 2048 maps are kept for the 3 hero pieces only, which keeps mobile memory in hand.
- **Collision:** pillars, the dais, stairs and the ring wall use primitive Part colliders (Box or Cylinder). Mesh collision is Box or Hull only where a primitive cannot fit. Roots, ribbons, candles and the bowl get CanCollide false.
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
   - v1 was audited (`AUDIT.md`). v2 applies the numbers in the hall table above: lower ceiling, shorter pillars, the dais inside the ring, the bowl on the floor, the offset pillar and one chain, the debris moved out of the ring, the south-east gallery, and the reveal camera about 142 studs from him.
3. **Kit pieces.** LOW → HIGH → bake, one piece per iteration, starting with the pillars (they gate item 2).
4. **Roblox.**
   - Carve the terrain void and the sinkhole. Place the kit, then move `ReservedArenas.SlumberingTitan` down to the hall floor.
   - Add the wake prompt and the seated pose.
   - Add the Colossus branch to `BossBodies.pillars` for the four interior pillars, with an offline test first.
   - Play-check the pillars (no phasing, the wall stop holds).

## Baize: similar but very different

| | Titan | Baize |
|---|---|---|
| Where | Under the Bellwood, in the dark | Frostmere, in the open: a wind-scoured glacial cirque around a frozen basin. The reserved Snowfields site is (-2400, 614, -8200). The landmark loop proposes moving it into the Frostmere shrine, at a frozen plunge pool under the falls. That move is an orchestrator call. |
| Light | Sinkhole shaft, candles | Hard white sky, blowing snow, long blue shadows; the aurora in phase 2 |
| Space | An enclosed hall with pillars, vertical | A wide, open 220 ring with a sheer ice wall behind. Its four perches are **ruined Ossuary piers** (chapel and ossuary stone, frost-split), about 30 studs tall at ±60 / ±50, which is what `Motion = "Pillar"` and Meteor Pounce need. Nothing roofs the ring. In phase 2 the ice cracks to open water around his crimson form. The supplied sculpt is `Venerable-Baize-Phase-2-Crimson`, rigged as P2. The audit's ice-blue reading came from the `LooksBeasts` stand-in, which the sculpt replaces |
| What he paid | His waking | His voice |
| What the player believes | The Elder is a kindly saint who is hungry | Baize, the supplied multi-eyed sculpt, is a mute, grieving beast curled over a dead Ossuary sister's body under a silent bell tower frozen into the basin. The sister and her clapper lie 15-20 studs from his paws, and the bell can be reached from the floor |
| The kind act | Fill the bowl | Hang the bell clapper the sister was carrying back in the bell, the "voice" she meant to return to him, and ring it |
| The wake | A full bowl is the dawn table | The bell gives back his voice. His first sound in centuries is a roar, and he turns on whoever rang it |
| Lore fit | The Warden's stair warning (a proposed faction's fear) was right this time | The Ossuary Chapter (proposed faction) wanted the dead buried, not rested. The sister broke their rule out of pity |

The two wakes share a shape (a kindness the player chooses, then a sovereign who wakes). The ground, the light, the open versus closed space and the object are all different.

## Antislop checks
- None of these, from the concepts or anywhere else: dragon-coiled pillars, stacked Buddha niches, lotus pedestals, or bowls overflowing with flowers or water. Baize's stone is chapel and ossuary masonry, not a pagoda.
- Each line of in-game text names one concrete thing and adds no explanation.
- There are no glowing runes unless the pillar's jade crack calls for them. There are no skulls as decoration. The candles have a reason to be there: pilgrims lit them.
- The hall's scale serves the fight. Pillars stand where they shape the player's movement, not in a symmetrical grid.
