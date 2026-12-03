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
| Loading and title | `src/loading/Loading.client.luau`, `src/loading/TitleScene.luau`, `src/loading/TitleMotion.luau` (mapped into `ReplicatedFirst.AsurasTitle`), `TitleScreen.luau` | The loading screen builds the 3D field at once and fades its veil over it. The title adopts that live field, so there is no cut between them. The field is a twilight pampas sea of painted cards, a stone torii, a pagoda ridge and three layers of prism peaks under a CC0 Poly Haven sunset sky (`assets/CREDITS.md`). Camera drift, breathing and mouse parallax run every frame, and a travelling gust moves the grass. `TitleScene.refresh` holds the dusk look after the server's Lighting arrives. Menu: "Begin Journey" and "Settings". |

## Art sources

- Sky: Qwantani Sunset (Pure Sky), Poly Haven, CC0. Cut into six faces by `tools/hdri_to_roblox_sky.py` with its sun turned to match Lighting's.
- Pampas: five original cards painted by `tools/gen_pampas_cards.py` (PIL). The sources sit in the git-ignored `assets/source/title_pampas/`.
- Tooling survey: `TOOLING_RESEARCH.md`.

## Icon inspiration sheets

`output/imagegen/icons/`: weapons, armour and headgear, talismans and consumables, HUD emblems. Prompts are in `PROMPTS.md`. These are inspiration only and are not uploaded or wired into the game.

## Verification

- Lune: `tools/test_ui_rebuild.luau` (new), `tools/test_title_scene.luau` (new) and the existing HUD, Arsenal, opening and device suites.
- `verify_all`: see the commit.
- Studio Play captures and the single-client and two-player results are recorded in `PLAYCHECK.md` once run.
