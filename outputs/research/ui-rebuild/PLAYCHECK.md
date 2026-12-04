# UI rebuild: Play checks

The single-client and two-player results are recorded separately, as the project rules require.

## 4 December 2026, Development v309

**Build in Studio.** Every client script from c668bd5 matched HEAD, checked by source hash:
- InterfaceController, DuoBars, CharacterCreation, InputController, LedgerPanel, HearthScene and the client Bootstrap;
- the shared InputMap and HearthScene modules.

**Fix made before the run.** `ReplicatedStorage.AsurasPath.Shared.ArenaFaces` was missing, because the boss session's partial sync (42b3810) did not include it. `BossArenas` requires it, so the Play server failed to boot (`AsuraReady` stayed false). I added it from HEAD (hash 383216067). No other shared module was missing against `default.project.json`.

**Not in Studio.** The orchestrator's later commit 9b44452 (loading follow-up) is not synced. Bootstrap.server and OverworldService were left as they were.

### Single client

| Check | Result | Evidence |
| --- | --- | --- |
| Server boot | Pass. Ready in 1.71 s. No script errors in the console. | Boot line `[Asura] Boot 1.71s to ready` |
| Title | Pass. The loading plate dissolves into the live field. The mesh torii, pampas and drifting leaves render. The name and "Begin Journey · Settings" fade in. | `captures/title_playcheck_2026-12-04.mp4` (about 14 s), `captures/title_playcheck_2026-12-04.jpg` |
| Settings from the title | Pass for rendering: lacquer panel, gilt corners, Camera and Accessibility rows. See note 1. | Screenshot in session |
| Begin Journey with Up then Return | Pass. The title gives way to the appearance screen. | |
| Creation corner scrim and hint | Pass. The bottom-right shade sits behind "Enter the Path", and the hint "Change it later from the Respite menu." reads clearly over the bright floor. | `captures/creation_scrim_playcheck_2026-12-04.jpg` |
| Return confirms creation | Pass. The prologue card follows: "The celestial pillars shattered. The Abyss awoke." | |
| Combat HUD | Pass. The cinnabar health trough reads 100 / 100, with the posture hairline, stamina and Qi split, flask gourd, level, 500 essence, key row, compass, minimap, objective card and the Arts and Arsenal seals. | `captures/hud_playcheck_2026-12-04.jpg` |
| Ledger reading panel | Not run in Play. It needs the Grave Robber camp. `tools/test_ledger_panel.luau` covers it (29 checks). | |
| Twins tag after streaming, BossPaid banner, party prompt pad | Not run in Play. These need a Twins fight, a boss kill with a payout, or a gamepad. Lune suites cover them: `test_ui_rebuild`, `test_boss_paid_banner`, `test_party_rules`, `test_input_map`. | |

Notes:
1. Studio's synthetic mouse clicks did not reach the Settings footer's Back button, and the synthetic Escape did not close the panel. I hid the panel from a client script so the title loop could resume, which proves the title waits on `window.Visible` as its code says. Whether Back works for a real player was not proved in this run. Check it by hand next session.
2. On the creation screen, the queue hair and the face wrap render as dark noisy blocks. That is character art, not UI. It is noted here for the art loop.
3. Place data asks for asset 203785492 with the wrong content type, three times at boot. It is not in `src/` and predates this work.

### Two players (StudioTestService, 2 local clients)

The harness was `tools/qa/UiMultiClient.server.luau` and `.client.luau`. It was injected in memory, removed before the save, and never saved. **14 of 14 checks passed, 0 failed.**

| Check | Client -1 | Client -2 |
| --- | --- | --- |
| Both players joined, both characters spawned, both clients booted | Pass | Pass |
| Both clients reported within 60 s | Pass | Pass |
| `ReplicatedFirst.AsurasTitle.TitleKit` has its 5 MeshParts | Pass | Pass |
| Title ran (loading, AsuraTitle and AsuraTitleScene all seen) | Pass | Pass |
| Forged HUD present (AsuraHUD > Vitals > HealthValue) | Pass | Pass |
| HUD health matches its own fighter (100 / 100 against the server's 100 / 100) | Pass | Pass |
| Own character's attire and looks match the server (23 pieces; Tan, Crop, White wrap, no accessory) | Pass | Pass |
| The other player's character matches the server | Pass | Pass |
| No other player's private GUI visible | Pass (no leaks) | Pass (no leaks) |

Info:
- Both players had the same health (100), so the own-versus-other health check cannot tell them apart in this run.
- At report time both clients were still on the title, with the loading plate and title GUI present. Neither client pressed Begin Journey, and no `AsuraCreation` GUI was open.

Saved to Roblox as Development v309, with `ServerStorage.StylAnimator` absent. Never published.
