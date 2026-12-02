# Oath-Bound Monk: story character and voice direction

Written 2 December 2026 for backlog row AU-1 (`outputs/research/asuras-path-development/IMPLEMENTATION-BACKLOG.md:69`). Read-only research written in plain English for the creator and for the parallel ElevenLabs voice-matching pass.

Every repo claim cites `path:line`. Found facts stay separate from recommendations. No audio files were opened or played, so every vocal judgment rests on repo text, `audio.md` voice metadata, and loudness numbers. Those acoustic traits stay marked unverified by ear until the creator listens.

---

## 1. Character: the Oath-Bound Monk

### Found facts in the repo

- **Role and location:** Spawn `Fo01_A` in encounter group `Fo01`, stationed alone on the Bellwood road between the Monastery Gate and Bell Terrace altars (`src/shared/Overworld.luau:174`, `src/shared/QuestRules.luau:14-17`). He stands twelve strides from the tongueless bell (`src/shared/QuestRules.luau:14-18`), which hangs low in a timber frame above a warm heap of dark iron (`src/server/Services/NarrativeWorld.luau:17-55`).
- **Name:** His code id and current in-game display name are `CorruptWanderingMonk` and `"Corrupt Wandering Monk"` (`src/shared/WorldDefinitions.luau:358-360`). The grimdark pass proposes renaming his display label to `"Oath-Bound Monk"` (backlog `SG-2.7`, pending creator approval) because `"Corrupt"` sounds like evil magic, whereas his real condition is an oath that outlived its cause (`outputs/research/asuras-path-development/story-grimdark.md:43`, `outputs/research/asuras-path-development/IMPLEMENTATION-BACKLOG.md:324`). `src/shared/QuestRules.luau:3` already calls him `"the oath-bound monk of encounter Fo01"`.
- **Build, look, and fighting style:** He stands at normal human height (no `Scale` override, unlike the taller Cursed Swordsman at `1.2` or the hulking Hollow-Bell Warden at `1.35`, `src/shared/WorldDefinitions.luau:358-384, 415`). He is the weakest ordinary enemy in the game (`MaxHP = 85`, `MaxStamina = 90`, `PostureCapacity = 80`, `PoiseArmor = 0.1`, drops `45` Essence, `src/shared/WorldDefinitions.luau:362-377`) and the commonest Bellwood foe (0.55 share of forest encounters, `src/shared/Overworld.luau:171`, `outputs/research/asuras-path-development/story.md:64`). He fights unarmed (`Weapon = "Unarmed"`, `src/shared/WorldDefinitions.luau:361`) with ash-grey skin, a rust kasaya draped over one shoulder, a dark robe, a rope belt, twelve wooden prayer beads, stained cloth forearm wraps, iron-knuckled fists, and ember eyes (`src/server/EnemyAppearance.luau:55-79`).
- **Behaviour:** He walks a tight 14-stud patrol around his post, blocks often (`GuardChance = 0.45`), attacks with measured aggression (`0.55`), and turns back if pulled past 90 studs (`src/shared/WorldDefinitions.luau:363-376`). Proposal `SG-3.5` (not yet built) adds a bow to the bell rack before fighting and a kneel after resetting (`outputs/research/asuras-path-development/story-grimdark.md:77`, `outputs/research/asuras-path-development/IMPLEMENTATION-BACKLOG.md:330`).
- **Place in the story:** Before Shen, the Fallen Abbot's monks kept the celestial pillars by making vows and ringing bells to renew them (`outputs/research/asuras-path-development/story.md:34`). These wandering monks are the remnant of that older line (`outputs/research/asuras-path-development/story.md:43, 64`). Under the Bell Wardens faction proposal, they want the bells kept ringing and the six sovereigns chained because empty pillars open the Abyss (`outputs/research/asuras-path-development/story.md:59-60`, `outputs/research/asuras-path-development/story-grimdark.md:110`).
- **How other characters frame him:**
  - Lady Lin sends you for smithing ore: `"Gao's forge is out of ore. A monk on the Bell Terrace road guards a bell with its tongue cut out."` (`src/shared/NarrativeCatalog.luau:61`) and `"The monk is past the glade, where the road bends. Gao has nothing to hammer until you return."` (`src/shared/NarrativeCatalog.luau:65`).
  - The objective card warns: `"A monk keeps the tongueless bell on the Bell Terrace road, past the glade · he will not step aside"` (`src/shared/Objectives.luau:175`).
  - Lifting the iron under the bell displays: `"Under the bell is dark iron, still warm. Someone paid for it."` (`src/shared/QuestRules.luau:24`).
  - Master Smith Gao later tells you what the ore really is: `"It rings. This was a bell, and a man gave himself to it."` (`src/shared/NarrativeCatalog.luau:69`).

### Lines he says today

The monk has no dialogue nodes in `src/shared/NarrativeCatalog.luau`. He speaks two combat barks, wired by cue key in `src/shared/PresentationAssets.luau:79-80` and played by `src/client/Controllers/GameFeelController.luau:40-44, 165-169, 191-193`. Their spoken text comes from the grimdark v2 slice table (`outputs/research/asuras-path-development/story-grimdark.md:17-18`), recorded with the ElevenLabs voice George (`outputs/research/asuras-path-development/audio.md:247-255, 274-275`).

1. **Sighted bark (`Bark_Monk_Sighted`, Q5):**
   - Spoken text today: `"Leave it hanging. It has cost enough."` (`outputs/research/asuras-path-development/story-grimdark.md:17`).
   - Superseded v1 draft: `"Leave the bell be."` (`outputs/research/asuras-path-development/story.md:146`).
   - Trigger and asset: played once per life from his body when `Fo01_A` enters `Alert`, `Engage`, or `Combat` within 70 studs (`src/client/Controllers/GameFeelController.luau:42-43, 165-168`), asset `rbxassetid://97794024790301` (`src/shared/PresentationAssets.luau:79`), normalised length 2.77 s (`outputs/research/asuras-path-development/audio/normalised/manifest.csv:27`).
2. **Defeat bark (`Bark_Monk_Falls`, Q6):**
   - Spoken text today: `"Let it hang."` (`outputs/research/asuras-path-development/story-grimdark.md:18`, unchanged from v1 at `outputs/research/asuras-path-development/story.md:147`).
   - Trigger and asset: played at his body on `KO` within 70 studs (`src/client/Controllers/GameFeelController.luau:191-192`), asset `rbxassetid://110634406159885` (`src/shared/PresentationAssets.luau:80`), normalised length 1.41 s (`outputs/research/asuras-path-development/audio/normalised/manifest.csv:26`).

### Character profile (inferred from canon)

- **Who he is:** A common sentry from an older temple order, left at a roadside post long after the temple fell and the bell lost its clapper. He is a rank-and-file keeper, not a sage, not a cult zealot, and not a martial arts master.
- **His oath:** Guard the seventh bell and stop anyone from taking what rests under it. Nobody with authority ever relieved him, so the vow itself acts as his leash (`outputs/research/asuras-path-development/story-grimdark.md:76-77`). He may no longer understand the whole scheme, or he understands and still cannot walk away.
- **Age and build:** Late 30s to early 50s. Lean, weathered, human-sized, and hardened by standing watch outdoors. His fists are wrapped in stained cloth and iron knuckles; he fights like someone who has kept a guard post for years, not a frail elder and not a hulking brute.
- **Why he fights:** Duty without hatred. He does not chase pilgrims down the road; he only fights when you step up to his bell to strip the iron beneath it. Stepping aside would break the only thing left of his life.
- **How he speaks:** Short, plain, low, and flat (`outputs/research/asuras-path-development/story-grimdark.md:9`: `"Each line is two short sentences or fewer. Voice them flat and low. Nobody shouts."`). He wastes no breath on threats, curses, or sermons. He speaks the way an exhausted watchman warns a stranger away from a grave.
- **What the player should feel hearing him:** Quiet guilt and unease. Lin frames the errand as a routine ore run. The monk's voice should make the player realise they are cutting down a tired man still keeping his post, not clearing a mindless monster. When he dies asking you to leave the bell alone, and Gao later explains that the iron came from a man who gave himself to a bell, the fight should feel heavier in hindsight.

### Recommendation: what lines he should have

- **Recommendation:** Keep the two current v2 lines (`"Leave it hanging. It has cost enough."` at `story-grimdark.md:17` for Q5 and `"Let it hang."` at `story-grimdark.md:18` for Q6) and keep his total count at two barks (sighted and defeat). Do not add mid-fight shouts or taunts.
- **Reason:** Both v2 lines already do the story work in nine words. Q5 plants the word `"cost"` right before the warm iron prompt (`"Someone paid for it."`, `src/shared/QuestRules.luau:24`) and Gao's reveal (`"a man gave himself to it"`, `src/shared/NarrativeCatalog.luau:69`). Q6 lets him die still focused on the bell rather than cursing the player. Adding combat taunts would break the tired watchman tone and make him sound like a standard noisy enemy. If the creator decides to re-record with a new voice under AU-1, Section 4 offers three alternative scripts in case a fresh phrasing reads cleaner in ElevenLabs.
- **Cost:** Zero credits and zero code edits if the current wording and George recording stay. About 50 to 80 ElevenLabs credits plus re-normalisation and re-upload of two mp3s (updating `assets/RD_SLICE_AUDIO_UPLOADED.json`, `assets/CREDITS.md`, and `src/shared/PresentationAssets.luau:79-80`) if a new voice or revised script is chosen.

---

## 2. Casting direction

### Found facts on the existing cast and model

- **Model limits:** All game speech uses ElevenLabs `eleven_v4` with plain text, no audio tags, and `generations_count 1` (`outputs/research/asuras-path-development/audio.md:49, 63, 243`). Because `eleven_v4` has no stability or speed sliders (`audio.md:49`), the chosen voice's natural pacing and tone must already fit the character.
- **Master Smith Gao:** Cast as `Eldrin, Wise Ancient Wizard Storyteller` (`LvmvHEBEmMJBJw9UuhwO`). Library description: `"gentle rasp, patient cadence"`, gravelly, old, RPG questgiver (`audio.md:53`).
- **Lady Lin:** Cast as `Simone, Calm, Warm Narrator` (`UrHwYe995WqRWGlA4spv`). Library description: `"Warm, grounded contralto, calm, unhurried, low vocal tension"` (`audio.md:54`).
- **Wandering Hermit:** Cast as `Arkadius, Old Storyteller` (`O4uxPTtvgxrA0QCLHI1J`). Library description: `"deep, raspy... quick with a dry joke. Use with v4."` Scottish accent marks him as an outsider on the road (`audio.md:55`). `audio.md:55` already warns that Gao and the Hermit both sit in the gravel register.
- **Voices already spent on townsfolk barks (excluded from the monk):** `Lauren A` (water carrier, stroller), `Bronwyn` (Australian stroller), `Noah` (middle-aged conversational merchant), and `Potato` (dry, stoic, earthy caravan hand) (`audio.md:56-59, 247`).
- **Playback setting:** The monk's lines play outdoors on the Bellwood road within 70 studs (`src/client/Controllers/GameFeelController.luau:43, 168, 192`), normalised to `-20 LUFS` (`audio.md:216`) while music and ambience duck 5 dB (`outputs/research/asuras-path-development/PLAN.md:211`).

### Voice design specification for the Oath-Bound Monk

- **Age:** 38 to 52. Weathered adult in the back half of working age, still physically able to fight unarmed (`src/shared/WorldDefinitions.luau:361-362`), not an elderly sage and not a young recruit.
- **Register:** Low baritone. Sits firmly in the chest so it carries weight over forest wind and blade impacts without dropping into a theatrical monster bass or rising into a nervous tenor.
- **Timbre:** Dry, plain, slightly hollow or worn from standing outdoors in silence. Light natural grit is acceptable, heavy old-man gravel is not. Avoid velvety audiobook polish, warm comfort, or villainous snarl.
- **Pace:** Slow-to-medium, clipped, and economical. He says one short thought, stops, and wastes no syllables. No lyrical storytelling rhythm and no rushed panic.
- **Breath:** Heavy, tired, and understated. On Q5 (sighted), steady and slightly tight in the chest, like a guard rising to meet a trespasser. On Q6 (defeat), breath dropping out at the end of the three words, flat and spent rather than screaming or theatrical gasping.
- **Accent policy:** Neutral or lightly grounded general English (plain British or North American) with no strong regional stamp. Bellwood is the order's home ground (`outputs/research/asuras-path-development/story-grimdark.md:49`), and a distinctive regional accent on a common monk risks sounding like an outsider or pulling focus during a 2.7-second combat bark.
- **Emotional range:** Narrow and flat (`outputs/research/asuras-path-development/story-grimdark.md:9`). His two barks require only two restrained shades:
  1. **Sighted (Q5):** Reluctant, tired firmness. Warning without anger or threat.
  2. **Defeat (Q6):** Quiet resignation. Still worried about the bell, not angry at the player.
  - **Do not cast for:** anger, battle-cry projection, villainous venom, warmth, friendliness, soothing bedtime cadence, or dry humour.

### Explicit contrast with Gao, Lin, and the Hermit

| Cast member | Current voice (`audio.md:53-55`) | Vocal space they occupy | How the monk must contrast |
|---|---|---|---|
| Master Smith Gao | Eldrin (`LvmvHEBEmMJBJw9UuhwO`) | Old, heavily gravelly, patient mentor cadence, loud raw delivery | Younger, far less gravelly, clipped instead of patient, worn duty instead of smith-master wisdom |
| Lady Lin | Simone (`UrHwYe995WqRWGlA4spv`) | Female warm contralto, smooth, unhurried, low vocal tension | Male, dry instead of warm, rough-edged and tired instead of serene ritual poise |
| Wandering Hermit | Arkadius (`O4uxPTtvgxrA0QCLHI1J`) | Old, raspy, Scottish outsider, wry dry humour | Younger, dry without heavy rasp, neutral accent, zero humour or storyteller wink |

### Recommendation: casting brief for AU-1

- **Recommendation:** Cast the monk as a 40-to-50-year-old, dry, low-baritone, neutral-accent male speaker with flat, tired restraint and no "storyteller", "friendly", "warm", or "heavy gravel" profile.
- **Reason:** Gao and the Hermit already crowd the old-gravel storyteller lane (`audio.md:53, 55`), and Lin owns warm calm (`audio.md:54`). A younger, drier, plain-spoken sentry separates the monk cleanly from all three Sanctuary and road NPCs and matches his physical build and grimdark role (`src/server/EnemyAppearance.luau:55-79`, `story-grimdark.md:9, 75-77`).
- **Cost:** Searching ElevenLabs voice profiles costs 0 credits. Generating three fresh Q5 auditions (37 characters each) costs about 111 credits total, inside the 29,199 credits left on the Starter plan (`audio.md:274, 277`).

---

## 3. Audition ranking

### Found facts: files beside the audio

Listing `outputs/research/asuras-path-development/audio/auditions/` by name only shows exactly 12 `.mp3` files and no JSON or ledger files inside that folder:

- `gao_eldrin.mp3`
- `gao_rick.mp3`
- `gao_schmitz.mp3`
- `hermit_arkadius.mp3`
- `hermit_noah.mp3`
- `hermit_potato.mp3`
- `lin_bronwyn.mp3`
- `lin_niki.mp3`
- `lin_simone.mp3`
- `monk_ernie.mp3`
- `monk_george.mp3`
- `monk_nathan.mp3`

Text records beside the audio confirm how they are used today:
- `outputs/research/asuras-path-development/audio.md:53-59, 108-116, 247-255` holds the voice names, ElevenLabs voice IDs, shortened library descriptions, and durations for all 12 files.
- `outputs/research/asuras-path-development/audio/normalised/manifest.csv:26-27` and `assets/RD_SLICE_AUDIO_UPLOADED.json:15-36` show that only `monk_george` was carried forward into the uploaded and Approved production barks (`Bark_Monk_Sighted` at 2.77 s and `Bark_Monk_Falls` at 1.41 s).
- `assets/CREDITS.md:211` credits Eldrin (Gao), Simone (Lin), Arkadius (Hermit), and George (the monk).
- `outputs/research/asuras-path-development/IMPLEMENTATION-BACKLOG.md:595-599` confirms that the five townsfolk barks (including Potato's caravan hand line and Noah's merchant line) are offline `.mp3` files only and have not been normalised or uploaded yet.

Every ranking judgment below is based strictly on these written metadata notes and is **unverified by ear** until the creator listens.

### Ranking for the Oath-Bound Monk (best to worst)

1. **`monk_george.mp3`** (George, Seasoned, Calm and Resonant; Q5, 2.72 s): Best ready-to-use fit among the monk auditions because he reads Q5 with deep, mature, quietly authoritative restraint, though his German accent, polished resonance, and hint of dry humour sit slightly off-brief (`audio.md:251, 255`).
2. **`hermit_potato.mp3`** (Potato; Hermit greeting, 7.76 s): Closest timbre match on paper (`"Dry, stoic, earthy"`, `audio.md:59`), but it was never tested on Q5 and is currently reserved for an un-uploaded caravan hand bark (`audio.md:59, 138`, `IMPLEMENTATION-BACKLOG.md:595`).
3. **`gao_rick.mp3`** (Rick; Gao greeting, 8.88 s): Unused in the game and described as `"flatter and American"` (`audio.md:53`), which suits flat, neutral-accent delivery better than friendly or soothing voices, though his age and timbre are not detailed and he has not read Q5.
4. **`monk_ernie.mp3`** (Ernie, Mature, Calm, Reassuring, Deep; Q5, 2.64 s): Tested on Q5 with a deep, calm, unaccented profile, but `"older man"`, `"reassuring"`, and `"friendly"` (`audio.md:252, 255`) soften a grim watchman into a kindly elder.
5. **`monk_nathan.mp3`** (Nathan, Warm, Deep Sleep Story Narrator; Q5, 2.80 s): Tested on Q5 with deep pacing, but `"warm"` and `"soothing bedtime narration"` (`audio.md:253`) directly undermines the grimdark road encounter.
6. **`gao_schmitz.mp3`** (Matthew Schmitz; Gao greeting, 9.20 s): Unused in the game, but `"venom"` suited to a villain (`audio.md:53`) turns a weary duty-bound monk into an angry cartoon antagonist.
7. **`hermit_noah.mp3`** (Noah; Hermit greeting, 7.36 s): Fits the middle-aged range, but `"wise, conversational"` (`audio.md:58`) is too warm and chatty, and he is already reserved for the townsfolk merchant and as the Hermit fallback (`audio.md:55, 58`).
8. **`gao_eldrin.mp3`** (Eldrin; Gao greeting, 9.28 s): Disqualified because he is already uploaded as Master Smith Gao (`audio.md:53`, `assets/RD_SLICE_AUDIO_UPLOADED.json:180`) and sounds too old and gravelly.
9. **`hermit_arkadius.mp3`** (Arkadius; Hermit greeting, 8.16 s): Disqualified because he is already uploaded as the Wandering Hermit (`audio.md:55`, `assets/RD_SLICE_AUDIO_UPLOADED.json:202`) and brings an old, raspy, Scottish, wry storyteller tone.
10. **`lin_niki.mp3`** (Niki; Lin greeting, 10.64 s): Unused, but wrong vocal gender and register (`"British and softer"` female, `audio.md:54`) for a monk written as `"he"` (`src/shared/Objectives.luau:175`).
11. **`lin_bronwyn.mp3`** (Bronwyn; Lin greeting, 11.44 s): Wrong gender and register (Australian female storyteller) and already assigned to a townsfolk stroller bark (`audio.md:54, 57`).
12. **`lin_simone.mp3`** (Simone; Lin greeting, 10.96 s): Wrong gender and register (warm female contralto) and already uploaded as Lady Lin (`audio.md:54`, `assets/RD_SLICE_AUDIO_UPLOADED.json:323`).

### What none of the 12 auditions covers

- **The exact target voice on Q5:** None of the three monk auditions (`monk_george`, `monk_ernie`, `monk_nathan`) was pulled from a dry, weary, 40-to-50-year-old soldier or sentry profile. All three come from calm, resonant, reassuring, or sleep-narrator library voices (`audio.md:251-253`).
- **Audible weariness without age-gravel or polish:** None of the files pairs neutral-accent flatness with outdoor physical fatigue. The closest timbre on paper (`hermit_potato.mp3`) and the flattest neutral voice (`gao_rick.mp3`) were never auditioned on Q5, and Potato is tentatively sitting on a townsfolk bark.
- **Defeat breath and drop-off:** None of the files in `auditions/` tests Q6 (`"Let it hang."`, `story-grimdark.md:18`), so none shows how any candidate handles a quiet, spent three-word dying line (only George has a separate production file in `voice_v2/monk_falls.mp3`).
- **Ear verification:** No audition has been heard by the creator yet (`audio.md:7, 247`), so real accent weight, harshness, and contrast against Gao and the Hermit remain unverified.

### Recommendation: how to resolve AU-1 from these auditions

- **Recommendation:** Have the creator listen to `monk_george.mp3` first (with `hermit_potato.mp3` and `gao_rick.mp3` as tone references). Keep George only if his accent sounds faint and his delivery feels worn rather than polished; otherwise run one fresh 3-voice audition batch matched to the Section 2 brief rather than falling back to `monk_ernie.mp3` or `monk_nathan.mp3`.
- **Reason:** George is already normalised, uploaded, and Approved for both barks (`assets/RD_SLICE_AUDIO_UPLOADED.json:15-36`), so keeping him costs nothing if he passes by ear. If he misses the tone, neither Ernie (`"friendly"`) nor Nathan (`"bedtime"`) fixes the underlying problem of calm-narrator casting, so a targeted new shortlist from the parallel ElevenLabs pass will beat both.
- **Cost:** 0 credits to listen and keep George. About 123 credits (~37 x 3 for three Q5 auditions plus ~12 for one final Q6, `audio.md:274-275`) plus re-normalisation and re-upload of two files if a new voice replaces him.

---

## 4. Alternative bark scripts for a fresh audition

Each line below follows the grimdark slice rule (`outputs/research/asuras-path-development/story-grimdark.md:9`: two short sentences or fewer, spoken flat and low, no shouting) and uses plain words that work in ElevenLabs `eleven_v4` without audio tags (`outputs/research/asuras-path-development/audio.md:49, 63`). Because the monk's barks are audio-only with no dialogue subtitle node (`outputs/research/asuras-path-development/IMPLEMENTATION-BACKLOG.md:593-594`), changing a bark's wording cannot desync any written UI text.

### Proposed alternative scripts

1. **Sighted alternative A (Q5 slot):** `"Walk past. The bell stays where it hangs."`
   - **Intended delivery:** flat tired warning, no anger.
   - **Why it fits:** Signals immediately that he is holding a post rather than hunting you, and stays plain enough to expose any overly theatrical narrator cadence.

2. **Sighted alternative B (Q5 slot):** `"Keep your hands off the iron. I am still on watch."`
   - **Intended delivery:** low worn duty, heavy exhale.
   - **Why it fits:** Ties directly to the warm iron under the bell (`src/shared/QuestRules.luau:24`) and his unended sentry oath (`story-grimdark.md:75-77`). The second sentence tests whether a candidate voice sounds exhausted rather than heroic.

3. **Defeat alternative C (Q6 slot):** `"Leave the bell. I stood my watch."`
   - **Intended delivery:** quiet spent exhale, fading flat.
   - **Why it fits:** Keeps his final focus on the bell like Q6 (`"Let it hang."`, `story-grimdark.md:18`) while giving `eleven_v4` enough syllables to land a quiet dying drop-off instead of cutting off abruptly at 1.4 seconds (`audio/normalised/manifest.csv:26`).

### Recommendation: how to use these in a fresh audition

- **Recommendation:** Audition any new candidates on the current Q5 line (`"Leave it hanging. It has cost enough."`, `story-grimdark.md:17`) first, and use Sighted alternative B (`"Keep your hands off the iron. I am still on watch."`) only as a tie-breaker between the top two voices.
- **Reason:** Keeping Q5 as the first test gives a fair side-by-side comparison against `monk_george.mp3` on the exact same words. Using Sighted alternative B as the tie-breaker tests whether the voice holds a flat, worn soldier cadence on a slightly longer line before spending credits on final normalising and upload.
- **Cost:** About 37 ElevenLabs credits per candidate for Q5, plus about 50 credits per tie-breaker clip (50 characters). No Luau or UI text edits are needed unless the creator also changes the upload IDs in `src/shared/PresentationAssets.luau:79-80` and `assets/RD_SLICE_AUDIO_UPLOADED.json:15-36`.
