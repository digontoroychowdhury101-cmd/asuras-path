# UI perf: static leads

Static, read-only UI cost audit of the 30 requested modules under `src/client/Controllers/` (all 30 files were present; none missing). All items below are **static leads** derived from source inspection — no Roblox Studio runtime profiling or frame-time measurements were run.

All per-frame controllers (`InterfaceController`, `SpellController -> SpellHud`, `ObjectiveController`, `WorldMapController`, `SakuraHud`, `CombatHud`) are stepped every render frame inside `RunService:BindToRenderStep("AsuraClient", Enum.RenderPriority.Camera.Value + 1, ...)` (`src/client/Bootstrap.client.luau:225-249`).

**Checklist coverage summary (across the 30 audited files):**
- Per-frame property writes without change-guards: **found** (Leads 1–5, 8–11, 13).
- `BillboardGui` / `SurfaceGui` counts: **found** (`BillboardGui` per enemy, per duo boss, per boss telegraph, lock-on, and objective marker — Leads 3, 10, 12, 13); **0 `SurfaceGui`s**.
- `ViewportFrame` re-renders and camera updates: **found** (Leads 6, 7).
- `UIGradient` / `UIStroke` churn (and `CanvasGroup` invalidation): **found** (Leads 1, 3, 4, 5, 6, 9, 10).
- `TextService:GetTextSize` / per-frame text layout: **0 `TextService:GetTextSize` calls**; per-frame `TextScaled = true` / `TextWrapped = true` text writes and `TextBounds` reads **found** (Leads 1, 4, 12).
- `AutomaticSize` + layout objects updated every frame: **none found** (`DialogueView`, `ArsenalPanel`, `PauseMenu`, and `InterfaceController`'s `TravelList` only mutate `AutomaticSize`/`UIListLayout` lists on event-driven renders).
- `ResetOnSpawn` GUIs rebuilt on respawn: **no `ScreenGui` omits `ResetOnSpawn = false`** (`AsuraHUD` and `JadeDialogue` both set `ResetOnSpawn = false`); 1 child `BillboardGui` (`WaypointMarker.luau:27`) omits `ResetOnSpawn = false` (Lead 13).
- Connections not cleaned up on window close: **found** (global `UserInputService` listeners left connected while closed in `ItemInspection` and `WorldMapController`, plus persistent `playerGui.DescendantAdded` in `InterfaceController` — Leads 7, 8, 12).

**Shared measurement workloads referenced below:**
- **S1**: Sanctuary spawn beside the forge, idle 60 s.
- **S3**: One encounter repeated three times, with a respawn between runs.

---

## 1. [static lead] Per-frame vitals, loadout, and 51-frame clipped deficit churn (`InterfaceController`, `VitalsTags`)

- **Tag:** static lead
- **Location:** `src/client/Controllers/InterfaceController.luau:214-222`, `src/client/Controllers/InterfaceController.luau:346-349`, `src/client/Controllers/InterfaceController.luau:1261-1309`, `src/client/Controllers/InterfaceController.luau:1352-1369`; `src/client/Controllers/VitalsTags.luau:51-68`
- **Estimated cost:** **~34 unconditional `GuiObject` property writes/frame in S1 idle** (~2,040 writes/s at 60 FPS), rising to **~42–50+ writes/frame in S3 combat**:
  - `UpdateVitals` (`1261-1281`) writes `HealthGauge.Fill.Size`, `Recoverable.Size`, `Recoverable.BackgroundColor3`, `Deficit.Size`, `StaminaGauge.Fill.Size`, `StaminaGauge.Fill.BackgroundColor3`, `QiText.Text`, `QiGauge.Fill.Size`, `HealthText.Text`, `WeaponName.Text` (10 writes), plus 5 writes in `setPosture` (`217-221`) and 8 writes in `VitalsTags.update` (`53-60`) — all without change-guards. Three fills carry `UIGradient` children (`170-174`).
  - `Deficit` (`343-349`, `ClipsDescendants = true`) contains **51 rotated (`Rotation = 35`) hatch `Frame`s** (`for x = 0, 404, 8`) whose parent `Size` is rewritten every frame (`1269`) even when `deficit == 0`.
  - Four `TextScaled = true` + `UITextSizeConstraint` labels (`HealthText`, `QiText`, `ElixirText`, `EssenceText`) are rewritten every frame with freshly allocated `string.format` / `VitalsTags.flask` (`string.rep`) strings (`1275, 1278, 1359, 1367`), alongside `LevelText` and `OffhandName` (`1364, 1368`).
  - `Update` polls 7+ `Player:GetAttribute(...)` values every frame (`1273-1274, 1357-1368`) and `UpdateLock` writes 2–10 properties/frame (`1287-1308`).
- **Measurement scenario:** **S1** (Sanctuary spawn beside the forge, idle 60 s — paid continuously at idle) and **S3** (lock-on, rally pulsing, and deathblow prompts during combat).
- **Fix sketch:** Store last-written scalar values on `InterfaceController` and `VitalsTags.View` and only write `Size`/`Text`/`Color`/`Visible` when inputs change beyond an epsilon; move infrequent attributes (`AsuraElixirs`, `AsuraElixirsMax`, `AsuraOffhand`, `AsuraEssence`, `AsuraUnbanked`, `AsuraLevel`, `AsuraMaxQi`) to `GetAttributeChangedSignal` callbacks; set `Deficit.Visible = deficit > 0` and replace the 51 rotated hatch `Frame`s with a single tiled `ImageLabel` hatch strip.

---

## 2. [static lead] Per-frame lobby minimap, route, compass, and hidden-petal churn (`SakuraHud`, `SakuraMinimap`, `MinimapRoute`)

- **Tag:** static lead
- **Location:** `src/client/Controllers/SakuraHud.luau:79-114`, `src/client/Controllers/SakuraMinimap.luau:19-20, 32-40, 104-158`, `src/client/Controllers/MinimapRoute.luau:15-16, 67-101`
- **Estimated cost:** **~145–190+ unconditional `GuiObject` property writes/frame in S1 idle** (Sanctuary is inside the lobby, so all four sub-layers execute at 60 Hz):
  - `SakuraMinimap.step` (`116-158`): writes 4 cardinal `letter.Position` values (`127-130`), scans `State.Entities` and `World.Altars` and writes `Visible`/`Position`/`BackgroundTransparency`/`BackgroundColor3` across all **24 pooled `Dots`** (each carrying `UICorner` + `UIStroke`) and **8 pooled `Altars`** (each carrying `UIStroke`), plus `Region.Text` (`157`) = **~37–60 writes/frame**.
  - `MinimapRoute.step` (`67-101`): projects every route point and writes `Position`, `Size`, `Rotation`, `Visible` on drawn segments (`79-82`), `Text`, `TextColor3`, `Position`, `TextTransparency`, `Visible` on drawn nodes (`91-94`), and `Visible = false` across all remaining slots of the **10-segment + 6-node pools** (`99-100`) = **16–35+ writes/frame**.
  - `SakuraHud.Update` petals (`102-113`): writes 5 properties (`Visible`, `BackgroundTransparency`, `Position`, `Rotation`, `Size`) on all **6 petals = 30 writes/frame**, including petals with `index > shown` whose `Visible` was just set to `false`! Also unconditionally writes `Compass.Root.Visible`, `Minimap.Root.Visible`, and `Layer.Visible` (`81-83`).
  - `SakuraHud.Update:85` invokes `Compass.step` (`SakuraCompass.luau:107-135`) unconditionally every frame even with zero camera rotation (~60–75 writes/frame across 32 compass marks + heading `string.format`).
- **Measurement scenario:** **S1** (Sanctuary spawn beside the forge, idle 60 s — lobby radar, route projection, compass, and petals all run every frame while standing still).
- **Fix sketch:** Cache `lastHeading` and `lastOrigin` in `SakuraMinimap` and skip letter/route projection when camera yaw and player position moved less than a small threshold; track `prevDots`, `prevAltars`, `prevSegments`, and `prevNodes` so `Visible = false` only writes the newly unused delta `[used + 1, prevUsed]`; cache `AsuraRegion` via `GetAttributeChangedSignal`; in `SakuraHud.Update`, `continue` after `p.Gui.Visible = false` for hidden petals and guard `Compass.step` on heading/marker change.

---

## 3. [static lead] Per-enemy `BillboardGui` footprint, per-frame writes/`UIStroke` churn, table allocations, and hide-time rebuild (`EnemyBars`, `EnemyPlate`, `PlateLayout`, `CombatHud`)

- **Tag:** static lead
- **Location:** `src/client/Controllers/EnemyBars.luau:37-83`, `src/client/Controllers/EnemyPlate.luau:23-124`, `src/client/Controllers/PlateLayout.luau:21-63`, `src/client/Controllers/CombatHud.luau:84`
- **Estimated cost:**
  - **Instances per enemy:** **1 `AlwaysOnTop = true` `BillboardGui` + ~19 descendant GuiObjects/modifiers** per hostile within 60 studs (4 `UIStroke`s, 1 `UIGradient`, 2 `UICorner`s, 2 `Sakura.diamond` caps), plus **1 `CanvasGroup` icon** (`3–10` child frames via `MoveIcons.draw`) created/destroyed when telegraph class changes (`EnemyPlate.luau:100-101`). With 6 nearby enemies, that is **6 `BillboardGui`s and ~120–160 instances**.
  - **Per-frame writes:** **13–18 unconditional writes per enemy per frame** (`EnemyBars.luau:53-62`: 6 writes; `EnemyPlate.telegraph:95, 113-123`: 2–7 writes including **`RingStroke.Color` and `RingStroke.Thickness` `UIStroke` churn** during telegraphs; `EnemyPlate.mode:70-74`: 5 writes) = **78–108 writes/frame** for 6 enemies. Bar fills and telegraphs are written even for enemies whose `PlateLayout` mode resolves to `"Hidden"`.
  - **Per-frame allocations:** `seen` and `candidates` (`EnemyBars.luau:43-44`), plus `PlateLayout.arrange` (`22-62`) calls `table.clone(candidates)`, allocates a `table.sort` comparator closure, `result`, `placed`, and 2 tables (`{ X, Y }`, `{ Mode, Lift }`) per visible enemy every frame with an `O(N^2)` overlap loop.
  - **Respawn/hide teardown:** `CombatHud.luau:84` calls `EnemyBars.destroy(self.Bars)` whenever `Combat` visibility is false (death screen, dialogue), destroying every `BillboardGui` and rebuilding all ~20 instances per enemy upon return.
- **Measurement scenario:** **S3** (one encounter repeated three times, with a respawn between runs — directly exercises active enemy plates, telegraph `UIStroke` churn, and full destroy/rebuild across every death/respawn).
- **Fix sketch:** Pool `EnemyPlate` `BillboardGui`s and disable them (`Gui.Enabled = false`) instead of calling `EnemyBars.destroy` on death/dialogue; run `PlateLayout.arrange` before updating bars and skip bar/trail/posture writes when `mode == "Hidden"`; cache last HP ratio, trail, posture, mode, lift, and telegraph ring/stroke state per plate; reuse `seen`/`candidates`/`placed` tables across frames.

---

## 4. [static lead] Per-frame spell HUD churn: 48 radial tick writes, `TextScaled` formatting, and `CanvasGroup` transparency writes (`SpellHud`)

- **Tag:** static lead
- **Location:** `src/client/Controllers/SpellHud.luau:16, 30-44, 61, 113, 123-161` (invoked every frame by `src/client/Controllers/SpellController.luau:92`)
- **Estimated cost:** **~67 unconditional `GuiObject` property writes/frame** in both S1 idle and S3 combat, plus **3 persistent `CanvasGroup` render targets** (`Icons.draw` on lines 61 and 113):
  - `Root.AnchorPoint` and `Root.Position` are written every frame (`128/130`), and on touch `Layout.touch(...)` allocates ~12 rect tables every frame (`127`).
  - `caption()` is called 3 times/frame (`140, 142` -> `32-34`), writing `badgeFrame.Visible`, `key.Text`, and `badgeFrame.Size` (9 writes/frame) even when device/bindings did not change.
  - For each of 2 spell slots (`141-160`): writes `c.Icon.GroupTransparency` (on a `CanvasGroup`!), `c.Shade.BackgroundTransparency`, `c.Name.Text` (`string.format` every frame on a `TextScaled = true, TextWrapped = true` label!), `c.Timer.Text`, AND iterates `TICKS = 24` segments writing `f.Visible = n <= lit` (`157-159`) = **48 tick writes + 8 card writes = 56 writes/frame** even when off cooldown and Qi is unchanged.
- **Measurement scenario:** **S1** (Sanctuary spawn beside the forge, idle 60 s — full 67 writes/frame paid while idle) and **S3** (active cooldown countdowns).
- **Fix sketch:** Move `AnchorPoint`/`Position` and `caption()` updates behind `touch`/`keys` change checks; cache per-card `slotId`, `ready`, `remainingTenth`, `litCount`, and `nameText` so `GroupTransparency`, `Shade`, `Name.Text`, `Timer.Text`, and the 24-segment loop only execute when those cached values actually change.

---

## 5. [static lead] Eight persistent `CanvasGroup` move icons written every frame + hidden-state `Visible` flip-flop (`ActionBar`, `CombatHud`)

- **Tag:** static lead
- **Location:** `src/client/Controllers/ActionBar.luau:55-56, 96-121`; `src/client/Controllers/CombatHud.luau:70-71`
- **Estimated cost:** **8 persistent `CanvasGroup` offscreen render targets** (`MoveIcons.draw` per slot, lines 55–56) + **9 unconditional property writes/frame** (`view.Root.Visible` at `98`, `Heal.Icon.GroupTransparency` at `115`, and 7 other `slot.Icon.GroupTransparency` writes at `119`) + 1 `active` table allocation (`108`) + `GetAttribute("AsuraElixirs")` (`114`) every frame in S1 and S3. Whenever the combat HUD is hidden (death screen, dialogue, prologue), `ActionBar.update:98` sets `Root.Visible = true` and `CombatHud.Update:71` immediately resets `Root.Visible = false`, causing a **2-write `Visible` flip-flop every frame**.
- **Measurement scenario:** **S1** (Sanctuary spawn beside the forge, idle 60 s) and **S3** (death/respawn cycles trigger the hidden-state flip-flop).
- **Fix sketch:** Pass `hidden` into `ActionBar.update`, guard `Root.Visible` with a change check, and return early when hidden; cache `lastFlaskEmpty` and `lastWinded` so `slot.Icon.GroupTransparency` only writes on state transitions; replace the per-frame `active` table with inline booleans.

---

## 6. [static lead] Full-window `CanvasGroup` shells (`1440×820` / `1040×660`) and `UIScale` open/close tween cascading per-frame `AbsoluteSize` relayouts (`UiWindow`, `ArsenalPanel`)

- **Tag:** static lead
- **Location:** `src/client/Controllers/UiWindow.luau:57-71, 95-113, 124-168`; `src/client/Controllers/ArsenalPanel.luau:92, 108, 122-127`
- **Estimated cost:**
  - **Offscreen GPU render targets:** Every modal window (`ArsenalPanel` up to `1440×820`, `WorldMap` up to `1040×660`, `PauseMenu` up to `468×668`) wraps its entire `Body` (plus 20 `HudKit.inlay` corner `Frame`s and a `UIGradient`) inside a `CanvasGroup` (`UiWindow.luau:57`). While open, any animated child (`WorldMap` per-frame arrow/canvas updates, `Arsenal` `ViewportFrame` draw/orbit animations, button hover tweens) invalidates and re-composites up to ~1.18M offscreen pixels.
  - **Cascading relayout per animation frame:** `Window.open` (`135`) and `Window.close` (`153`) tween `w.Scale.Scale` (`UIScale` on `holder`), which mutates `AbsoluteSize` every frame for 10–12 frames. That fires `UiWindow`'s `layout()` (`111`, 11 property writes/frame), `ArsenalPanel`'s `layout()` (`122`), `ArsenalEquipment`'s `layout()`, **`ItemInspection.FrameShot(false)` (`ItemInspection.luau:347`, full `ViewportModel` recalibration + `Camera` update every frame)**, and `WorldMapController:Fit()` (`WorldMapController.luau:220`).
  - `ArsenalPanel.luau:125-127` defers `equipment.Stage:Clear()` until `Visible == false` (after the 0.16 s close fade), keeping the 3D `ViewportFrame` active inside the fading `CanvasGroup`; `UiWindow.open`/`close` also create 5–6 `Tween`s without cancelling/destroying prior tweens.
- **Measurement scenario:** **S1** (Sanctuary spawn beside the forge — toggle Arsenal / Respite / WorldMap open and closed from idle to isolate open/close `AbsoluteSize` cascade and `CanvasGroup` GPU cost).
- **Fix sketch:** Remove `UIScale` from `Window.open`/`close` (or gate `AbsoluteSize` layout listeners while opening/closing); clear `equipment.Stage` immediately inside `Panel.close`; store active window tweens to cancel/destroy on rapid toggle; consider keeping modal shells as regular `Frame`s at rest (`GroupTransparency == 0`) or limiting `CanvasGroup` use when a `ViewportFrame` is nested inside.

---

## 7. [static lead] `ViewportFrame` re-render churn, 16–19-part plinths + duplicate proxy models, rebuild per armor click, and always-on global `InputChanged` listeners (`ItemInspection`, `InspectionStage`, `ArmorView`)

- **Tag:** static lead
- **Location:** `src/client/Controllers/ItemInspection.luau:68-80, 94-120, 158-165, 279-286, 334-347`; `src/client/Controllers/InspectionStage.luau:34-62, 93-143`; `src/client/Controllers/ArmorView.luau:12-33, 41`
- **Estimated cost:**
  - **Always-on input listener in S1 & S3:** `ItemInspection.new` connects `UserInputService.InputChanged` and `InputEnded` (`334-346`) to `self.Life` and never disconnects them on `Clear()` or Arsenal close. Because `ArsenalPanel` builds its `ItemInspection` at client startup, a Luau callback fires on **every mouse movement pixel** for the entire session.
  - **Per-selection instance burst:** `InspectionStage.build` (`128-143`) clones the item model, clones the character's `Head` and welded `AsuraAttire` (`dressHead`, `34-62`), and creates **19 unmerged `Part`s** for `armorPlinth` (`93-110`: 3 cylinders + 16 ball pins) or **16 unmerged `Part`s** for `weaponRest` (`112-126`). `ItemInspection.addShot` (`68-80`) then creates **4–5 separate proxy `Model`s duplicating every `BasePart`** and 4–5 `ViewportModel` objects per selection.
  - **Rebuild per click in Gao's forge:** `ArmorView.showcase` (`12-33, 41`) constructs a brand-new `ItemInspection` (`ViewportFrame`, `WorldModel`, 2 `Camera`s, plinth, proxies, and 5 `Trove` connections) on **every single armor selection / reinforce / equip click**, because `DialogueView.clear` destroys `v.List` children before each re-render.
  - **Consecutive `ViewportFrame` 3D re-renders:** `moveModel` (`158-165`) runs `model:PivotTo(value)` every frame for 0.34–0.42 s while `Select(1)` (`113, 212`) simultaneously tweens `Camera.CFrame` + `FieldOfView` for 0.64–0.72 s; drag orbit (`342`) calls `FrameShot(false)` (`Calibrate()` + `GetMinimumFitCFrame()` + `Camera` write) on every raw `InputChanged` event.
- **Measurement scenario:** **S1** (Sanctuary spawn beside the forge — measures always-on `InputChanged` callback churn during mouse look at idle, plus inspecting weapons in Arsenal or armor at Gao's forge beside spawn).
- **Fix sketch:** Connect `UserInputService.InputChanged`/`InputEnded` only while `self.Drag ~= nil` and disconnect on `InputEnded`/`Clear()`; coalesce drag orbit camera updates to once per `RenderStepped`; compute shot bounds analytically from `Stage.bounds` instead of allocating 4–5 proxy `Model`s and duplicate `Part`s; cache plinth/rest geometry and reuse one persistent `ItemInspection` instance across `ArmorView.render` calls instead of destroying it on each click.

---

## 8. [static lead] 9,216-Frame fallback raster grid, 3 ms/frame background rasterization when closed, per-frame `Fit()` while open, and always-on global `InputChanged` listener (`WorldMapController`)

- **Tag:** static lead
- **Location:** `src/client/Controllers/WorldMapController.luau:36-37, 103-107, 186-206, 226-246, 302-349, 436, 458-469`
- **Estimated cost:**
  - **Fallback instance explosion:** If `AssetService:CreateEditableImage` fails (`103-107`) or `WritePixelsBuffer` fails (`307-311`), `stepRaster` (`328-346`) builds **`96 × 96 = 9,216` permanent `Frame` instances** (`Cell`, 450/frame over ~21 frames) under `self.Canvas` (also firing `InterfaceController`'s `playerGui.DescendantAdded` 9,216 times).
  - **Background raster CPU/allocations:** Outside the lobby, `Update:436` runs `stepRaster` even while the map is closed with **`BUDGET_CLOSED = 3 ms/frame`**, allocating a fresh `buffer` every frame in `flush` (`305`) until all `RES` rows complete.
  - **Per-frame writes while open:** `Update` (`458-469`) allocates `self.Last`, calls `self:Fit()` every frame (`226-246`: writes `Canvas.Position`, `Canvas.Size`, `Legend.Visible`, and `label.Gui.Visible` for every altar/landmark/POI label), and writes `Arrow.Position`, `Arrow.Rotation`, `Pin.Visible`, `Pin.Position` every frame inside `UiWindow`'s `1040×660` `CanvasGroup`.
  - **Always-on input listener:** `UserInputService.InputChanged` and `InputEnded` (`186-206`) stay connected for the entire session (even in lobby S1 and combat S3) instead of only while open.
- **Measurement scenario:** **S1** (persistent `InputChanged` overhead in lobby) and **S3** (overworld/encounter transition triggering background `stepRaster` and open-map pan/zoom inside `CanvasGroup`).
- **Fix sketch:** Connect `UserInputService.InputChanged`/`InputEnded` in `Open()` and disconnect in `Close()`; mark the map view dirty only on pan/zoom/resize/follow so `Fit()` does not run every frame while open, and change-guard `Arrow`/`Pin` writes; reuse a preallocated stripe buffer in `flush`; defer the fallback grid until `Open()` and use a coarser fallback grid (e.g., `48×48`).

---

## 9. [static lead] Per-frame property writes inside an active `CanvasGroup` + untracked fade tweens (`TargetPlate`)

- **Tag:** static lead
- **Location:** `src/client/Controllers/TargetPlate.luau:21-42, 57-66, 68-87`
- **Estimated cost:** `Root` is a `520×52` `CanvasGroup` containing 2 `UIGradient`s and a `UIStroke` (`21-42`). While any non-boss foe is locked or was traded with in the last 8 s, `Target.update` (`68-87`) performs **6 unconditional property writes/frame** (`Fill.Size`, `Trail.Size`, `Name.Text`, `Numbers.Text` via `string.format`, `Posture.Size`, `Posture.BackgroundColor3`), invalidating and re-rasterizing the `CanvasGroup` offscreen texture every frame even when HP/posture are static. `show()` (`57-66`) spawns a new `Tween` without cancelling/destroying an in-flight fade tween.
- **Measurement scenario:** **S3** (one encounter repeated three times, with a respawn between runs — active throughout every combat exchange and fading across death/respawn).
- **Fix sketch:** Cache `lastRatio`, `lastTrailing`, `lastHPText`, `lastName`, `lastPosture`, and `lastPostureColor` on `TargetPlate.View` to skip no-op writes; track and cancel/destroy the previous fade `Tween` in `show()`.

---

## 10. [static lead] Boss HUD per-frame `GetChildren()` + regex, per-member `BillboardGui`, `UIStroke` churn, and recursive `PlayerGui` lookup (`DuoBars`, `BossHud`)

- **Tag:** static lead
- **Location:** `src/client/Controllers/DuoBars.luau:35-40, 85-113`; `src/client/Controllers/BossHud.luau:19-43`; `src/client/Controllers/InterfaceController.luau:1331-1334`
- **Estimated cost:**
  - `DuoBars`: **1 `AlwaysOnTop = true` `BillboardGui` (`DuoTag`) per duo member** (`85-91`), plus **10 unconditional writes per member per frame** (`93-113`: `Name.Text` with string concat, `Fill.Size`, `Recover.Size`, `Posture.Size`, `Posture.BackgroundColor3`, `Status.Text`, **`Stroke.Transparency` and `Stroke.Thickness` (`UIStroke` churn every frame at `109`)**, `Root.BackgroundTransparency`, `Tag.Enabled`) = **20 writes/frame** for a 2-boss encounter. Additionally, `Duo.below` (`36`) calls `gui.Parent:FindFirstChild("DuoHint", true)` (full recursive scan of `PlayerGui`).
  - `BossHud.values` (`19-43`): every frame during a single-bar boss fight, calls `frame:FindFirstChild("Health")` (`36`), allocates a child array via `track:GetChildren()` (`37`), executes `string.match(child.Name, "^Segment(%d+)$")` on every child (`38`), and unconditionally writes `child.BackgroundTransparency` (`39`), followed by 7 unconditional writes in `InterfaceController:1332-1334`.
- **Measurement scenario:** **S3** (one encounter repeated three times, with a respawn between runs — specifically boss/duo encounters).
- **Fix sketch:** Cache phase segment `Frame` references in `BossHud.decorate` and update their transparency only when `phase` changes; in `DuoBars`, set `row.Name.Text` once when the member resolves and change-guard `Stroke`, `Status`, `Fill`, `Recover`, `Posture`, and `Tag.Enabled`; pass or cache `DuoHint` instead of calling `FindFirstChild("DuoHint", true)`.

---

## 11. [static lead] Per-frame multi-caller `Flags`/`Layers` table allocations and unguarded `Visible` writes (`HudVisibility`)

- **Tag:** static lead
- **Location:** `src/client/Controllers/HudVisibility.luau:23-71` (called per frame from `CombatHud:66`, `SakuraHud:80`, `ObjectiveController:147`, `InterfaceController:1286, 1328, 1352`, `WorldMapController:431`, `SpellController:94`)
- **Estimated cost:** `Visibility.of(ui)` runs **6–8 times per render frame**, allocating **2 new tables per call (`Flags` at `39` + `Layers` at `26`) = 12–16 table allocations/frame** (~720–960 tables/s at 60 FPS), and `Visibility.apply` (`67-69`) writes `object.Visible` for every registered `GuiObject` every frame without checking if `object.Visible` changed.
- **Measurement scenario:** **S1** (Sanctuary spawn beside the forge, idle 60 s — continuous per-frame GC churn at idle).
- **Fix sketch:** Compute `layers` once per frame in `Visibility.apply(ui)` into a reused `ui.Layers` table (or recompute only when a visibility flag changes), have controllers read `ui.Layers`, and guard `if object.Visible ~= want then object.Visible = want end`.

---

## 12. [static lead] Permanent `playerGui.DescendantAdded` listener, unpooled boss telegraph `BillboardGui`s, dead `LockOn` children, and per-frame toast `TextBounds` reads (`InterfaceController`)

- **Tag:** static lead
- **Location:** `src/client/Controllers/InterfaceController.luau:457-495, 697-701, 982-983, 1005-1034, 1295-1296`
- **Estimated cost:**
  - `playerGui.DescendantAdded` (`697-701`) remains connected for the entire client session even after `CombatCallout` is found (`693`), firing a Luau callback for every GUI instance created anywhere under `PlayerGui` (every enemy plate's ~20 instances, every dialogue/Arsenal/Travel rebuild, every telegraph, and up to 9,216 WorldMap fallback cells).
  - `Controller.Telegraph` (`1005-1034`) constructs and destroys a new `AlwaysOnTop = true` `BillboardGui` + `TextLabel` + `Tween` on every boss telegraph cue.
  - `buildLockBillboard` (`457-495`) creates unused `LockPosture` (4 `Frame`s) and `LockHealth` (2 `Frame`s) children that are hidden every locked frame (`1295-1296`).
  - `YieldToast` (`982-983`) reads `callout.TextBounds.Y` and `toast.TextBounds.Y` every frame while a toast is visible.
- **Measurement scenario:** **S3** (one encounter repeated three times, with a respawn between runs — enemy plate rebuilds, lock-on, toasts, and boss telegraphs recur across runs).
- **Fix sketch:** Disconnect `playerGui.DescendantAdded` once `self.Callout` is bound (or inject `Callouts.Text` from `CombatHud`); reuse/pool a boss telegraph `BillboardGui`; remove the dead `LockPosture`/`LockHealth` children from `buildLockBillboard`; cache toast/callout `TextBounds.Y` when their `Text` or `AbsoluteSize` changes.

---

## 13. [static lead] 5 Hz attribute reparsing, recursive Workspace `PortalTrigger` scan when missing, unguarded `BillboardGui` writes, and omitted `ResetOnSpawn = false` (`ObjectiveController`, `WaypointMarker`)

- **Tag:** static lead
- **Location:** `src/client/Controllers/ObjectiveController.luau:23, 91-122, 146-174`; `src/client/Controllers/WaypointMarker.luau:27, 51-73`
- **Estimated cost:**
  - Every frame: `ObjectiveController.Update:147-148` calls `Visibility.of(self.Ui)` and unconditionally writes `self.Panel.Visible`.
  - At 5 Hz (`REFRESH = 0.2`, even in S1 idle): `Facts()` (`91-122`) parses 4–5 comma-separated attribute strings and allocates ~7 tables; `WaypointMarker:Locate` (`53`) executes **`Workspace:FindFirstChild("PortalTrigger", true)`** (a full recursive Workspace descendant search at 5 Hz!) whenever `self.Portal` is nil or streamed out; `Marker:Point` (`69-71`) and `ObjectiveController:173` unconditionally write `Anchor.WorldPosition`, `Marker.Text.Text` (`string.format`), `Marker.Gui.Enabled`, and `Distance.Text`.
  - `WaypointMarker.luau:27` creates 1 persistent `AlwaysOnTop = true` `BillboardGui` (`ObjectiveMarker`) and **omits `ResetOnSpawn = false`** (leaving `ResetOnSpawn` at its default `true`; currently low-impact only because its parent `AsuraHUD` sets `ResetOnSpawn = false`, unlike `EnemyPlate`, `DuoBars`, and `InterfaceController`).
- **Measurement scenario:** **S1** (Sanctuary spawn beside the forge, idle 60 s — 5 Hz polling runs continuously while idle) and **S3** (respawn between runs checks `ObjectiveMarker` survival and portal lookup).
- **Fix sketch:** Add `ResetOnSpawn = false` to `ObjectiveMarker`; mark objective facts dirty via `GetAttributeChangedSignal` instead of reparsing 5 strings at 5 Hz; resolve `PortalTrigger` via a `CollectionService` tag or `DescendantAdded` (with miss backoff) instead of recursive `FindFirstChild(..., true)`; change-guard `Anchor.WorldPosition`, `Text.Text`, `Gui.Enabled`, and `Distance.Text`.

---

## Files with no findings

- `src/client/Controllers/CombatHudStyle.luau` — pure frozen palette table.
- `src/client/Controllers/HudKit.luau` — shared instance/scaling helpers; all `bindScale` callers disconnect on `Destroying` or `Destroy`.
- `src/client/Controllers/HudLayout.luau` — pure layout geometry math; no engine instances or loops.
- `src/client/Controllers/UiKit.luau` — event-driven button skinning and cleanup helper (`UiKit.clean`); no per-frame loops or leaked connections.
- `src/client/Controllers/DialogueView.luau` — event-driven conversation/codex view; `ScreenGui` sets `ResetOnSpawn = false`; `View.clear` disconnects `Links` and destroys list children on close.
- `src/client/Controllers/CodexView.luau` — pure discovery summary/formatter and event-driven render helper.
- `src/client/Controllers/PauseMenu.luau` — event-driven menu; binds/unbinds `AsuraRespiteBack` on open/close and cleans `Bin` in `Destroy` (inherits `UiWindow`'s `CanvasGroup`/`UIScale` shell cost tracked in Lead 6).
