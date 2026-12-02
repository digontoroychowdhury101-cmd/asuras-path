# UI research for Asura's Path

Scope: how Sekiro, Elden Ring, Lies of P, Nioh 2, Phantom Blade Zero, Black Myth: Wukong and Ghost of Tsushima handle UI, and what that means for a Roblox build.

**Evidence quality.** Web search returned guides, mods and reviews, not developer UI postmortems. Pixel positions, proportions, hex colours and animation timings are almost never published. Where a number is not in a cited page it is marked "(unsourced)" and comes from memory of play or footage; treat those as starting points to test, not facts. Items a source did not cover are listed as gaps.

## 1. Combat HUD minimalism

**Sekiro**
- Enemy posture sits directly under the enemy health bar; the player's posture is at the bottom of the screen. Posture and health recover in step: more health, faster posture recovery. Source: [samurai-gamers](https://samurai-gamers.com/sekiro-shadows-die-twice/posture-system/).
- Posture reads as a yellow bar just below the enemy's health, the bar you fill to break them. Source: [gamewith](https://gamewith.net/sekiro/article/show/8502).
- Gaps: exact boss-bar length and colour were not on any fetched page. From memory: boss bar is a thin red line at the bottom, wide, with posture as a centre-out bar above the player's vitality (unsourced). Posture fills from the ends toward the centre, so a near-break reads as a short gap in the middle (unsourced).

**Elden Ring**
- HP, FP and stamina are three separate gauges. Stamina is not consumed outside combat. Source: [Elden Ring wiki HUD](https://eldenring.wiki.gg/wiki/HUD).
- Equipment slots show the selected sorcery, left-hand weapon, right-hand weapon, and the current item plus the next one. Same source.
- The HUD can be set to Auto: it hides except the compass, and the triangle/Y button shows it briefly. Same source.
- Gaps: the wiki page gives no bar positions, colours, flask count or boss-bar details. From memory: three bars top-left, HP red, FP blue, stamina green, with length growing with stats; boss bar at bottom centre with the name above it and a pale damage segment trailing the loss; flask count on the item slot bottom-left (all unsourced).

**Lies of P**
- Blocking leaves a greyish highlight on the health bar: health you can win back by hitting. A dull red segment drains over time; the P-Organ changes the drain rate and transfer amount. Sources: [tryhardguides](https://tryhardguides.com/all-stats-in-lies-of-p/), [godisageek](https://godisageek.com/2023/09/lies-of-p-regain-mechanic-explained/).
- Perfect parries cost stamina only, not health. [godisageek](https://godisageek.com/2023/09/lies-of-p-regain-mechanic-explained/).
- Healing uses Pulse Cells: four at start, one recharges per bout of dealing damage once empty, shrine restores all. [samurai-gamers](https://samurai-gamers.com/lies-of-p/pulse-cell-guide/).
- So the delayed-loss segment doubles as gameplay information, not decoration.

**Black Myth: Wukong**
- The HUD appears only in combat or during certain actions. HP, mana, stamina and the gourd (heal) count form one cluster; Focus is a white circle that fills with points spent on heavy attacks. Source: [Nerd Stash](https://thenerdstash.com/black-myth-wukong-starter-guide/).
- Stamina is a yellow bar under health at bottom-left; Focus sits at lower right. Source: search summary of [PC Gamer / gamepressure](https://www.gamepressure.com/black-myth-wu-kong/tips-and-tricks/zf1157a).
- Transformations get a separate health bar (same search summary).

**Phantom Blade Zero**
- Reviewers report no HUD element while exploring and only the minimum in combat. [Digital Trends hands-on](https://www.digitaltrends.com/gaming/phantom-blade-zero-hands-on/).
- Everyone has a health bar and a Sha-Chi meter that mixes stamina, skill and power. Bosses have their own health bars, and a second phase brings a second bar. [Epic Games Store hands-on](https://store.epicgames.com/news/phantom-blade-zero-interview-hands-on-soulslike).
- An early build used a Sekiro-like posture bar instead of draining stamina. [Shacknews](https://shacknews.com/article/141173/phantom-blade-0-gamescom-2024-preview). Final build may differ.

**Nioh 2 and Tsushima.** No combat-HUD specifics were retrieved for Nioh 2. Tsushima shows information only when relevant. [Twinfinite](https://twinfinite.net/features/things-know-before-starting-ghost-of-tsushima/4).

**Pattern across the games.**
1. Vitals stay in one screen corner. Boss bars go at the bottom or top centre and are wide.
2. Combat-only elements fade out of combat (Wukong, Elden Ring Auto mode).
3. Delayed-loss segments are either gameplay (Lies of P regain) or a cue for damage size.
4. Heal-charge counts live on the item slot, not as a separate widget.

## 2. Diegetic and near-diegetic cues

- **Guiding Wind.** Wind, leaves and particles drift toward a pinned destination; swiping up on the touchpad strengthens it with line effects. Source: [Twinfinite](https://twinfinite.net/features/things-know-before-starting-ghost-of-tsushima/4). It only guides to places already marked on the map ([same search summary](https://twinfinite.net/features/things-know-before-starting-ghost-of-tsushima/4)).
- **Other world markers.** Golden trees with fireflies mark Fox Dens, songbirds mark haiku spots, thick black smoke marks enemy camps, thin white smoke marks side quests. A yellow bird leads to undiscovered places. Source: [Game Developer analysis](https://gamedeveloper.com/game-platforms/ghost-of-tsushima-design-analysis).
- **Enemy tiers by costume.** Enemy tier shows in clothing colour and armour, not numbers. Stats appear as abstract bars or descriptive text, not numbers. [Game Developer](https://gamedeveloper.com/game-platforms/ghost-of-tsushima-design-analysis).
- **Art director on the cost.** Removing the HUD makes the design problem harder. [search summary, CBR/Twinfinite](https://twinfinite.net/features/things-know-before-starting-ghost-of-tsushima/4).
- **Sekiro perilous kanji.** A red 危 flashes over the player's head for unblockable attacks. Players report it hides the enemy's body and slows reading thrust versus sweep; several say the sound cue is enough; mods replace it with blue or remove it while keeping audio. Sources: [Fextralife](https://sekiroshadowsdietwice.wiki.fextralife.com/Combat), [Steam thread](https://steamcommunity.com/app/814380/discussions/0/1771511442689734855), [Nexus mod 2216](https://www.nexusmods.com/sekiro/mods/2216). Lesson: a warning glyph should not sit on the thing the player must read.
- **Wukong.** HUD hides outside combat (above). Camera and audio as UI: no source retrieved; skip rather than guess.
- **Archer tell (Tsushima).** Archers duck before firing, with an extra visual-cue option in menus. [Game Developer](https://gamedeveloper.com/game-platforms/ghost-of-tsushima-design-analysis).

## 3. Typography

- Elden Ring's logo is a high-contrast engraved serif, variously reported as modified Mantinia or Agmena. Menu and item text is not documented; sources suggest a readable serif and name EB Garamond or Spectral as stand-ins. Both source faces are commercial; Cinzel and Cormorant are named as free alternatives. Source: [madegooddesigns](https://madegooddesigns.com/elden-ring-font/) and [fromsoftware-font](https://madegooddesigns.com/fromsoftware-font/). Secondhand and font-blog quality.
- A boss's name appears with the health bar at the bottom of the screen. Same search result. From memory: name sits above the bar, left-aligned, in warm off-white, mixed case in Elden Ring and Sekiro, no all-caps (unsourced). Check this against footage before copying.
- Size floors (Xbox Accessibility Guidelines 101/102): body text 26 px at 1080p and 52 px at 4K on console; 18 px at 1080p / 36 px at 4K on PC; contrast 4.5:1 for normal text and 3:1 for large text. Sources: [XAG 101](https://learn.microsoft.com/en-us/gaming/accessibility/xbox-accessibility-guidelines/101), [XAG 102](https://learn.microsoft.com/en-us/gaming/accessibility/xbox-accessibility-guidelines/102).
- Phones: no phone-specific source retrieved. Apple's 44 pt and Material's 48 dp touch targets are from memory (unsourced). Roblox phones in landscape give roughly 360 px of height (task brief).
- Letter-spacing: wide tracking on small all-caps labels, none on body text, is common practice (unsourced).

## 4. Inventory and equipment

- Elden Ring: equipment screen shows left-hand, right-hand, armour and quick-item slots; the current and next item appear on the HUD. [wiki HUD](https://eldenring.wiki.gg/wiki/HUD). Layout (grid left, description right, 3D character centre, green/red stat deltas) is from memory (unsourced).
- Nioh 2: the inventory is the series' main complaint. Reviews say there are too many drops with too many modifiers and that managing gear between missions is mandatory. Sources: [A.V. Club](https://www.avclub.com/nioh-2-s-inventory-system-is-hot-glutted-garbage-1842298694), [Cog Connected](https://cogconnected.com/?p=266137), [GamesRadar](https://gamesradar.com/nioh-2-review). Sorting and filtering from the equipment screen is documented for Nioh 3, not Nioh 2: [Nerdschalk](https://nerdschalk.com/?p=460947). Lesson: cap item variety; add sort and "compare to equipped" first.
- Wo Long's missing item comparison is cited as a regression from Nioh-style UI. [Steam thread](https://steamcommunity.com/app/1448440/discussions/0/3782499113698340389).
- Sekiro prosthetics, Lies of P and Wukong equipment: no layout sources retrieved. Gap.

## 5. Character creators

- Elden Ring: ten appearance presets, each with a short type description, then a "Detailed Appearance" sub-menu grouped into Age, Voice, Skin Colour, Face & Hair, Body. Favourites can be saved and loaded. Age is cosmetic; class sets stats and kit. Appearance can be changed later via the mirror at Roundtable Hold. Sources: [wiki](https://eldenring.wiki.gg/wiki/Character_Creator), [PC Gamer](https://www.pcgamer.com/elden-ring-character-creation/).
- Nioh 2: staged editor (Base: gender, face, posture, skin; Face: shape, eyes), shareable codes (not cross-platform), community presets promoted to in-game templates, and a Change Appearance option later. Sources: [Gamepressure](https://www.gamepressure.com/nioh-2/character-creation/z8d0bb), [Siliconera](https://www.siliconera.com/nioh-2-character-creation-contests-winning-submissions-will-be-made-as-presets-in-the-game/).
- Black Myth: Wukong and Lies of P: no creator; the protagonist is fixed so the camera, lighting and animation can all be authored for one body. (Reasoning, not sourced.)
- Camera framing, lighting and lineage presentation: not covered by any retrieved page. Gap. From memory: Elden Ring's creator uses a dim, warm, low-key key light with a slow turntable and drops you into a fixed three-quarter shot (unsourced).

## 6. Title screens

- Tsushima: the menu shows a sword stuck in a field with wind blowing; it is entirely dynamic. It changes with story progress: one sword before play, two swords mid-game, the shinobi mask late. Trigger points unknown. Sources: [Twisted Voxel](https://twistedvoxel.com/ghost-of-tsushima-title-screen-secret/), [GamingBolt](https://gamingbolt.com/ghost-of-tsushimas-dynamic-title-screen-revealed). The wind system layers a scrolling large noise pattern with a finer grass-detail texture ([PlayStation Blog](https://blog.playstation.com/?p=345372)), which is the likely driver (inferred).
- Camera amplitude, speed and music: not found. Gap. Elden Ring, Sekiro and Wukong title screens: not retrieved.
- Practical read: the screen is mostly one slow scene and a short list of options (unsourced for the other games).

## 7. Roblox fonts

Checked: `Enum.Font` has 53 items (value 0 to 100), per the [Creator Hub enum page](https://create.roblox.com/docs/reference/engine/enums/Font). Serif or near-serif items present: Bodoni, Garamond, Antique, Fondamento, GrenzeGotisch, Merriweather, SpecialElite (typewriter). Also present: Fantasy, Sarpanch, Gotham, GothamMedium, GothamBold, GothamBlack, Roboto, Oswald, JosefinSans, Nunito, Ubuntu, BuilderSans family, Arimo. **Cinzel is not in the list.** The `Font` datatype page documents `Font.new / fromName / fromId / fromEnum` but not a family list ([datatype page](https://create.roblox.com/docs/reference/engine/datatypes/Font)). A search snippet from the old developer site says Gotham maps to Montserrat in the newer system; I could not verify that. Weights for each face were not confirmed, so check in Studio.

Best fits (my judgement, not tested on screen): Merriweather for body and item text (sturdy, readable small); Garamond for titles and names, but check it in Play at small sizes; Bodoni only for large display text; Fondamento as an optional calligraphic accent. Do not use Antique/Fantasy for body text. Sans fallback for numbers: Gotham or Roboto. Cinzel would need an uploaded font family (licence check first, per project rules).

## Rules for Asura's Path

1. Vitals live in one corner: health, then stamina or posture, then resource, stacked, left-aligned. Nothing else sits within 10% of the screen's edge there.
2. Out of combat for 3 seconds, fade every bar except health out over 0.4 s; fade it back in over 0.15 s on any change. Test: stand still, only health remains.
3. A resource bar that did not change in the last 3 seconds is hidden unless it is below 100%.
4. Damage shows as a pale delayed segment that holds 0.4 s then drains over 0.5 s. Test: take a hit, count the hold.
5. If the delayed segment carries gameplay meaning (regain), give it its own colour that appears nowhere else.
6. Boss bar: bottom centre, at least 60% of screen width on landscape, name above it in the title font, phase changes add a second bar instead of resizing. Test: two bosses in view still read.
7. Posture or stagger for an enemy sits directly under its health bar, never in a different place.
8. Heal count goes on the quick-item slot as a numeral, not as separate pips.
9. Danger warnings use sound and a ground or weapon-glow cue, not a glyph over the enemy's body. Test: the warning does not cover the enemy's torso.
10. World cues first: smoke, birds, light and wind mark destinations before any arrow does; a waypoint arrow is opt-in.
11. Text minimums: at 1080p, body text 18 px and 26 px for anything the player must read mid-fight; scale by `viewportHeight / 1080` with a floor of 14 px real height on a 360 px tall phone. Test: screenshot at 640x360 and 3840x2160, both readable.
12. Contrast: body text 4.5:1 on its panel, large text 3:1. Add a dark panel or stroke rather than raising the brightness of the text.
13. Fonts: Merriweather for body, Garamond (check at small size) for titles and boss names, Gotham for numbers. Never Fantasy/Antique for gameplay text. Cinzel is not available without an upload.
14. Case: boss names and titles in title case, small labels in tracked caps only above 14 px; no all-caps paragraphs.
15. Touch targets at least 44 px real height on phones; hit area may exceed the visible art.
16. Item screens: list on the left, description on the right, preview in the middle; every stat difference vs equipped shows as a green or red number with a sign. Provide sort and filter before adding more item variety.
17. Cap item variety: no affix soup. A stat line must change a decision, or it is cut.
18. Character creator: start from 8 to 10 presets with a one-line description, then a grouped detail menu; add Save/Load Favourite and a Randomise button; the preview stays three-quarter framed with a slow turntable and a warm key light.
19. Title screen: one slow scene with real motion (wind-driven cloth or foliage), at most 4 menu entries, no overlay clutter. Test: static screenshot has a clear focal point.
20. Every rule above must pass at both extremes (360 px tall phone, 4K) before the screen ships.
