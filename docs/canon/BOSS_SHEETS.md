# Boss sheets: lore, voice, lines, sound and movement

One page per boss, written for the creator's request of 10 December 2026: every boss has its own animations, sound effects and voice, drawn from the lore, and a story and voice that match each other.

How to use it:
- Canon comes from `docs/canon/CANON_MAP.md` (the map), `outputs/research/boss-storytelling/BOSS_STORYTELLING.md` (the story doc), the boss-name proposal (`outputs/research/boss-names/PROPOSAL.md`, applied 4 December) and the code cited on each line. No new factions or people are invented; Verity (sheet 8) is the creator's own. Display names are CANON_MAP 1.3; ids never change.
- Every spoken line is a candidate. canon-world owns the final wording. elevenlabs-sfx makes the clips after a usage check, inside the included characters, never on the card.
- CANON_MAP 1.2 rules every line. Nobody calls the player the seventh before the Abbot's phase change. Nobody says why the seventh vow failed, and nobody says what resting the six does to the Abyss.
- Sound identities must stay clear of the three threat-mark sounds (Bell, ShenJadeChime, BasinGong). A threat mark always means "answer now"; a boss's own sound never borrows one.
- Movement lines follow the joint-chain rules: limbs turn at their joints, only the root and held props move position, and planted feet never slide.
- General Zhao and the Iron Bull are the retired names of Marshal Voss and the Horned Bulwark. Their looks and kits are the Twins' (`BossAppearance.luau:25`, look ids `GeneralZhao` and `IronBull`), so they share one sheet. The retired names stay out of player text (C8).

Sheets: 1 Anselm and the Sundered Host · 2 The Twin Sentinels · 3 Drust · 4 Cairn · 5 Hester · 6 Skarn · 7 The Hollow-Bell Warden (the one miniboss with a voice) · 8 Verity (a great boss, not one of the six).

---

## 1. Anselm, the Fallen Abbot, and the Sundered Host (`GrandmasterShen`, `DemonicChimera`)

**Who and what he wants**
1. He was the Abbot of the bell monastery on the jade mountain, where six pillars held the Abyss shut (CANON_MAP 1.1, point 1).
2. He feared the vows would die with the people who held them, so he set bowls for seven and ate the six (1.1, point 3).
3. What he wants is for the vows to be kept by someone forever; he still keeps them by force (story doc 4.2; his forge line, "six vows that were not his", `ArsenalCatalog.luau:93-95`).
4. His habit is counting: the order counts six and stops (`NarrativeCatalog.luau:69`). His one doubt is Hesitant Moon, a blade that "hangs too long" (`BossAttackCatalog.luau:20`).
5. In the second phase he becomes the Sundered Host, six vows in one body. His shadow already "cast six faces upon the wall" (`NarrativeCatalog.luau:40`).

**Voice direction**
- Anselm: a man in his sixties. A dry, close baritone with the hoarseness of long chanting. Slow and even pace; he never hurries a word. Formal, liturgical English with no regional accent. He never sounds theatrical or gloating, and he never laughs. Adjectives: *austere, tired, certain*.
- The Host: his voice with five others under it, one line spoken by six mouths that are not quite together. The ages and pitches differ, the timing is ragged by a few tenths of a second, and there is wet breath between words. It never sounds like a demon filter or a pitched-down monster. Adjectives: *crowded, hungry, grieving*.

**Lines**
- Intro (rising from his knees as he stops at the sixth bead): "Six."
- Phase change (canon, reveal stage 6): "Seventh. You crawled back."
- Taunts, phase 1:
  - "Kneel. The water will hold you."
  - "Every vow is kept by someone."
  - "I set the table myself."
- Taunts, the Host:
  - "There is a bowl for you."
  - "We were promised to the pillars."
  - "One more mouth."
- Hit reactions: Anselm lets out a held breath through the nose, never a cry; at a posture break, one word: "No." The Host is six gasps out of step.
- Defeat (the last of Anselm kneels on the water): "Who will keep them now?"
- Victory over the player: Anselm says "Rest. I will keep it." The Host says "Back to the ferryman."

**SFX identity**
- Prayer beads: six dry wooden clicks, then silence where the seventh should be. They play at the intro and under each taunt.
- The glaive's hang: a low bronze hum while Hesitant Moon holds. It is never the ShenJadeChime threat mark.
- The Host's rising: a wet tearing as six faces leave him, then a choir breath. It plays once, inside the existing 2.4 s transition.

**Movement**
- Anselm moves heel to toe like a man in a temple, with his weight centred and his shoulders square. Every strike starts from the hips.
- His stillness is the threat. Before Hesitant Moon, everything stops but the blade; he does not sway.
- The Host is the same skeleton pulled six ways: the arms reach out of time with each other, the head leads the body, and the feet stay planted when it grabs.

---

## 2. The Twin Sentinels: Marshal Voss and the Horned Bulwark (`TwinSentinels`; looks `GeneralZhao`, `IronBull`)

**Who and what they want**
1. They were two of the seven disciples who swore to keep a pillar, and both were eaten at the table (CANON_MAP 1.1, "Drust, Cairn, Hester, Voss, the Bulwark and Skarn").
2. They went into one chain together, and their grief became one (1.1, point 5; the Hermit, `NarrativeCatalog.luau:33`). That chain is a matter of words: no chain is ever seen between the brothers, not at the entrance and not at the oath (creator, 24 December 2026, 17:42).
3. They still keep the gate: "what the first lays down, the second takes up" (the carving, `NarrativeCatalog.luau:55`).
4. **Looks: the creator's own drawings are the law (24 December 2026).** Voss: `outputs/concepts/voss/creator_images/voss_creator_design_2.png`. The Bulwark: `outputs/concepts/bulwark/bulwark_creator_design_2.png`.
   - Voss is a tall officer with a lightning glaive ("Marshal Voss's lightning glaive", `ArsenalCatalog.luau:80`), in dark green and gold, with a wolf pelt on his left shoulder. His left forearm and hand are bare and scarred.
   - The Bulwark is bare-faced and grave, with long dark hair and bull horns on gold bands, in black fur, torn blue cloth and black iron. He has no helm and no furnace eyes. He carries a spiked tower shield and a stone block hammer on its own chain. Where the drawing shows a cross on either, a sun takes its place (creator, 16:48).
   - The Bulwark's present model, with the chained bull-skull helm and furnace eyes (`PROPOSAL.md`, verification notes), stays in the game until the creator approves its replacement.
5. They paid with "being two" (`ArsenalCatalog.luau:95`). When one falls, the other takes up its partner's attacks (`BossDuo.luau:68`).
6. **The held bolt (canon since 24 December 2026, approved by the creator).** The bolt that struck his gate was Skarn's. Voss caught it with his bare left hand and has never let go. The scars came from it, and the bolt lives in them (creator, 24 December 2026, 17:42): when he walks up they glow gold, he lifts the empty hand, and the bolt stands in his fist. **Proposal, not approved:** while both hands are on the shaft, the bolt runs into the glaive. He has fought on borrowed lightning ever since; Lightning Spear and Thunder Quickstep come from it. He swore to hold up a pillar of heaven, and this looks like he is doing just that. Voss has one bolt; Skarn has the whole sky (sheet 6, point 6). It is his sign: every picture, effect and entrance of his shows it.

**Voice direction**
- Voss: a man in his forties. A clipped, carrying tenor-baritone that is used to the parade ground. Quick, with no wasted syllable. Plain soldier's English with no accent. He never sounds cruel or smug; he is doing his post. Adjectives: *clipped, dutiful, bright*.
- The Bulwark is mostly breath: a bellows inside the helm, iron resonance, a furnace roar. He speaks one line in the whole fight, in a ground-down bass a little behind the beat. He never sounds like a cartoon bull or a moo. Adjectives: *massive, slow, loyal*. **To be decided:** the bellows, the iron ring and the furnace belong to the helm of his present model, and the creator's drawing has no helm (point 4). The notes below that need it carry the same mark.

**Lines**
- Intro (both on the same frame, in unison, Voss a beat clearer): "The gate is kept."
- Phase change (the survivor, after the 2 s oath):
  - Voss: "The second takes it up."
  - The Bulwark, his only words: "Takes it up."
- Taunts, Voss:
  - "Stand where I can see you."
  - "Two posts. One watch."
  - "Bulwark. Close."
  The Bulwark answers the last with a shield slam and no words.
- Hit reactions: Voss gives a short barked exhale, "Hah." The Bulwark gives a snort through the helm, with an iron ring (to be decided: no helm in the drawing).
- Defeat:
  - Voss falling first: "Bulwark. Take it up."
  - The Bulwark falling first gives one long furnace breath, going out (to be decided: no helm in the drawing).
  - The survivor's own death is silent.
- Victory over the player: Voss says "Gate stands." The Bulwark drags the maul's chain once.

**SFX identity**
- Voss: a lightning crack shaped like a struck spear shaft, dry and high. It plays on Lightning Spear and Thunder Quickstep.
- The Bulwark: the chain dragging behind the block maul on stone, and the shield rim biting the ground. This plays on Iron Charge and while he walks.
- Their bond: at the oath, a single furnace breath (to be decided: no helm in the drawing) passes into the lightning and the two timbres join. Through the whole oath the survivor's weapon carries the fallen one's colour.

**Movement**
- Voss is upright and economical, an officer's posture. His feet are set before every thrust, and the glaive leads from the shoulders.
- The Bulwark leans into everything. The shield arm stays locked to the torso, and the maul swings from the hips through a planted stance.
- They face the same way between attacks. Until the oath they never cross each other's line, so they read as one body.

---

## 3. Drust, the Blood-Rimed Mute (`VenerableBaize`)

**Who and what he wants**
1. He was one of the six eaten disciples, and he is now a frost beast chained at Frostmere (CANON_MAP 1.1; the price line "his voice", `ArsenalCatalog.luau:93-95`).
2. He is a quadruped frost beast with a forehead eye and flank eyes. At 50% health, or on the first deathblow, he turns blood-rimed crimson crystal (`PROPOSAL.md`, verification notes; `HANDOFF.md:125-131`).
3. He lies curled over a dead Ossuary sister under a silent bell tower; the clapper she carried lies beside her (`titan-underhall/BRIEF.md:138-151`).
4. He wants nothing but to stay beside her. The Chapter's rule is "no bell will ring for them" (`NarrativeCatalog.luau:126`).
5. The bell the player rings gives his voice back, and he spends it at his rest on one call to her (story doc 4.0.1 and 4.3).

**Vocal palette (he does not speak)**
- Breath: wet frost breath through clenched fangs, and a throat that has not been used in centuries. It rasps, it catches, it has air in it.
- The wake roar is his first sound. It starts cracked, as if the throat tears, and opens into full chest. It must feel unpractised, never polished.
- The second roar, at the phase change, is lower and wetter, with the crystal growing over it. It stays clear of the first telegraph after the swap.
- In place of taunts, three sounds while he circles: scenting huffs, a chest rumble, and a throat click.
- Hit: a choked hiss; never a yelp or a whimper.
- Death: one soft, low call to the sister. It is the gentlest sound he makes.
- Victory over the player: no roar. He turns back to her and breathes.
- Never: a wolf howl, a lion stock roar, a dragon. Adjectives: *starved, hoarse, devoted*.

**SFX identity**
- The Mourning Bell's toll. Once his fight is built, it is rung once with the sister's clapper. It rings true, not flat (C15), and it is never the Bell threat mark.
- Ice cracking to open water under him at the phase change, then a ringing of crimson crystal as the frost turns red.
- Heavy padded paws on packed snow, with claws clicking on ice.

**Movement**
- He is a low, four-legged predator. The head stays level while the shoulders roll; the weight sits forward and he is always ready to pounce.
- He keeps himself between the player and the sister. Every circle bends back toward her body.
- Meteor Pounce loads in the haunches, and the forelegs reach out from the shoulders. On landing the feet plant and do not skid.

---

## 4. Cairn, the Unwoken Colossus (`SlumberingTitan`)

**Who and what he wants**
1. He was one of the six eaten disciples, and he paid with "his waking" (CANON_MAP 1.1; `ArsenalCatalog.luau:93-95`).
2. The pilgrims call him the Sleeping Elder and keep his bowl empty "for when he is hungry" (`titan-underhall/BRIEF.md:40-64`).
3. He walks to a meal in his sleep and fights with his eyes shut (`BRIEF.md:58`; story doc 4.4).
4. He is a funerary giant of stone slabs with petrified root sinews, sparse wooden antlers and amber ankle cuffs (`PROPOSAL.md`, verification notes).
5. What he wants is the meal at the table. His one line in the brief is "The bowls are set." (`BRIEF.md:60`, kept by the orchestrator's decision at `:68-69`).

**Voice direction**
A very old man talking in his sleep: a cavernous bass, soft rather than loud, with stone resonance under it. Very slow, the words slurred as by someone half under. Old, rural, unhurried English with no accent. He is never angry and never threatening on purpose; he is dreaming of a meal. Adjectives: *drowsy, vast, gentle*.

**Lines**
- Intro, at the wake, eyes shut: "The bowls are set."
- Phase change: none; he has one phase. When the ankles break, he murmurs: "Sit. Yes."
- Taunts, sleep murmurs:
  - "Someone is late to table."
  - "Quiet. The others sleep."
  - "Eat."
- Hit reactions: stone grinding and a sleeper's groan, never a scream.
- Defeat: his eyes open, amber, then dim. He takes one waking breath, with no words.
- Victory over the player: "Sleep, then."

**Rock magic**
The creator wants him to use earth and rock magic: his arm extends and becomes a sword or a hammer, and he hurls boulders (10 December; the growing rock is confirmed).
- The hall answers the sleeper: stone crawls onto his arm, and the arm itself never stretches. He makes no spellcaster's gesture, because he is not awake to cast; he reaches, and the rock is there. He throws at where you were, not where you are, as a sleeper would.
- Moves, display names in his voice (ids unchanged): Clear the Board (`SlabSweep`, a rock blade grows along his forearm for a low sweep), The Lid Comes Down (`CairnMaul`, a rock hammer for an overhead smash) and Pass the Bowl (`HeaveStone`, the floor heaves a boulder into his hands and he lobs it at where you were).

**SFX identity**
- Footfalls like headstones set down. The heel lands first and the slab settles after it.
- The root sinews creak under load, like wood under ice. This plays on every heavy windup.
- The amber ankle cuffs give a dull warm hum that rises as they glow. It is the cue for the weak point, kept apart from any threat mark.

**Movement**
- He sleepwalks: the head is a little lowered, the arms half reaching and the gait shuffling. Each step is fully planted before the next begins.
- He moves the whole body as one mass. The torso turns over the hips, and nothing whips or snaps.
- At the ankle break he kneels as if at table: both knees down, head bowed. The root drops, and the limbs never stretch.

---

## 5. Hester, the Starless Oracle (`SovereignWu`)

**Who and what she wants**
1. She was one of the six eaten disciples, and she paid with "her sight of the stars" (CANON_MAP 1.1; `ArsenalCatalog.luau:93-95`).
2. **Looks: the creator's own drawings are the law, both phases locked in (24 December 2026).** `outputs/concepts/hester/creator/hester_creator_body.png` and `hester_creator_face.png`.
   - Phase one: the drawing's robe and crown, a red mask on, hair hanging still, a plain purple orb. No eclipse, no glowing ribbons.
   - The break: she drops to her knees, the mask cracks and falls, and the eclipse ignites behind her.
   - Phase two, Vow Unmade: the full-body drawing. She floats, her face bare, with glowing rings in her eyes, the small eclipse in her palm as her new weapon and a few good sheer ribbons.
   - The five violet star charms stay. The blood orbs, the crimson halo and the eye in her face are gone.
   - Her present model (`PROPOSAL.md`, verification notes) stays in the game until the creator approves its replacement.
3. Her court is the Starless Observatory, built and saved (`outputs/boss-integration-2026-12-03/sovereign-wu/HANDOFF.md`).
4. Our reading of her kit is that the Starless Singularity makes the dark she sees (story doc 4.5; `BossAttackCatalog.luau:44-48`).
5. She wants the sky back. The proposal is that her court shows the stars again, for one player, after her rest (story doc 4.0.1).

**Voice direction**
A woman in her fifties. A low alto, very close to the microphone, almost a whisper that never quite breaks. Measured, with pauses as if she is listening for something. Precise, scholarly English with no accent. She never sounds like a witch's cackle, a sing-song seer or an echoing god voice. Adjectives: *listening, cold, bereft*.

**Lines**
- Intro: "You came by no star."
- Phase change (knees, mask, eclipse; point 2): "Still dark."
- Taunts:
  - "I hear where you will be."
  - "The dark is not empty."
  - "Count your steps. I count them."
- Hit reactions: a sharp, short intake of breath. After the phase change, a hiss under the bloodflame.
- Defeat: "There. Do you see them?"
- Victory over the player: "Another the sky forgot."

**SFX identity**
- The five star charms are five glass chimes tuned against each other. They flare during the Soul Spears' 1.25 s windup, as their light runs to the spear starts. They must never be the ShenJadeChime threat mark.
- The Singularity is an inward rush of air, as if the room inhales, then a pressure hum.
- Bloodflame is a dry, high hiss with no crackle of wood. It is not Blackflame, which she never uses.

**Movement**
- She is upright and nearly still. Her hands lead, and the head turns to sound, not sight; the hair follows the head.
- Phase one is calm, the hair hanging still. In phase two she floats, and her gestures sharpen at the wrists. To be decided: whether she still floats in phase one; the creator's words name floating for phase two only.
- At the phase change she drops to her knees, the mask cracks and falls, and the eclipse ignites behind her. To be decided: where "Still dark." falls in it, and whether she still looks up, chin first, then the shoulders.

---

## 6. Skarn, Wyrm of the Ashen Stair (`AzureWyrm`)

**Who and what he wants**
1. He was one of the six eaten disciples, and he paid with "his human shape" (CANON_MAP 1.1; `ArsenalCatalog.luau:93-95`).
2. He is a gaunt, charcoal-and-iron storm wyrm with weathered ivory antlers, scarred leathery wings, four short clawed legs and a ragged ivory tail rudder (`PROPOSAL.md`, verification notes).
3. His name is one of seven cut in the slate at the Stair post (`WitnessBirds.luau:124`; story doc 4.6).
4. The chained rocks on the climb are pillar shards (stage 7), so the player climbs past chains to a chained wyrm (story doc 4.6).
5. What he wants is unspoken. As he falls, a man-sized figure kneels where his head comes down (story doc 4.0.1).
6. **The weather itself (canon since 24 December 2026, approved by the creator).** Skarn gave up his human shape and became the weather itself: lightning, wind and rain. The bolt that Voss caught at his gate was his (sheet 2, point 6). Voss has one bolt, Skarn has the whole sky, and Skarn is much stronger. He comes last in the guided order. How his fight shows wind and rain is a plan the creator sees before anything is built.

**Vocal palette (he does not speak)**
- Breath: storm air drawn through iron scales, with wind whistling through holes in his wings on every inhale.
- The intro is thunder rolling in his throat before any roar, as if the storm is inside him.
- In place of taunts, three sounds: a low throat thunder while he circles; a hiss of rain steam off his back; and a crackle of static along the antlers before Descending Thunder.
- Hit: a grinding of iron scale and a wet snort; never a reptile shriek.
- Death: the last exhale shifts from storm to a man's tired sigh as the kneeling figure appears. It is his only clearly human sound.
- Victory over the player: the storm wind rises and drops to nothing.
- Never: a stock dragon roar, a dinosaur, a lion. Adjectives: *storm-throated, ancient, lonely*.

**SFX identity**
- Wings: torn leather cracking in high wind, heavy enough to be felt. This plays on every wingbeat and on Wing Sweep.
- The chain at the jade shard: iron links grinding on jade as he uncoils. It plays at the wake and slackens at his rest.
- Thunder that ends on a metallic ring, as if it struck his iron. This plays on Descending Thunder and Storm Vanish.
- His lightning is white-hot with iron-grey arcs, never blue (orchestrator ruling, 10 December).

**Voice cues for the v2 clips** (the Wyrm chat's cue list `skarn-sfx-cues.md` in the shared notes folder; file names `Skarn_<Cue>`)
- Why he sounds this way: he was a man, one of the six eaten at the table, and he paid with his human shape (CANON_MAP 1.1; `ArsenalCatalog.luau:93-95`). He is a storm wyrm of charcoal and iron, not blue: "Azure" is a retired name that canon drops (C10). So his voice is a storm and old iron, with one man buried under it. He is about 81 studs long since the 8 December rescale, so every sound is slow, heavy and low.
- Roar (DescendingThunder, jaw open at 1.15 s, held to 2.75 s, about 1.6 s): a roar that is mostly weather. Thunder rolls in his throat first, and the roar comes out of it with a metallic grind under the top, like wind through a rusted gate. It should feel like the sky answering him, not like an animal's anger. No reptile hiss and no lion.
- BreathRoar (HeavenlyBreathRun, from 1.45 s, 3.0 s, impact at 2.0 s): one long exhale of storm. It starts as the Roar, then thins into howling wind and crackling static as the breath stream leaves him. The loudest moment is the impact at 2.0 s; after it the sound frays like a storm passing.
- PostureGroan (PostureBreak, 0.08 s, 1.5 s, heaves at 0.7 s and 1.25 s): winded and pained, the iron of his body straining. Under the two heaves a faint human chest trace shows through, quiet enough to miss: the one foreshadowing of the death sigh. Nothing else carries it, not the DeathblowCry and not the hit grunts. Never a whimper.
- DeathCry (Death, 0.30 s, 1.5 s, collapse at 1.5 s): it rears up as a storm cry and falls as the collapse thud lands. The tail of it becomes a man's tired exhale, in time with the kneeling figure (sheet 6, Death).
- The non-voice cues (wing beats, glide wind, dive, vanish): torn leather in high wind, and thunder that ends on a metallic ring. The DiveScream cue is wind shrieking past his locked wings, not a voice. The idle Breath is a low storm rumble at rest.

**Movement**
- He is long and heavy. He moves spine first, each segment following the one before; the head leads, and the tail answers late.
- The wings beat from the shoulders with real weight: a downstroke lifts him, and he never hovers still.
- On the ground the four short legs plant and claw, and the body drags slightly. He is not a cat or a bird.

---

## 7. The Hollow-Bell Warden (`HollowBellWarden`, miniboss)

**Who and what he wants**
1. He was "sworn to ring for every burial at the Bell Graves", and "still strikes its cracked bell over graves no one visits" (`GuardRoster.luau:88-89`).
2. He belongs to the Bell Wardens, who want the bells ringing and the six chained (CANON_MAP 1.4).
3. His Hollow Toll rings the bell with the spade haft (`WorldDefinitions.luau:445-449, 474`).
4. His toll is the flat note (`story.md:101`). His bell is the seventh, the one flat bell C15 allows: it hangs unrung on the Bell Terrace, and its flat note is heard only when he strikes it, in his toll in the opening and in his fight (CANON_MAP 1.1, orchestrator ruling, 15 Dec; creator may overturn).
5. His banner is "THE HOLLOW BELL FALLS SILENT" (`WorldDefinitions.luau:480`).

**Voice direction**
A man of indeterminate age, worn thin. A hollow, nasal baritone, as if speaking into his own bell. Slow, with every word set down like a grave marker. Plain, churchyard English with no accent. He never sounds like a ghoul, a rasping zombie or a zealot shouting. Adjectives: *dutiful, hollow, lonely*.

**Lines**
- Intro (his only line in the story doc, 4.0.6): "The bells keep them."
- Phase change: none.
- Taunts:
  - "Mind the graves."
  - "One more to toll for."
  - "No one visits. I ring."
- Hit reactions: a cracked metallic rattle in the chest, a grunt and no words.
- Defeat: "Who rings now?"
- Victory over the player: he gives one toll and says nothing.

**SFX identity**
- His bell is the seventh, cracked and a half-tone flat, the one flat bell in the game (C15). It sounds only under his strike (orchestrator ruling, 15 Dec; creator may overturn). It plays on the Hollow Toll. It must not be the Bell threat mark, and no other bell may share its flatness.
- The spade haft knocks on bronze with a dull wooden thud before the ring.
- The spade bites grave earth on his digs and sweeps.

**Movement**
- His shoulders are stooped and his gait is a gravedigger's: weight low, each step tested.
- He swings the spade like a tool first and a weapon second: two hands, the hips turning, and the haft kept close.
- Before the toll he straightens for the first time, a ringer's posture. That straightening is the read.

---

## 8. Verity, the Borrowed Winter (great boss; no id yet)

Her story is **approved by the creator, 24 December 2026, 17:42**. The full text is `outputs/concepts/verity/VERITY_SHEET.md`. The creator's own drawing, `outputs/concepts/verity/verity_creator_design.png`, is the law for her look. Parts marked (candidate) come from the full text but go beyond the story the creator was shown; they still need their yes.

**Who and what she wants**
1. She is a red-haired fire mage, and her fire warms everyone but her.
2. Her people lived high in the mountains, and one winter did not end. They burned their fences, then their doors, then their beds. When only a handful of thorn twigs was left, she laid them in the cold hearth and prayed for fire. Something answered, and everyone lived. What it was is never named (candidate).
3. A year later it came for its price, and the price was the cold. She stepped in front of the others and took all of it alone. Every year since, on that one night, she stands in an empty golden hall, far from every door, so that it finds only her.
4. What she wants is that nobody else ever carries any of it. If she fell on that night, it would take the player next, so she wants the player gone. She does not hate the player (candidate).
5. Every prayer calls more fire, and it climbs higher up her cape. Partway through the fight she is losing, and for the first time she prays for herself: her hair, unlit until then, catches fire.
6. How it ends: she lives. The last blow is not aimed at her; the player cuts the burning train off her cape. The flames leave her hair, and a snowflake melts in her hand. One of her people sits down beside her, and this time she lets them stay. The price is settled for good; what answered never comes back for her people (creator, 24 December 2026, 19:12).
7. She is not one of the six and wears no chain of theirs (CANON_MAP 1.7, point 1). The thin gold chains at her waist are jewellery.

**What one sees on her**
- The embers along the hem of her cape move the whole time, from the first second to the last blow (the creator insists on this).
- Her breath smokes like frost in a warm hall; only hers, never the player's (candidate).
- Her golden wreath is made after those last thorn twigs. Her people made the heavy cape for her, the only help she has ever taken.
- Frost and snow are the price, taken from her alone. The cold never touches the player, and neither fire nor cold ever wounds her (candidate).
- Her hall is golden stone with tall round arches (creator's drawing). It stands in the Saltreach, where it never snows (candidate).

**Voice direction** (candidate)
A woman of about thirty. A clear, warm middle voice, never a whisper. Calm and courteous, as one speaks to a guest who must leave. She takes a breath before each line, and it can be seen. Plain English with no accent. She never shouts, pleads, laughs or echoes. Adjectives: *grave, kind, unbending*.

**Lines** (candidates, except the approved defeat line)
- Intro: "Go home. Tonight is mine."
- Phase change: "This once, for me."
- Taunt: "Further back. If I fall, it turns to you."
- Hit reactions: a short breath out, white in the air. Never a cry.
- Defeat (approved): "It is warm."
- Victory over the player: "I am sorry. I asked you to go."

**SFX identity** (candidate)
- Her fire crackles like thorn twigs in a small hearth. Hester's bloodflame has no crackle of wood (sheet 5).
- When she prays, the crackle stops for one beat; then the fire comes. The silence is the warning.
- The price sounds like frost ticking on glass.

**Movement** (candidate)
- She stands upright and turns slowly, and the long train sweeps round after her.
- Hands apart, she attacks. Hands together, she prays.
- She never kneels, not at the change and not at the end. At the end she sits down with her eyes open, so nobody takes it for dying.

---

## Owners

- The wording of every line belongs to canon-world. The Abbot's phase-change line is canon (reveal stage 6). Cairn's "The bowls are set." is the Underhall brief's.
- Voice clips and the SFX identities go to elevenlabs-sfx, after a usage check and inside the included characters; uploads need the creator's yes.
- Movement goes to each boss's animation owner:
  - the orchestrator for Anselm and the Host;
  - the Wu and Twins session for Hester, Voss and the Bulwark;
  - the Titan session for Cairn;
  - the Wyrm session for Skarn;
  - Drust's future owner (C11);
  - the expansion loop for the Warden.
- Combat Systems confirms that no voice line or sound lengthens a transition or covers a threat mark.
