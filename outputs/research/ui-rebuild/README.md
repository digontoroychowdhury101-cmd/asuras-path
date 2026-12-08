# UI rebuild, December 2026

What was built, where it lives and how it was checked. The design rules and the critique of the three inspiration images are in `DESIGN.md`. The shipped-game research is in `UI_RESEARCH.md`.

## Built

| Facet | Files | Notes |
| --- | --- | --- |
| Forged kit | `src/client/Controllers/HudForge.luau` | Lacquer troughs with a bronze rim and chisel ends, faded hairlines, the broken six-spoke wheel, the flask gourd, Garamond tracking. |
| Combat HUD | `InterfaceController.luau` (`buildVitals`, `buildLoadout`, `buildBoss`), `VitalsTags.luau`, `BossHud.luau` | Posture hairline over a cinnabar health trough. Stamina (bone) and Qi (jade) are split under it. The gourd counts flasks. The boss name is in tracked Garamond, with the wheel seal on the bar. |
| Type and buttons | `HudKit.luau`, `UiKit.luau`, `Loading.client.luau` | Titles moved from Antique to Garamond. Primary buttons are lacquer with gilt rims instead of beige blocks. The loading plate is lacquer black. |
| Appearance (creation) | `CharacterCreation.luau`, `FighterAppearance.luau`, `ArmorSkin.luau`, `CharacterService.luau` (two `Appearance.Look` calls), `PauseMenu.luau` | Skin, hair, wraps and headband are the profile's own free looks, saved through `EquipCosmetic`. The server rebuilds the live character's attire, so the preview is the real character. Newcomers see it after the title, and anyone can reopen it from Respite. |
| Appearance (customisation) | `CharacterCustomise.luau`, `LookService.luau`, `LookRules.luau`, `Net.LookIntent` | Reached from Respite. Live preview on the real character, turned by drag or the right stick. Apply saves the look and Cancel restores it; previews are never saved. See "Character customisation" below. |
| Arsenal | `ArsenalPanel.luau`, `ArsenalEquipment.luau` | Garamond tabs with a fading gilt underline. The wheel seal marks the selected row. The nameplate is tracked. Inspection still goes through the unchanged `ItemInspection` API. |
| Loading and title | `src/loading/Loading.client.luau`, `src/loading/TitleScene.luau`, `src/loading/TitleMotion.luau` (mapped into `ReplicatedFirst.AsurasTitle`), `TitleScreen.luau` | The loading screen builds the 3D field at once and fades its veil over it. The title adopts that live field, so there is no cut between them. The field is a twilight pampas sea of painted cards and a weathered granite torii on a rolling field, whose far rises hide its edge, under a CC0 Poly Haven sunset sky, with four ranges of misty mountains rendered into the sky in Blender under the photograph's own light (`assets/CREDITS.md`). Camera drift, breathing and mouse parallax run every frame, and a travelling gust moves the grass. `TitleScene.refresh` holds the dusk look after the server's Lighting arrives. Menu: "Begin Journey" and "Settings". |

## Art sources

- Sky: Qwantani Sunset (Pure Sky), Poly Haven, CC0. `tools/blender/ui/title_ranges.py` renders four rings of ridged, forested terrain around a panoramic camera in Cycles, lit by the photograph, each surface fading by distance (and more in the valleys) into the sky colour behind it. Only the horizon band is rendered and pasted into the photograph. `tools/hdri_to_roblox_sky.py --yaw 143.5` cuts the faces so the photographed sun sits on Lighting's (azimuth 269.5, elevation 6.75, read in Studio). The script writes a JSON scene-state report (`--report`) to check before trusting a render. The ranges replaced the Part-built prism peaks and the floating far temple.
- Torii and field (`TitleKit`, brief in `TORII_BRIEF.md`). `tools/blender/ui/title_torii.py` builds a myojin torii in granite: a curved kasagi with lifted tips, leaning pillars, kusabi and daiwa. Its procedural moss, lichen, rain streaks and crust are original, baked to one 2048 set. The mesh is 7.9k tris.
- `tools/blender/ui/title_ground.py` builds the field as three 2040-stud panels. It is flat where the pampas stand and rolls from 330 studs out, and rises about 1850 studs out hide its edge. The torii mound is its own mesh.
- Both meshes were uploaded through Open Cloud and their IDs are in `assets/TITLE_KIT_UPLOADED.json`. `tools/build_title_kit.py` writes `assets/models/AsuraTitleKit.rbxmx`, which is mapped to `ReplicatedFirst.AsurasTitle.TitleKit`.
- They replaced the block torii, the wedge mound and the flat Plain, whose straight dark edge met the haze. Those Parts remain as the fallback if the kit is missing. Saved to Development v235.
- Wheel seal: `tools/blender/ui/wheel_emblem.py`, polished gold on cinnabar lacquer under a Standard view transform (AgX washed both out), drawn at 40 px on the title and 34 px on the appearance screen.
- Pampas: five original cards painted by `tools/gen_pampas_cards.py` (PIL). The sources sit in the git-ignored `assets/source/title_pampas/`.
- Tooling survey: `TOOLING_RESEARCH.md`.

## Icon inspiration sheets

`output/imagegen/icons/`: weapons, armour and headgear, talismans and consumables, HUD emblems. Prompts are in `PROMPTS.md`. These are inspiration only and are not uploaded or wired into the game.

## Verification

- Lune: `tools/test_ui_rebuild.luau` (new), `tools/test_title_scene.luau` (new) and the existing HUD, Arsenal, opening and device suites.
- `verify_all`: see the commit.
- Studio Play captures and the single-client and two-player results are recorded in `PLAYCHECK.md` (first run: 4 December, Development v309; latest: sixth pass, Development v339).
- Open from the sixth pass: a cyan band on the far ground during the first seconds of the title (cause not found), and the party strip with two real members (Studio test players cannot be friends).

## Party strip (4 December)

`src/client/Controllers/PartyStrip.luau` shows the other members of the player's party. Each gets a Garamond name over a thin cinnabar trough. A fallen member reads FALLEN over an empty trough, and the leader has a muted "leader" tag. The strip hides when the player is in no party, and also during cinematics and dialogue (HudVisibility layer "Vitals").
- It reads `PartyId`, `PartyLeader` and `PartyMembers` from the local player, and health from the replicated fighter, falling back to the Humanoid.
- Orchestrator decision, creator may overrule: the strip sits to the left of the vitals plate, because the key row is directly under the plate. On touch, or where the left side is too narrow, it moves above the plate.
- Test: `tools/test_party_strip.luau`, 32 checks. A run against a mutant without FALLEN, the leader tag and the Vitals layer failed exactly those 4. Play-checked on 4 December (v324): two local clients 16/16 with `tools/qa/PartyStripQA`, covering names, the leader tag, the 30 % fill, FALLEN, and hiding with no party and after disband (PLAYCHECK.md).

## Expansion hand-offs closed in code (7 December)

- **M1-06, a failed attribute check in dialogue.**
  - A choice whose `Requires` attribute check the player falls short of stays on the list, greyed, with its number under the label: "ArcaneQi 8 of 12", in the server's own wording.
  - `DialogueRules.requirement` reads the check, and `DialogueView` draws it. Flag checks are still left to the server.
  - Test: `tools/test_dialogue_requires.luau` (14 checks), which renders the real DialogueView. The suites that mock DialogueView's modules (`test_merchant_sell`, `test_progression_runtime.py`) gained the DialogueRules mapping, with no check changed.
- **M1-09, the vow-bead count.**
  - The altar's level-up page shows "Vow beads N · next at M" ("· all steps" at the cap) under the Essence quote.
  - `LevelPreview` adds the same bead bonus as `ProfileStore.DeriveStats` (`ProgressionRules.vowBonus`), so the health and posture projection matches the server.
  - The count is read from `AsuraGuardsCleared`, the player attribute WorldService publishes from `world.minibosses`.
  - Built by a codex-worker. Test: `tools/test_vow_bead_display.luau` (25 checks, including a match with the server's DeriveStats at 0 to 40 beads).
- **Owed:** a Studio look at both screens: the digger's ledger choice at low ArcaneQi, and the altar page.
- Other board hand-offs were already done: knot pips (`KnotPips`), the party strip, the ledger panel, the BossShot partner, the Twins' overhead tag. Wagers are closed, so no wager panel is needed.

## Character customisation (item 7, started 7 December)

The Respite menu's Appearance route now opens a dedicated screen, `CharacterCustomise`, instead of the first-run creation screen. The creation screen still greets newcomers after the title.

**What the player gets.**
- Four rows: skin, hair, wraps and headband. Each row offers only the looks the profile owns, in the creation screen's order, with an "n of m" count.
- A live preview on the real character in the world, framed by the creation shot. A drag or the right stick turns the camera round the figure. The combat keys are left alone, since `InputMap` owns them.
- Apply saves the look and closes the screen. Cancel puts the saved look back. Until Apply, a line reads "Not saved until you apply."
- Controls:
  - Mouse: arrows, buttons and drag.
  - Touch: taps and drag. Hit targets stay at 44 pt or more at the smallest scale.
  - Keyboard: arrows or WASD, Enter and Backspace (Roblox keeps Esc for its own menu).
  - Gamepad: D-pad, A and B. Down from the last row reaches Cancel and Apply.

**How it is kept safe.**
- A separate remote, `Net.LookIntent`, so its traffic never spends the shop's rate budget. Every packet is checked by `LookRules.packet`: exact keys, all four slots, ids of at most 64 word characters.
- `LookRules.allowed` checks each id against the catalog slot and the profile's owned set.
- Previews re-dress the rig without saving, held to 4 a second (burst 6). A preview over the limit waits and is applied once, so the figure always ends on the player's last choice. An over-limit preview reads no profile.
- Open has its own limit: 1 a second, burst 3.
- Cancel is never limited or refused while busy. It only puts the saved look back, and the client sends it on every close that is not an Apply. Death or respawn also closes the screen as a Cancel.
- Apply writes all four slots in one transaction, at most once a second, and re-checks ownership inside it. The client waits up to 25 seconds for the answer, longer than the profile store's own wait. A failed Apply keeps the player's choices on screen.
- A place missing the module, its rules or the remote still boots. The server starts the service in a deferred task with timed waits, and the client loads the screen on first use, falling back to the first-run screen.
- Leaving mid-preview keeps the saved look, so a rejoin shows what was applied. No schema change: `equippedCosmetics` already holds the four slots, with defaults for older saves.
- Looks never touch stats, weapons, styles or progression.

**Known trade-off.** Other players in the server see the previews, because the preview is the real character. Cancel or a disconnect restores the saved look for everyone.

**Checks so far.**
- Local: `test_look_rules` 102/0 and `test_look_service` 75/0, both run by verify_all. `test_ui_rebuild` loads the screen with stubbed services and checks the turned shot and the close, unbind and key wiring.
- Static review by an Opus reviewer: five confirmed bugs, all fixed. Cancel was dropped when the bucket was empty, previews read the profile before the rate check, the client gave up on Apply before the server, Cancel and Apply could race, and a late respawn preview could reach a newer screen. The hangs on a partly synced place are fixed too.
- **Studio (8 December, queue item 10, not saved):** single client passed, Apply, Cancel and the turned shot included; Esc opened Roblox's own menu, so the back key is now Backspace (7b16b4a2). Two players scored 9/9 with `tools/qa/LookMultiClient`: the other player sees each preview, the Apply and the Cancel. That run also found two `Net.LookIntent` remotes left by stray Rojo syncs; PreSaveAssetCheck now fails on duplicate siblings (6a471ec7).

## Arsenal: compare to equipped (8 December)

UI_RESEARCH section 4: "add sort and compare to equipped first". The weapon card already compared the selected weapon with the wielded one (light, heavy, reach, swing). Now:
- **Armour.** An unworn set reads "vs Cinnabar Guard: protection 18% (+5.6) ▲ · posture 30 (+9) ▲ · movement 92% (−5) ▼" against the worn set at its own reinforcement, or "vs no armour" when nothing is worn. This replaces the plain "Current armour" block. The words come from `ArsenalFacts.versus`, shared with the weapon card.
- **Colour.** On both cards each gain "(+n) ▲" is jade and each loss "(−n) ▼" is blood (`HudKit.Palette`), as rich text. An even "(=)" keeps the line's colour.
- `ArsenalEquipment.armorVersus` and `.marked`; tests in `tools/test_arsenal_codex.luau`. Sorting is not built: the Arsenal holds at most a few items per tab.

## Combat Systems HUD requests (8 December)

- **Parry cue:** the enemy plate's gold "PARRY!" ring reads `CombatSettings.Posture.DeflectWindow` plus `Plate.ReactionLead` (0.17 s). Today it turns gold 0.27 s before impact, so a press counts for reaction times from 0.17 to 0.27 s. The rule is recorded in Combat Systems' `TIMING_CONTRACT.md`.
- **Open:** while `snapshot.Open` is true (a deflected attacker's recoil, or a dodged swing's recovery), the guard ring does not read as guarding, and the enemy plate shows a steady "OPEN" beside its posture bar.
- **Clean evade:** an own `Evade` with Value > 0 reads "CLEAN EVADE" instead of "EVADED". It does not name the counter: in Combat's 19b video (8 Dec) players read that as a landed hit. "COUNTER" shows only on the player's own `CounterHit`, at 48 px on an ink plate, at or below 0.42 of the screen height (further down the screen than the other callouts), clear of the area banner. It never replaces a live PARRY!, POSTURE BROKEN or perilous warning (`ContactCues.Counter`, `tools/test_counter_callout.luau`).
- **Armoured hit:** an `Armored` contact pops its damage number (none when it dealt 0 health), and the attacker reads "ARMOURED · NO STAGGER".
- All four are safe before the combat branch merges: the new fields are nil and the new event never arrives, so today's screens are unchanged. Tests: `test_enemy_bars` and `test_combat_contact`.
