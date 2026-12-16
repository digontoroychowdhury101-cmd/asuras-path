# Signature weapons

Creator brief (12 Dec 2026): "We need really cool weapon styles, for example the midnight scythe … the scythe should be colossal,
follow typical physics such as heavy on certain portions and during a swing, it should emanate an aura with really cool vfx …
Weapons should be all exceptionally unique with cool designs, with aspects of the weapons needing to be unlocked with paid robux."

Names come from the canon (`docs/canon/CANON_MAP.md`, `BOSS_SHEETS.md`). Avoid "reaper" and "crescent": `ChainScythe` already owns
"Reaper's Orbit", and three move names already use crescent or moon. Censers belong to Prayer of the Defiled.

## 1. The roster

Each weapon is earned in play, from a boss remembrance or a cache, as the current arsenal is. Each has a silhouette no other weapon
shares. Where an existing base type fits, the weapon reuses it through `Type=` in `src/simulation/WeaponExpansion.luau`, so it ships
with working moves and gets its own clips later.

| Weapon | Shape | Base type | Lore hook |
|---|---|---|---|
| **Unrung Midnight** (id `MidnightScythe`) | Colossal scythe: bone haft, skull-and-rib collar, a 4.6-stud folded-steel crescent with a back hook | new `Scythe` (`Guandao` meanwhile) | The Ossuary Chapter rang no bell for its dead. The unstruck bell's bronze was folded into this blade, so it sleeps silent, and its runes wake red under the blood moon. |
| **The Seventh Clapper** | Bell-maul: a bronze clapper head on a chain-bound haft | `Odachi` | The clapper torn from the seventh bell, the one that rang flat. Without it the bell hangs silent on the Terrace. It strikes with a dead, toneless thud, never a note. |
| **Salt-Weeping Flail** | Iron ball crusted with salt on a short chain | `ChainScythe` | Ore that seeped from the six chains. Salt sparks on every hit. |
| **Bloodstain Talons** | Paired fist claws | `TwinDaggers` | Cut from what the bloodstain wraith leaves behind; the wearer's stain trail follows the claws. |
| **Ferryman's Oar-Blade** | A long oar whose blade is honed to an edge | `Guandao` | The ferryman counted six chains crossing; the seventh fare was never paid. |
| **Slate of Seven Names** | Greatsword cut from Ashen Stair slate, seven names cut along the flat | `Odachi` | The Stair's slate holds seven names; one is scratched out (CANON_MAP C19). |

Build order: the scythe first (modelling started), then one weapon at a time, each with a side-by-side and agy's score before any
upload, as with the guard weapons.

## 2. Unrung Midnight

### Model (built: `tools/blender/signature/midnight_scythe.py`)

- Length 8.5 studs (pommel spike to crown spike), with the blade reaching 4.6 studs out from the haft.
- Six sub-meshes, each under 18k triangles: `Haft`, `PommelSpike`, `Collar`, `Blade`, `Runes`, `Skull`.
- 2048 maps: a shared atlas (colour, metal/rough, normal), plus the skull's own maps.
- The blade is folded steel with dark bell-bronze layers (no green). The bevel is honed bright.
- Seven serrated teeth sit on the inner edge near the collar; a back hook carries more runes.
- The haft is yellowed bone in a gentle S curve, wound with two blackened iron straps, with dark studs at each knuckle and a leather grip.
- The collar is a cast-iron ribcage cradling the socket, with a spine, thorns, two horns and a crown spike.
- The skull is the CC0 Blender Studio scan already baked for the Frostmere ossuary.
- The runes are our own glyphs, a separate part so Roblox can draw them in Neon and pulse them.
- The manifest records attachment points (`grip`, `grip2`, `tip`, `blade_base`, `blade_mid`, `collar`) for the effects below.

### Weight and the swing

Measured from the model's volumes (the build prints it into the manifest), the head (blade, collar, runes and skull) is 71% of
the weight. The centre of mass sits 5.2 studs up the haft from the rear hand, and 0.54 stud out toward the blade, so the weapon
wants to turn blade-down in the hands.

- **The rear hand is the pivot.** It stays on the haft above the ferrule. The lead hand slides between the leather grip and the
  collar: up the haft to choke the swing, down to let the head run.
- **Anticipation is long and visible.** The hips wind first, then the shoulders, and the head is drawn back last and furthest,
  because it is the heaviest part.
- **The head leads the body through the strike.** Hips, then shoulders, then arms; the blade arrives last and fastest. A missed
  reap carries the body round past the target, and the recovery is a step that stops the turn.
- **Follow-through is real.** The blade keeps moving after the hit window closes and is pulled back to guard over several frames,
  never snapped back.
- **Ground contact.** On heavy reaps the butt spike drags or plants, and the planted foot does not slide (animation rules,
  5 Dec 2026).
- **Proposed gameplay numbers** (for the combat-systems lane to decide):
  - WeightClass "Colossal", reach about 15 studs, move speed while drawn x0.82;
  - heavy reap with hyper armour, and a longer hit stop on the heavy (the weight lands);
  - stamina per swing above the Odachi's.

### Aura and effects (Roblox)

House rules apply:
- soft and volumetric, stylised by colour, timing and intensity;
- no cel bands or ink outlines;
- measured against the nine reference clips in `work/vfx-ref`;
- every effect ships with its own sound and music cue.

The effect modules belong to the styl-vfx and SfxCues lanes, so this section is a request to them.

- **Idle aura (always on while equipped):**
  - The `Runes` part is Neon and breathes slowly, about 0.5 Hz, between deep crimson (205, 28, 60) and violet-ash (120, 96, 140).
  - Two emitters, parented to the weapon model so they clean up on unequip, respawn and stream-out:
    - curling shadow-flame wisps at `blade_mid` and `blade_tip`: rate 8 to 12, lifetime 0.5 to 0.8 s (short, so they read as torn shadow, not haze; rate raised to keep about as many on screen), a soft smoke flipbook (`tools/vfx/make_flipbook`), light emission 0.3, not locked to the part;
    - rising crimson ash at `collar`: rate 4, small, slight upward drift.
  - A low PointLight at the collar: range 6, brightness 0.6, crimson.
- **Swing:**
  - A Trail between `blade_tip` and `blade_base`, on only during each move's active frames.
  - The trail runs from violet-black at the haft to a sharp crimson streak at the edge, lifetime 0.35 to 0.45 s (0.6 s on the heavy reap), its tail fading to nothing so it reads as torn
    shadow rather than a hard-edged plane (16 Dec, after agy's s9 critique; the earlier 0.18 s read as a plane).
  - On the heavy reap, the wisps flare (rate x6 for 0.3 s), and the runes flash to full and fade back.
- **Weapon art, "Midnight Reap" (working name):**
  - A full turn that leaves a ring of ash hanging at blade height for a second before it falls.
  - Its sound is the bell that was never rung: a muted bronze hum with no strike, under a low whoosh.
- **Cost:**
  - Hold 60 fps on the creator's machine (rule: 60 is the floor, 120 the aim).
  - Emitters on other players' scythes drop to half rate past 40 studs, and switch off past 80.

## 2b. The Seventh Clapper

### Model (built: `tools/blender/signature/seventh_clapper.py`)

- 7.75 studs from the pommel's mouth to the clapper's tip. The head is most of a cast temple bell's body, 2.45 studs across,
  mouth outward, its crown socketed on the haft. The clapper runs through it, and its hammered ball (1.09 studs across) thrusts past
  the torn rim as the strike point. From 40 studs the outline reads as a broken bell on a pole, which no other weapon in the set does
  (round 5, 15 Dec; rounds 1 to 4 kept the bell small, and the ball read as a gourd on a stick; round 5b made the head 25% larger
  and the wall taller, so it no longer reads as a crown or goblet).
- The bell has a low crown plate, a tight shoulder, and a near-straight wall 0.14 studs thick. Three pairs of raised ribs run round
  it, with a row of panels of nine bosses each between the first two and a band of cast glyphs below the second. The rim is torn in
  sharp breaks, with one deep bite down the side that shows the clapper inside. Every broken edge is bright crystalline fracture bronze.
- The six cannons, the loops a bell hangs by, hook under the crown around the haft.
- The haft is blackened oak with a crossed leather grip and iron ferrules. The crown's chain is wound three turns down the haft, and its
  loose end runs through a cannon and hangs.
- The pommel is a little hand bell, mouth down, with an iron tongue that sits in it and never sounds.
- The bronze is dark, aged and hammered, brown-black in the hollows, with no green (the build asserts it on all four bronze tiles).
  The ball has two flattened strike faces, one on either side of its swing. Each is polished, with wear radiating out from its centre
  and fading back to dark skin.
- The glyphs are cast in relief: each stroke has two bronze walls, and the ember glow sits sunk between them, at a different depth
  stroke to stroke.
- Seven sub-meshes, each under 18k triangles (largest: Bell, 16,280): `Pommel`, `Haft`, `Chain`, `Crown`, `Bell`, `Head`, `Runes`.
  One 2048 atlas.
- The head (bell, crown, clapper and runes) is 97% of the weight. The centre of mass sits 5.1 studs from the rear hand.
- The head clears a 5.2-stud stand-in by 0.94 studs held upright and by 1.19 mid-swing (the build asserts both).
- Attachment points in the manifest: `grip`, `grip2`, `tip`, `head`, `strike`, `crown`.

### Weight and the swing

- Almost all its weight is in the ball, so it swings like a bell's own clapper, a pendulum. The rear hand stays at the pommel. The lead
  hand slides up to lift the head, then lets it fall.
- The heavy is an overhead toll: the head is raised high and held a beat (anticipation), then dropped. It lands and stays down for a
  frame before the recovery heaves it up again.
- The base type is `Odachi`, so it ships with working moves until it has its own clips.

### Aura and effects (a request to styl-vfx and elevenlabs-sfx)

- **Idle:** the runes are Neon and smoulder ember-gold (190, 96, 20), dimming and brightening slowly. A faint heat shimmer of dust
  rises off the ball at `head`.
- **Swing:** a short, heavy streak of dark bronze dust from the `head`, on only during the active frames.
- **Impact:** a ring of dust and a ripple in the air at the point of contact, as if a sound were seen rather than heard.
- **Sound:** unpitched, a dead bronze thud with no sustained ring and no bell tone. It never reuses or echoes the Warden's Hollow
  Toll flat note (BOSS_SHEETS 7). Keys by weapon id: `Swing_SeventhClapper`, `Swing_SeventhClapper_Heavy` and
  `Swing_SeventhClapper_WeaponArt`.
- **Canon (canon-world ruling, 15 Dec):**
  - It is the seventh bell's clapper, and it carries no flat note of its own. A clapper has no pitch, so C15 is untouched.
  - Its loss is why the bell on the Terrace stays silent (Founders' Ledger, gap G2).
  - No line says who tore it out or why (CANON_MAP 1.2).
  - It is not earned from the Hollow Bell Warden: his kit rings a flat bell, and a clapper from him would read as his bell's.

## 3. Paid aspects (Robux)

The game's standing rule (GEN-27, `outputs/research/asuras-path-development/monetization-integration.md`) is that Robux buys looks,
never power. A weapon's paid aspects follow it:
- each is a cosmetic developer product, bought directly and never random;
- each grants only the cosmetics it lists, through the existing `ShopCatalog.Bundles` and `ShopService.ProcessReceipt` path.

The weapon itself, and all its moves and numbers, stay earned in play.

| Aspect | What it changes | Working price |
|---|---|---|
| Aura | Colour and form of the idle aura. Free: Blood Moon (crimson). Paid: Ashen Vigil (white ash), Starless (violet-black void), Bell-Bronze Ember (dark gold sparks). | 150 R$ each |
| Trail | Swing streak style, e.g. torn shadow ribbon or falling ash | 150 R$ |
| Runes | Rune script and glow colour on the blade | 99 R$ |
| Finisher | A cosmetic flourish on a killing blow, e.g. "Unrung Toll": a silent bell-shaped ring of ash | 199 R$ |
| Finish | Alternate material set, e.g. Bone-White (pale haft, bleached skull, silver edge) or Blood Moon Lacquer | 249 R$ |
| Full awakening | All of the above for one weapon | about 699 R$ |

Each weapon gets its own aspect line in the same five slots, so a player who loves one weapon can dress it fully.

**Creator decision (13 Dec 2026): looks only.** Robux unlocks change how a weapon looks and sounds (aura, trail, runes,
finisher effect, finish), never its damage, moves or availability. GEN-27 stands. Nothing random is sold.

## 4. What is built and what is next

- Built:
  - the scythe generator;
  - the Seventh Clapper generator, after five review rounds (15 Dec), with its hero, head, chain, 40-stud, in-hand and mid-swing renders. It has no reference plate, so it waits on the creator's look;
  - the review renders in `outputs/signature-weapons-2026-12/`, one hero shot as the reference frames it, collar close-up, back, and the 40-stud read;
  - this design.
- Next, in order:
  1. The creator's look at the renders beside the reference, and agy's score (7 or more, as for the guard weapons).
  2. Upload, which needs the creator's yes.
  3. Wiring: a `WeaponExpansion` entry (combat-systems lane), the aura and trail (styl-vfx), and sounds (elevenlabs-sfx).
  4. Its own clips under the joint-chain rules.
  5. The aspect products, once the creator settles section 3.
