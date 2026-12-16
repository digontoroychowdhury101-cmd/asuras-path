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

- Almost all its weight is in the ball, so it swings like a bell's own clapper, a pendulum. The rear (right) hand stays at the
  pommel end. The lead hand slides up to lift the head, then lets it fall.
- The heavy is a toll: the head is raised high in front of the body and held a beat (anticipation), then dropped. It lands, stays
  down, and the recovery heaves it up again. It is raised in front rather than over the head because no two-handed swing over a
  1.5-stud straw brim clears it.

### Carry (`tools/animation/signature/clapper_carry.py`, 16 Dec)

- It is dragged. The right fist holds the grip low at the right hip with the arm near straight, and the bell rests on the ground
  behind the right heel (0.08 studs off it), so the ground takes the head's weight, not the wrist.
- No shoulder carry passes. A haft across the shoulder must lie near level to pass under the brim, which puts the fist at shoulder
  height, and then the forearm and fist go through the head or the brim.
- From the game camera the bell trails low behind and to the right of the player, below the waist. Views:
  `outputs/signature-weapons-2026-12/SeventhClapper-carry.png` (front, right side, game camera).

### Moves (`tools/animation/signature/clapper_clips.py`, 16 Dec, unreleased)

- 11 clips on the shared R15 rig, in `assets/animations/signature/`. All pass the family checks (reach, planted feet, weapon not
  in the body, hand pops) and the rigidity test. Each frame also checks the whole weapon against the hat, head, body and ground.
  Frame strips are in `outputs/signature-weapons-2026-12/clips/`.
- Every strike is a pendulum: wound back, a hang at the top of the arc, the body leads and the head arrives late, then the head
  drags the chest round past the line (follow-through). Each takes one firm step, and the feet then stay planted.
- It differs from the Iron Ox's maul (short hooks, shield rams, a 24-degree anvil drop) and from the Odachi (quick cuts from the
  hips).

| Slot | Name | What the body does |
|---|---|---|
| Light1 | Pendulum Strike | Wound back behind the right hip, hangs, falls low through the line, drags the chest round. |
| Light2 | Counterswing | The return arc, rising a little through the line. |
| Light3 | Dead Weight | Raised in front, then dropped; it stays down. |
| Heavy | Seventh Silence | Raised high in front, held a beat, dropped, left on the ground, heaved back up. |
| Running | Tongue of the Bell | Underhand upswing off the run. |
| WeaponArt | Unrung Hour | The widest pendulum, wound almost behind the back and dragged round past the far shoulder. |
| Equip | | The bell is lifted off the ground behind and swings under, past the right hip, to the ready. |
| Idle, Move, Guard, GuardImpact | | Ready stance with the bell just off the ground; the drag carry over the walk; a raised guard. |

**Weight pass (16 Dec, the orchestrator's read of the strips).** In the first cut of Light1, Light2 and the WeaponArt, the bell
was fully raised within 0.08-0.10 s, so it weighed nothing. The pendulum now loads in order: hips and chest first, the hands
next, the bell head last and slowest. It tops out just before it falls, accelerates into the hit, then carries the pelvis
about half a step past the line before it settles. In Light3 and the Heavy, the legs take the load before the lift; the lift
slows into the top and the bell hangs nearly still before the drop. Active times and contact frames are unchanged.

Measured (seconds; "90% wound" is when each part reaches 90% of its windup inside the startup):

| Clip | Startup | Hips, old / new | Hands, old / new | Bell head, old / new |
|---|---|---|---|---|
| Light1 | 0.267 | 0.133 / 0.133 | 0.133 / 0.183 | 0.083 / 0.183 |
| Light2 | 0.267 | 0.117 / 0.133 | 0.133 / 0.183 | 0.100 / 0.183 |
| Running | 0.517 | 0.267 / 0.250 | 0.267 / 0.350 | 0.150 / 0.333 |
| WeaponArt | 0.517 | 0.250 / 0.250 | 0.267 / 0.350 | 0.150 / 0.350 |
| Heavy | 0.617 | 0.133 / 0.217 | 0.350 / 0.383 | 0.333 / 0.267, then held near-still to 0.54 |

The 0.267 s light window was too short to sell the full order: the hips led the bell head by only 0.05 s, and the fall
into the hit took about 0.04 s. The orchestrator approved longer light windups for the Clapper only (16 Dec). They are set in
its own entry, so no other weapon moves: `Light[1/2].Startup = 34` and `Light[3].Startup = 35`, which come out at 0.400 s
and 0.417 s on the 1.4x tempo. Recovery is unchanged. Blind A/B read of the first weight pass (agy, labels hidden): the new
cut read heavier in all six attacks, each with high confidence. The pairs are in
`outputs/signature-weapons-2026-12/clips/blind_ab/`.

**Re-keyed to the new windows (16 Dec).** Light1 and Light2: the hips peak at 0.183 s and the bell head tops out at
0.300 s (0.117 s behind), then falls 0.100 s into the hit. The chest leans 8 degrees forward and the hips ease forward
while the head is wound back, so the body visibly balances the weight behind it. Light3: the pelvis loads at 0.067 s and
the head tops out at 0.333 s, then falls 0.083 s. After Light3 and the Heavy, the ground answers: the bell kicks up a hand's
breadth for about 0.03 s, then settles and stays down. Blind A/B read of this pass (agy, labels hidden, old timing
against new): the new cut read heavier on Light1, Light2 and Light3 with high confidence, and on the Heavy with medium
confidence. The pairs are in `outputs/signature-weapons-2026-12/clips/blind_ab2/` (`key.json` says which side is which).
agy's notes, not yet done: at the top of Light3 and the Heavy, hold the bell further behind the shoulders; make the Heavy's
ground kick read as clearly as Light3's; and on the Light1/2 contact frame the haft reads close to the chest in side view.
The whole-weapon body-clearance check passes there.

**The light chain beside the other heavy weapons** (seconds, 1.4x tempo):

| Weapon | Light startup | Three-hit chain | Light damage | Damage per second over the chain | Stamina per second | Light hyper armour |
|---|---|---|---|---|---|---|
| Seventh Clapper | 0.40 / 0.40 / 0.42 | 2.50 | 12.5 + 13.5 + 14.5 = 40.5 | 16.2 | 4.8 | no |
| Colossal Odachi | 0.25 | 1.90 | 12 + 13 + 14 = 39 | 20.5 | 6.3 | yes |
| Calamity Bone Cleaver | 0.25 | 1.90 | 39 | 20.5 | 6.3 | no |

Every light costs 4 stamina, the same for every weapon. The Clapper's chain is the slowest and does the least damage per
second, but it reaches 12 studs over a 150-degree arc and does more posture damage (20/21/22 against 19/20/21). Its lights
cost less stamina per second, so it fits as the heaviest, most committed light chain. One risk for Combat: with a 0.40 s
windup and no light hyper armour, these lights are easy to interrupt. That is a balance call for Combat, not changed here.

### Registry: built, not granted

- `WeaponExpansion.unreleasedSpecs()` holds the entry. `WeaponSchema.Unreleased` builds and validates it, but keeps it out of
  `Weapons`, `ById` and the wire. So profiles, the Arsenal, combat move indices and inspection models cannot see it, and players
  do not get it. `test_iron_bull` checks this.
- Release is one move: put the entry in `Expansion.specs()`. That changes the pinned registry counts (12 player weapons, 13 on
  the wire), so Combat makes that change.
- The numbers below are a proposal to Combat, who owns combat rules.

| Move | Damage | Posture | Reach | Arc | Startup / active / recovery (s) | Notes |
|---|---|---|---|---|---|---|
| Pendulum Strike | 12.5 | 20 | 12 | 150 | 0.400 / 0.050 / 0.350 | |
| Counterswing | 13.5 | 21 | 12 | 150 | 0.400 / 0.050 / 0.350 | |
| Dead Weight | 14.5 | 22 | 12 | 30 | 0.417 / 0.050 / 0.433 | ends the chain |
| Seventh Silence | 23.5 | 44.5 | 12 | 30 | 0.617 / 0.083 / 0.617 | hyper armour; startup 0.117 longer than the Odachi heavy |
| Tongue of the Bell | 17.5 | 23.5 | 12 | 60 | 0.517 / 0.083 / 0.550 | hyper armour |
| Unrung Hour | 25.5 | 43 | 12 | 360 | 0.517 / 0.083 / 0.550 | hyper armour, 40 qi |

- Weapon-wide: Colossal weight class, move speed x0.8, posture x1.4, guard chip 0.2, bleed x0.4, blunt damage, trauma weighted
  to the head and torso.

### Sound and effect needs (for elevenlabs-sfx and styl-vfx; nothing generated)

- **Sound:** every sound is a dead, unpitched bronze thud or scrape. No bell tone, and nothing from the Warden's Hollow Toll.
- **Effects:** ember-gold runes (190, 96, 20), dark bronze dust, and soft volumetric looks, never cartoonish (no cel bands or ink
  outlines).

| Move or state | Sound (elevenlabs-sfx) | Effect (styl-vfx) |
|---|---|---|
| Carry (drag) | low stone-and-bronze scrape under the footsteps, louder on stone | a thin dust trail where the bell touches; no sparks |
| Idle | none, or a faint cooling tick | runes smoulder and dim slowly; a heat shimmer off the ball |
| Equip | a heavy scrape, then a grunt-weight whoosh as the bell swings under | dust lifts where the bell leaves the ground |
| Pendulum Strike, Counterswing | a slow, heavy whoosh rising into the contact; a dull thud on hit | a short streak of bronze dust from `head`, on only in the active frames |
| Dead Weight | a lift whoosh, then a ground thud with a short dirt crunch | a small ring of dust and grit where the bell lands |
| Seventh Silence | a held creak at the top (the haft taking the weight), then a very deep impact with the high end cut away: a heard silence | runes flare at the hold; on landing a wide dust ring and a ripple in the air, as if the sound were seen |
| Tongue of the Bell | a scraping rush off the run into an upward thud | the dust streak rises with the bell |
| Unrung Hour | a long, wide whoosh that drags round the body, then one deep thud | the rune glow smears into a full circle of ember dust; a ground ripple at the end |
| Guard, GuardImpact | a bronze knock when struck, no ring | a spray of dust off the bell |
| Keys | `Swing_SeventhClapper`, `Swing_SeventhClapper_Heavy`, `Swing_SeventhClapper_WeaponArt`, plus `Drag_SeventhClapper` and `Land_SeventhClapper` | aura attachments `head`, `strike`, `crown` from the manifest |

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
- Built since (16 Dec): the model in the place and durable in Rojo; the drag carry; 11 clips; the unreleased registry entry.
- Next, in order:
  1. Combat agrees the move numbers (above), then moves the entry into `Expansion.specs()` when the creator releases it.
  2. Clip upload, which needs the creator's yes (strips and hashes in `assets/animations/signature/manifest.json`).
  3. Binding the clips to the weapon's slots once uploaded, then the aura and trail (styl-vfx) and sounds (elevenlabs-sfx) from the
     table above.
  4. The aspect products, once the creator settles section 3.
