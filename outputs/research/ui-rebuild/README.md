# UI rebuild, December 2026

What was built, where it lives and how it was checked. The design rules and the critique of the three inspiration images are in `DESIGN.md`. The shipped-game research is in `UI_RESEARCH.md`.

## Built

| Facet | Files | Notes |
| --- | --- | --- |
| Forged kit | `src/client/Controllers/HudForge.luau` | Lacquer troughs with a bronze rim and chisel ends, faded hairlines, the broken six-spoke wheel, the flask gourd, Garamond tracking. |
| Combat HUD | `InterfaceController.luau` (`buildVitals`, `buildLoadout`, `buildBoss`), `VitalsTags.luau`, `BossHud.luau` | Posture hairline over a cinnabar health trough. Stamina (bone) and Qi (jade) are split under it. The gourd counts flasks. The boss name is in tracked Garamond, with the wheel seal on the bar. |
| Type and buttons | `HudKit.luau`, `UiKit.luau`, `Loading.client.luau` | Titles moved from Antique to Garamond. Primary buttons are lacquer with gilt rims instead of beige blocks. The loading plate is lacquer black. |
| Appearance (creation) | `CharacterCreation.luau`, `FighterAppearance.luau`, `ArmorSkin.luau`, `CharacterService.luau` (two `Appearance.Look` calls), `PauseMenu.luau` | Skin, hair, wraps and headband are the profile's own free looks, saved through `EquipCosmetic`. The server rebuilds the live character's attire, so the preview is the real character. Newcomers see it after the title, and anyone can reopen it from Respite. |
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
