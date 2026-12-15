# Prompt sheets for the 14 Dec credit reset

Written 14 Dec 2026 so generation can start the minute ElevenLabs resets (21:18 AEDT). Nothing here has been generated. Each batch still goes through agy's ranking and the creator's yes before upload.

**Rules that apply to every row**
- Use the b76f1136 Starter connector only. Check `account_get_usage` before each batch and stay at or under 35,100 of 40,000 (the 4,900 floor). No overage, no top-ups.
- Sound effects cost about 3 credits a second (measured 10 Dec). Make 3 takes of a short sound and 2 of a loop or a long bed.
- Cut and level the takes as in sections 21 and 27: peak at 100 ms for hits and swings, -18 LUFS, and `scripts/align_swipes.py` where it fits.
- agy-worker ranks every set blind beside the measured picks. A sound may not borrow a threat mark (Bell, ShenJadeChime, BasinGong, TelegraphDeflect).
- Key names follow Combat's chain `<Action>_<Actor>_<Move>` then `<Action>_<Actor>` (`src/shared/CombatCueNames.luau`). The Actor is the player's WeaponType key (Jian, Dao, ...) or the enemy's `AsuraDefinition`. A key with no id leaves today's cue playing.

**Order at the reset**, by how often a player hears it: A1, A2, C1, C2, C3, B, C4 onward.

---

## A1. Player hits and blocks, per weapon (36 keys, about 230 credits)

`Hit_<Weapon>` covers Light, RunningAttack and WeaponArt. `Hit_<Weapon>_Heavy` covers the heavy. `Block_<Weapon>` is the defender's guard taking a blow. Hits are 0.6 s, heavy hits 0.9 s, blocks 0.6 s.

| Weapon | Hit (light) prompt | Heavy hit prompt | Block prompt |
|---|---|---|---|
| Unarmed | bare knuckles striking a padded torso through cloth, a tight dry thump, no metal | a palm strike driving into a chest, deep cloth thud with a short exhale of air from the body | forearms crossing to take a punch, a dull bone-on-cloth knock, quick and close |
| Jian | a thin straight sword slicing cloth and skin, a fast clean hiss and a light flesh tick | a straight sword thrust punching through padded armour, a sharp pierce and a soft wet stop | a slender sword blade parrying another blade, a bright thin ring that dies fast |
| Dao | a curved saber cutting across a body, a broad slash with a wet cloth rip | a two-handed saber chop biting into a shoulder, heavy cut with a dull bone knock | a broad saber edge catching a blow, a heavier steel clang with a short scrape |
| Guandao | a long glaive blade sweeping into a body, a wide cut with a wooden haft thrum | a glaive's full-weight downward cleave, a deep chop and the haft shuddering | a wooden polearm haft blocking a strike, a hard wood crack with a little iron |
| Odachi | a very long blade drawn through a body, a long tearing cut, smooth and heavy | a huge two-handed blade landing a full swing, a massive cleave and a low thud | a wide long blade braced against a blow, a deep steel bong that rings briefly |
| TwinDaggers | two short blades stabbing in quick succession, two small sharp punctures | both daggers driven in together, a doubled stab and a short twist of cloth | two short sai crossed to catch a blade, a quick double metal click |
| ChainScythe | a sickle hooking into a body with a chain rattle trailing behind | a weighted chain wrapping and the sickle biting deep, rattle into a heavy chop | a chain pulled taut between two hands to catch a blow, a hard chain snap |
| WarFan | an iron folding fan's edge slashing cloth, a crisp papery cut with a metal rib tick | a closed iron fan struck like a club into a ribcage, a hard rib crack and a fan snap | an iron fan opened to take a blow, a flat metallic slap with the ribs rattling |
| Catalyst | a wooden spell staff striking a body, a solid wood knock with a faint jade hum | a staff swung two-handed into a head, a heavy wood crack and a short hum swelling | a staff held crosswise to block, a dry wooden clack with a soft jade ring |
| PrayerOfTheDefiled | a bronze censer swung on its chain into a body, a dull bronze bonk and ash puff | the censer brought down full weight, a deep bronze clang, chain slack, ash scattering | the censer's chain wrapped to take a blow, a bronze clatter and chain links grinding |
| CalamityBoneCleaver | a heavy bone-handled cleaver chopping flesh, a thick butcher's chop | a great cleaver splitting through bone, a crunching crack and a heavy stop | a thick cleaver flat taking a blow, a dead, heavy iron thunk |
| HeavenPiercingGuandao | a glaive cut with a faint electric crackle riding the blade | a glaive cleave landing with a short thunder snap at the moment of impact | a glaive haft blocking with a brief static crackle off the blade |

## A2. Enemies and guards: swing, hit, hurt and death (40 keys, about 310 credits)

Enemy cues are named after the enemy's `AsuraDefinition`, with no fallback to its weapon. Swings 0.7 s, hits 0.7 s, hurt grunts 0.6 s, deaths 1.4 s. The voice grunts are SFX v3 prompts, not speech: no words.

| Definition (weapon seen) | Swing | Hit | Hurt (voice) | Death (voice) |
|---|---|---|---|---|
| CorruptWanderingMonk (bare hands) | a monk's open palm whipping through air, sleeve flap | a palm slapping into a chest, a heavy flat smack | a middle-aged monk grunting through clenched teeth, restrained | a monk's long exhale collapsing into a murmured breath, knees hitting stone |
| CursedSwordsman (dao) | a rusted saber swung hard, a gritty whoosh with a loose rattle | a notched rusty blade hacking cloth, a rough tearing cut | a hoarse soldier's bark of pain, short and cracked | a guard's choked gasp, armour scales clattering as he drops |
| GraveRobberDigger (spade) | an iron spade swung sideways, a flat heavy whoosh | the flat of a spade hitting a body, a dull metal clang and thud | a wiry man's yelp, quick and frightened | a frightened yelp cut short, a spade clattering on dirt |
| SaltRoadBandit (dao) | a short saber flicked fast, a light whoosh with a salt-crusted scrape | a short blade cutting across leather, a quick dry slice | a rough bandit's snarl of pain | a bandit's grunt turning to a wheeze, falling onto sand |
| StairDeserter (dao) | a tired swing of a chipped saber, a dragging whoosh | a chipped blade striking mail, a dull scrape and clank | a worn-out soldier's groan, more tired than hurt | a long defeated sigh, a soldier sitting down hard on stone steps |
| SparringPhantom (bare hands) | a ghostly fist swept through air, a hollow airy whoosh with a faint echo | a translucent fist landing, a muffled thump with a soft whisper tail | a breathy, echoing gasp, as if from far away | a fading echoing breath dissolving into a soft wind |
| HollowBellWarden (bell-toll glaive) | a glaive with a small bell on the haft swung wide, whoosh and one dull jingle | a glaive cut, then a cracked bell clunk from the haft | a cracked metallic rattle in a man's chest, a grunt, no words | a hollow groan into a bell, one muffled toll, then silence |
| GraveRobberCaptain (pick-staff) | an iron pick on a long staff swung overhead, a heavy whoosh | a pick point punching into armour, a sharp crunch and a haft thud | a gruff captain's angry grunt | a captain's curse breaking into a gurgle, a staff falling on dirt |
| TollCaptain (toll pole) | a long iron-shod toll pole swept low, a long wooden whoosh | a toll pole's iron cap striking a body, a heavy knock and pole thrum | a stern officer's sharp grunt through his nose | an officer's long exhale, a heavy pole toppling onto stone |
| DeserterQuartermaster (jian) | a fine straight sword snapped through a precise cut, clean and quick | a clean thrust through cloth, a precise light pierce | a controlled hiss of breath through teeth | a quiet, surprised breath, a sword set down rather than dropped |

## B. Boss voices and vocal sounds (BossVoiceCues: 43 keys)

**Already made, upload only (no credits).** Drust's 8 keys from section 15: `Drust_RoarWake`, `Drust_RoarCrimson`, `Drust_Huff`, `Drust_Rumble`, `Drust_Click`, `Drust_Hiss`, `Drust_Call`, `Drust_Breath` (picks per section 22). `Skarn_HitGrunt` from section 13. These need only the creator's yes and an upload.

**Voices, by Voice Design.** One design per speaker, 3 takes per line. The rate for a design has not been measured (estimate 300 credits). Lines cost 1 credit a character. Text is copied from `docs/canon/BOSS_SHEETS.md`; canon-world's wording wins if it has changed since.

| Speaker | Voice Design prompt | Keys and lines |
|---|---|---|
| Cairn | A very old man talking in his sleep. Cavernous, soft bass with stone resonance. Very slow, words slurred as if half under. Rural, unhurried, no accent. Gentle, never angry. | `Voice_Cairn_Intro` "The bowls are set." · `_Kneel` "Sit. Yes." · `_Taunt1` "Someone is late to table." · `_Taunt2` "Quiet. The others sleep." · `_Taunt3` "Eat." · `_Victory` "Sleep, then." |
| Voss | A man in his forties. A clipped, carrying tenor-baritone used to the parade ground. Quick, no wasted syllable. Plain soldier's English, no accent. Dutiful, bright, never cruel or smug. | `Voice_Voss_Intro` "The gate is kept." · `_Fall` "Bulwark. Take it up." · `_Oath` "The second takes it up." · `_Taunt1` "Stand where I can see you." · `_Taunt2` "Two posts. One watch." · `_Taunt3` "Bulwark. Close." · `_Hit` "Hah." · `_Victory` "Gate stands." |
| The Bulwark | A massive man inside an iron helm. A ground-down bass, slow, a little behind the beat, with iron resonance and bellows breath. Loyal, never a cartoon bull. | `Voice_Bulwark_Intro` "The gate is kept." (laid under Voss's, same frame) · `_Oath` "Takes it up." |
| Hester | A woman in her fifties. A low alto, very close to the microphone, almost a whisper that never breaks. Measured, with pauses as if listening. Precise, scholarly, no accent. Cold and bereft, never a cackle or a god echo. | `Voice_Hester_Intro` "You came by no star." · `_Phase` "Still dark." · `_Taunt1` "I hear where you will be." · `_Taunt2` "The dark is not empty." · `_Taunt3` "Count your steps. I count them." · `_Defeat` "There. Do you see them?" · `_Victory` "Another the sky forgot." |

Cost: 23 lines, 414 characters, 3 takes = about 1,240, plus 4 designs (about 1,200 if the estimate holds). Measure the first design's charge before running the other three.

**New vocal sounds (SFX v3, 2 takes each, about 140 credits).**

| Key | Seconds | Prompt |
|---|---|---|
| `Cairn_HitGroan` | 1.2 | grinding stone and a huge sleeper's low groan, drowsy, never a scream |
| `Cairn_WakingBreath` | 2.5 | one long, vast waking breath through stone, then a quiet settling crackle |
| `Bulwark_HelmSnort` | 1.0 | a big snort forced through an iron helm, with a short metallic ring |
| `Bulwark_FurnaceOut` | 3.0 | a long furnace breath inside an iron helm going slowly out, the roar dying to embers |
| `Bulwark_ShieldBite` | 0.8 | a heavy iron shield rim slammed edge-first into stone, a grinding bite |
| `Bulwark_ChainDrag` | 2.0 | a heavy maul's chain dragged once across flagstones, slow iron links |
| `Hester_HitBreath` | 0.6 | a woman's sharp, short intake of breath, very close, startled and cold |
| `Hester_HitHiss` | 1.2 | a woman's low hiss under a crackling dark flame, close and angry |
| `Skarn_Rumble` | 2.0 | a great beast's low throat rumble like distant thunder, no roar |
| `Skarn_RainSteam` | 4.0 | heavy rain hissing into steam off a hot scaled back, a soft sizzle bed |
| `Skarn_StormFall` | 5.0 | storm wind rising to a howl, then dropping away to nothing, rain thinning out |

**Not wired yet (needs BossVoiceCues rows from Combat first, so not in the first batch):** Anselm and the Host (sheet 1), and the Hollow-Bell Warden's five lines (sheet 7). Their voice prompts are in the sheets' "Voice direction".

## C. The remaining coverage gaps (from the 12 Dec audit, ranked)

Each row names who wires the key. A key is useful only once that owner plays it.

**C1. Step sheets** (Footsteps, mine; 3 takes, about 75 credits). Same 8-step sheet layout as section 26, with regions written into `SfxCues.StepRegions`.
- `StepsSalt`: boots crunching across a dry salt crust, brittle flakes breaking, each step distinct, 8 steps.
- `StepsIce`: boots on hard frozen lake ice, a glassy tap with faint creak under some steps, 8 steps. Maps Glacier, which today plays snow.
- `StepsMetal`: boots on iron grates and bronze plates, a hollow clank with slight ring, 8 steps.

**C2. Interface** (game-ui wires `UiKit.Sfx`; 3 takes, about 40 credits). Also fixes the silent tutorial `Confirm`.
- `UiClick` 0.5 s: a small lacquered wooden bead clicking on a bronze tray. `UiHover` 0.5 s: a faint silk brush over wood. `UiOpen` 0.6 s: a lacquer box lid lifting with a soft bronze tick. `UiClose` 0.5 s: the lid settling shut. `UiBanner` 1.5 s: a low struck bronze bowl with a breath of incense air, never a bell. `UiConfirm` 0.6 s: two jade beads touching, warm and short.

**C3. Pickups and the shrine** (pickup and shrine owners wire; 3 takes, about 140 credits).
- `PickupMaterial` 0.8 s: a small ore chunk dropped into a cloth pouch with a dull metal clink. `PickupCache` 1.2 s: a wooden chest lid creaking open on stiff hinges. `PickupWisp` 1.0 s: a soft rising breathy shimmer drawn into a body. `PickupBloodstain` 1.5 s: a low heartbeat thump and a warm rush of breath returning. `PickupLore` 1.0 s: an old paper scroll unrolled with a dry rustle.
- `ShrineKindle` 1.5 s: an incense stick catching flame, a soft whoosh and crackle. `ShrineRest` 3.0 s: a seated exhale with embers ticking. `ShrineTravelOut` 2.0 s: smoke swirling up and away with a deep low breath. `ShrineGourdRefill` 1.2 s: water poured into a gourd, rising pitch. `ShrinePortal` 2.0 s: a heavy stone door of air opening and closing with a low hum.

**C4. Rain beds** (SoundscapeController, 2 takes, loops of 20 s, about 240 credits). `RainLeavesLoop`: steady rain on broad forest leaves and ferns, no thunder. `RainStoneLoop`: steady rain on stone paving and roof tiles, gutters running.

**C5. Weapon arts and spells** (styl-vfx wires `SpellVfx`; 2 takes, a cast and an impact each, about 260 credits).

| Spell | Cast (1.0 s) | Impact (1.2 s) |
|---|---|---|
| ThunderclapPalm | a palm drawing in static, a rising crackle | a thunderclap bursting from an open palm |
| HeavenlyLightningSpear | lightning gathering along a spear shaft, a high whine | a lightning spear striking, a sharp crack and sizzle |
| DragonsMaw | a deep inhale of fire, a throaty roar of flame building | a gout of fire washing over stone |
| EmberCataclysm | embers whirling up, a crackling swell | a burst of embers and a heavy fiery thump |
| BlackflameSurge | a low dark flame igniting with a hollow hum | dark flame rolling over a body, a smothered roar |
| GraveTendrils | earth cracking as roots stir underground | roots tearing up through soil and snapping tight |
| JadeAegis | jade plates chiming into place around a body | a blow glancing off a jade shield, a bright ring |
| GaleStep | a gust gathering at the feet | a burst of wind as a body darts forward |
| AbbotDirge | a single low chanted hum with a censer chain | a wave of low chant and ash rolling outward |
| FissureSlam | a heavy weapon raised, stone groaning | the ground splitting under a slam, rocks grinding |
| Thunderfall | clouds rumbling overhead, a rising static | a lightning bolt hitting the ground, a heavy crack |
| WindSlash | an iron fan snapping open, air sucked in | a blade of wind cutting through, a sharp hiss |

**C6. Weapon equip** (Arsenal and spawn; 3 takes, 0.8 s each, about 90 credits). One key per weapon, `Equip_<Weapon>`: a straight sword drawn from a lacquer scabbard (Jian), a saber drawn with a scrape (Dao), a polearm haft caught in both hands (Guandao), a long blade drawn slowly (Odachi), two sai flipped into grip (TwinDaggers), a chain uncoiling (ChainScythe), an iron fan flicked open and shut (WarFan), a staff planted on stone with a jade hum (Catalyst), a censer lifted, chain clinking (PrayerOfTheDefiled), knuckle wraps pulled tight (Unarmed), a cleaver lifted onto a shoulder (CalamityBoneCleaver), a glaive spun once with a static crackle (HeavenPiercingGuandao).

**C7. Smaller gaps** (3 takes each, about 90 credits).
- `MendClick`, `MendHum`, `MendBloom`, `MendPulse` for the Sutra of Mending (it borrows three of Shen's sounds today): a wooden prayer bead click; a soft bowed hum; a warm blooming chime of green jade; a slow pulse of warm air.
- `TelegraphDodge` (Combat, ThreatCode): a short, dry, high wood-block double knock, instantly readable and unlike the Bell, ShenJadeChime and BasinGong. Checked against all three by pitch and spectrum, not only by ear.
- `PlayerKO` 2.5 s: a heavy body falling, then a low fading drum and wind. `SignatureFinisher` 1.5 s: a resonant steel impact blooming into a deep Qi ring (replaces the stock `impact_explosion_03`).

**C8. NPC dialogue for the Frostmere ledger quest** (the expansion lane wires `NarrativeCatalog`; 2 takes, about 1,860 credits). Nine `Voice_<Npc>_<Node>` lines, 932 characters, text as in `src/shared/NarrativeCatalog.luau` lines 89-142. `Voice_Hermit_CrewAsked` uses the Hermit's existing voice. The Gravedigger, the Chapter digger and the frightened digger each need a library voice chosen to fit; propose them to the creator first.

**Wiring only, no sound to make:** `VesperGateCreak`, `VesperGateSlam`, `VesperStoneDoor`, `VesperGargoyle` and `BasinBoat` already exist but nothing in the world plays them.

---

## D. Unrung Midnight, the Midnight Scythe (asked by weapon styles, 15 Dec; about 110 credits)

Spec: `docs/design/SIGNATURE_WEAPONS.md` lines 64-90. The sound is "the bell that was never rung": bronze that hums but is never struck. styl-vfx times the trail at 0.18 s and the heavy flare at 0.3 s, so the swings peak by 0.15 s and the heavy's hum swells over its first 0.3 s. Keys use the weapon id `MidnightScythe`: GameFeelController resolves swings by `Swing_<id>_<Kind>` then `Swing_<id>`, so they play while the scythe rides `Guandao`, with no new WeaponType (as `Swing_HeavenPiercingGuandao` does; renamed 15 Dec at weapon styles' request). No sound may ring like a struck bell: that is the Bell threat mark.

| Key | Length | Takes | Prompt |
|---|---|---|---|
| `Swing_MidnightScythe` (light falls through to it) | 0.9 s | 3 | a colossal scythe blade sweeping low through the air, a deep slow whoosh peaking almost at once, with a muted bronze hum under it like a large bell vibrating that was never struck, no strike, no ring-out. No voice, no music. |
| `Swing_MidnightScythe_Heavy` | 1.4 s | 3 | a colossal scythe's full-weight reap, a heavy low whoosh, and a dark bronze hum swelling for a third of a second as if a great bell were waking without being struck, then sinking away, no strike, no clang. No voice, no music. |
| `Aura_MidnightScythe` (loop, new key: needs wiring) | 8 s, loop | 2 | a very faint, low, steady hum of old bronze resonating by itself, with a soft dry crackle of drifting embers and ash, calm and close, seamless loop. No strike, no bell ring, no voice, no music. |
| `Swing_MidnightScythe_WeaponArt` (Midnight Reap) | 2.2 s | 3 | a full spinning turn of a colossal scythe, a long circling whoosh, then a deep bronze hum that swells and hangs for a second like an unstruck bell, under falling ash, no strike, no clang. No voice, no music. |

Order: after A1 (asked by a creator-rule lane, so ahead of A2). Levels: swings and art as `hit` at -18 LUFS; the aura as `bed` at -28 LUFS, then lower in game (it plays all the time while equipped).

## E. Skarn's ground steps and dive beats (Wyrm chat list v3, 15 Dec; about 100 credits)

Source: the shared note `skarn-sfx-cues-v3-2026-12-15.md` (times from the clip bake). Skarn is about 55 studs long, so every sound is heavy, slow and low. Process as SFX_AUDITIONS §13 (one-shots, mono, -18 LUFS-I, at most -3 dBTP, plus a `_phone` pass), set `skarn3`. Keys are `Skarn_<Cue>`; the Wyrm chat wires them in `WyrmSounds.luau` as clip-time cues. DiveBeat is held until the Orbit clip is uploaded, but it is generated now.

| Key | Length | Takes (variants kept) | Prompt |
|---|---|---|---|
| `Skarn_Footfall` | 0.5 s | 6 (4) | one paw of a colossal dragon set down on stone, a deep heavy thud felt in the ground, then a short claw scrape and a little grit, close. No roar, no voice, no music. |
| `Skarn_LopeLand` | 0.4 s | 4 (2) | a colossal dragon's bounding stride landing on a pair of paws, one heavy double thud 60 ms apart, with a claw skid on stone. No roar, no voice, no music. |
| `Skarn_DiveBeat` | 0.3 s | 4 (3) | one short shallow beat of huge half-folded leather wings in a steep dive, a quick low whump with rushing air, lighter and faster than a full wingbeat. No roar, no voice, no music. |

Order: with A1 and D once the connector is back.

## F. Regenerate after the listen check (SFX_AUDITIONS §29.2, 15 Dec; about 75 credits)

agy heard these in Play and judged them wrong. Their measured levels match the set, so the fault is timbre and a level change will not fix it. Each replacement is a new upload and needs the creator's yes.

| Key | Length | Takes | Prompt |
|---|---|---|---|
| `Swing_ChainScythe` | 0.55 s | 3 | a weighted chain and sickle whipped through the air in a tight arc, a fast low whoosh with a soft dry chain rattle trailing, no metallic ping, no ring, no clang. No voice, no music. |
| `Swing_Odachi` | 0.6 s | 3 | a very long two-handed greatsword cleaving slowly through the air, a deep heavy low whoosh with weight and body, broader than a sword, no ring, no metal ping. No voice, no music. |
| `StanceBreakStumble` (optional polish) | 0.8 s | 3 | boots skidding coarsely on stone, then the heavy low thud of a warrior dropping to one knee, weighty and close. No metal, no voice, no music. |

HealLand isn't listed: take a passed the blind no-ring check and waits only for the upload yes (§29.1).

## Totals

| Batch | Credits |
|---|---|
| A1 player hits and blocks | about 230 |
| A2 enemy swing, hit, hurt, death | about 310 |
| B voices (lines) + designs + vocal sounds | about 1,240 + 1,200 + 140 |
| C1-C7 | about 1,025 |
| C8 NPC lines | about 1,860 |
| **All** | **about 6,000**, inside the 35,100 the new month allows above the floor |
