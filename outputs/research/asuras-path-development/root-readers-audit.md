# Audit: Nilling `entity.Root` and `entity.Humanoid` on `ChildRemoved` in `WorldStateController`

**Short answer:** Yes — setting `entity.Root` and `entity.Humanoid` to `nil` in a `model.ChildRemoved` handler inside `WorldStateController:Track` is **safe now**.

- **UNSAFE reads:** `0`
- **INDIRECT reads without a prior nil guard:** `1` (`WeatherController.luau:264` -> `OverworldAmbience.Update`, which explicitly tolerates `nil`).
- **INDIRECT reads behind a nil guard:** `15` sites across `12` files (detailed below).
- **Shared-module reads (`src/shared`):** `0` (no `src/client` caller passes an `Entity`, `entity.Root`, or `entity.Humanoid` to any `src/shared` module; `SakuraHud.luau:90` and `WorldMapController.luau:488` pass nil-guarded `number?` coordinates to `WorldMap.isLobby`).

Because `Entity.Humanoid` and `Entity.Root` are already typed optional (`Humanoid?`, `BasePart?`) under `--!strict` (`src/client/Controllers/WorldStateController.luau:33-34`) to handle models tracked before their children replicate, every reader in `src/client` already checks for `nil` on every path.

---

## 1. UNSAFE Reads

**Count: 0.** No file in `src/client` (or `src/shared` called from `src/client`) indexes `entity.Root` or `entity.Humanoid` on a path where it can be `nil`.

### Cross-function non-nil assumption (worth noting, not UNSAFE)

Two sites in `CameraController.luau` index `entity.Root` without a local nil check because they iterate directly over `self:Candidates()`, which filters `and entity.Root` synchronously on the previous line (`CameraController.luau:200`) with no yields or Instance mutations in between:

- `src/client/Controllers/CameraController.luau:234-235` (`ToggleLock`, input-driven):
  ```lua
  local root = entity.Root :: BasePart
  local screen = self.Camera:WorldToViewportPoint(root.Position)
  ```
- `src/client/Controllers/CameraController.luau:261` (`SwitchTarget`, input-driven):
  ```lua
  local screen = self.Camera:WorldToViewportPoint((entity.Root :: BasePart).Position)
  ```

Because Luau is single-threaded and neither `Candidates()` nor `WorldToViewportPoint()` yields, `ChildRemoved` cannot fire between line 200 and lines 234–235 / 261. These cannot throw today, but adding a local `if not root then continue end` would remove the cross-function dependency.

---

## 2. INDIRECT Reads

### 2a. Unguarded INDIRECT reads (callee can receive `nil`)

1. **`src/client/Controllers/WeatherController.luau:264`** *(per-frame: `BindToRenderStep` via `Bootstrap.client.luau:236`)*
   - Line text:
     ```lua
     self.Ambience:Update(dt, at, self.Rates, self.Wind, own and own.Root)
     ```
   - Callee: `OverworldAmbience.Update` (`src/client/Controllers/OverworldAmbience.luau:134`) -> `aura` (`src/client/Controllers/OverworldAmbience.luau:118`).
   - Callee tolerates `nil`? **Yes.** Typed `root: BasePart?`; line 120 checks `if root and ...` and line 128 checks `root ~= nil` before reading or writing light properties.

### 2b. Guarded INDIRECT reads (caller checks for `nil` before passing)

1. **`src/client/Controllers/WorldStateController.luau:547`** *(input/prediction)*
   - Line text:
     ```lua
     startDash(self, root, Vector3.new(x or 0, 0, z or 0), distance, duration, duration)
     ```
   - Guard: line 516 (`if not own or not snapshot or not root or os.clock() < self.DashEnds then`).
   - Callee: `startDash` (`WorldStateController.luau:482`). Does **not** tolerate `nil` (indexes `root.CFrame` at :484, `root.Position` at :489).

2. **`src/client/Controllers/WorldStateController.luau:770, 778, 787, 795`** *(per-frame: `BindToRenderStep` via `Bootstrap.client.luau:232`)*
   - Line text:
     ```lua
     -- 770:
     startDash(self, root, direction, snapshot.DashDistance, snapshot.DashDuration, remaining)
     -- 778:
     stopDash(self, root)
     -- 787:
     stopDash(self, root)
     -- 795:
     drive = dashDrive(self, root)
     ```
   - Guard: line 723 (`if not own or not snapshot or not root then return end`).
   - Callees: `startDash` (:482), `stopDash` (:705), `dashDrive` (:457). None tolerate `nil` (`stopDash` indexes `root.Position` at :714; `dashDrive` calls `root:FindFirstChild` at :462).

3. **`src/client/Controllers/CameraController.luau:381`** *(per-frame: `BindToRenderStep` via `Bootstrap.client.luau:233`)*
   - Line text:
     ```lua
     followRoot(self, root)
     ```
   - Guard: line 377 (`if not own or not root then return end`).
   - Callee: `followRoot` (`CameraController.luau:128`). Does **not** tolerate `nil` (indexes `root.CFrame.LookVector` at :131).

4. **`src/client/Controllers/CameraController.luau:496, 499`** *(per-frame: `BindToRenderStep` via `Bootstrap.client.luau:233`)*
   - Line text:
     ```lua
     -- 496:
     table.insert(bodies, { Model = entity.Model, Root = body, Locked = entity.Id == self.Locked })
     -- 499:
     Clearance.step(bodies, position + shake, root.Position)
     ```
   - Guard: line 495 (`if body and entity ~= own and self.State:IsHostile(entity) and self.State:IsAlive(entity) then`).
   - Callee: `CameraClearance.step` (`src/client/Controllers/CameraClearance.luau:37`). Does **not** tolerate `nil` (indexes `body.Root.Position` at `CameraClearance.luau:41`).

5. **`src/client/Controllers/BlazingSunShow.luau:42, 74, 78`** *(cue/delayed timer)*
   - Line text:
     ```lua
     -- 42:
     local a = Kit.attach(trove, r, Vector3.new((math.random() - 0.5) * 6, 1 + math.random() * 3, -1 - math.random() * 2), "Twinkle")
     -- 74:
     cast.Bag.Key = Stage.key(cast.Trove, base, rgb(255, 120, 50), 2.5)
     -- 78:
     local chest = Sun.chest(tension, r)
     ```
   - Guards: lines 39 (`if not r then return end`), 72 (`if not base then return end`), 77 (`if not r then return end`), backed by `root(cast)` at lines 32–35 (`if r and r.Parent then r else nil`).
   - Callees: `SkillKit.attach` (`SkillKit.luau:147`), `VoidStage.key` (`VoidStage.luau:136`), `SunForms.chest` (`SunForms.luau:21`). All route to `Kit.attach`, which only sets `a.Parent = parent` (does not throw on `nil`, leaves the `Attachment` unparented).

6. **`src/client/Controllers/CelestialForms.luau:115`** *(delayed timer from `SupernovaShow`)*
   - Line text:
     ```lua
     local anchor = Kit.attach(cast.Trove, root, Vector3.zero, "SupernovaLift")
     ```
   - Guard: line 112 (`if not cast.Own or not root then return end`).
   - Callee: `SkillKit.attach` (`SkillKit.luau:147`). Does not throw on `nil` (assigns `a.Parent = parent`).

7. **`src/client/Controllers/CombatCallouts.luau:65-66`** *(combat event)*
   - Line text:
     ```lua
     Name = "DamageNumber", Adornee = root, Size = UDim2.fromOffset(120, 40), StudsOffsetWorldSpace = start,
     ```
   - Guard: line 61 (`if not root or view.Live >= MAX_POPUPS then return end`).
   - Callee: `HudKit.make` (`src/client/Controllers/HudKit.luau:31`). Tolerates `nil` (table literal omits `nil` keys; `BillboardGui.Adornee` accepts `nil`).

8. **`src/client/Controllers/DuoBars.luau:101`** *(per-frame: `InterfaceController:UpdateBoss` -> `InterfaceController:Update` -> `BindToRenderStep` via `Bootstrap.client.luau:237`)*
   - Line text:
     ```lua
     local billboard = Kit.make("BillboardGui", view.Gui, { Name = "DuoTag", Adornee = entity.Root, Size = UDim2.fromOffset(180, 26),
     ```
   - Guard: line 117 (`if not row.Tag and entity.Root then row.Tag = tag(view, row, entity) end`).
   - Callee: `HudKit.make` (`HudKit.luau:31`). Tolerates `nil`.

9. **`src/client/Controllers/EnemyPlate.luau:29`** *(per-frame: `EnemyBars.step` -> `CombatHud:Update` -> `BindToRenderStep` via `Bootstrap.client.luau:244`)*
   - Line text:
     ```lua
     AlwaysOnTop = true, LightInfluence = 0, MaxDistance = range * 1.5, ResetOnSpawn = false, Adornee = entity.Root,
     ```
   - Guard: `EnemyBars.luau:49` checks `entity.Root` before calling `Plate.build` at line 53.
   - Callee: `HudKit.make` (`HudKit.luau:31`). Tolerates `nil`.

10. **`src/client/Controllers/EnemyDissolve.luau:85`** *(per-frame: `GameFeelController:Update` -> `BindToRenderStep` via `Bootstrap.client.luau:234`)*
    - Line text:
      ```lua
      if not authored then emitAsh(root) end
      ```
    - Guard: line 80 (`if entity.Kind == "Enemy" and root and not self.Playing[model] ...`).
    - Callee: `emitAsh` (`EnemyDissolve.luau:39`). Assigns `e.Parent = root` (:46) and calls `e:Emit(26)` (:47); does not index `root`, so does not throw on `nil` (orphans emitter).

11. **`src/client/Controllers/FighterAnimations.luau:718`** *(per-frame: `GameFeelController:Update` -> `BindToRenderStep` via `Bootstrap.client.luau:234`; `ActorPose:Apply` runs on `PreSimulation` via `Bootstrap.client.luau:217-220`)*
    - Line text:
      ```lua
      actor.Pose = ActorPose.attach(actor.Model, actor.Root, own ~= nil and own.Model == actor.Model)
      ```
    - Guard: `actor.Root` is copied from `entity.Root` at lines 645 and 663 only after `eligible(entity)` (`FighterAnimations.luau:443`, called at :634) verifies `entity.Root ~= nil`. If `entity.Root` becomes `nil` later, `eligible(entity)` returns `false`, `seen[model]` stays `nil`, and lines 680–684 call `release(actor)` (destroying `actor.Pose`) and remove `self.Actors[model]` before `AssignPoses()` runs on line 686. If `ChildRemoved` fires between `BindToRenderStep` and `PreSimulation`, `actor.Pose.Root` still holds the copied `BasePart` reference (non-nil) until the next `BindToRenderStep` releases it.
    - Callee: `ActorPose.attach` (`src/client/Controllers/ActorPose.luau:94`) -> `ActorPose:Apply` (`ActorPose.luau:312`). Does **not** tolerate `nil` (`ActorPose:Apply` indexes `self.Root.CFrame` at :312).

12. **`src/client/Controllers/SanguineController.luau:53`** *(per-frame: `BindToRenderStep` via `Bootstrap.client.luau:235`, wrapped in `pcall`)*
    - Line text:
      ```lua
      if move then Combat.slash(self.Context, root, move) end
      ```
    - Guard: line 46 (`if not snap or not root or not self:Near(root.Position) then self.Last[id] = nil; continue end`).
    - Callee: `SanguineCombat.slash` (`src/client/Controllers/SanguineCombat.luau:7`). Does **not** tolerate `nil` (indexes `root.CFrame` at :13).

13. **`src/client/Controllers/SkillAudio.luau:46`** *(cue/delayed timer)*
    - Line text:
      ```lua
      local s = Audio.play(if owned then cue else spec[1], parent, spec[3] * (volume or 1), false, if owned then 1 else spec[2])
      ```
    - Guard: line 45 (`local parent: Instance = if cast.Own or not (root and root.Parent) then SoundService else root`).
    - Callee: `SpatialAudio.play` (`src/client/Controllers/SpatialAudio.luau:76`). Tolerates `nil` without throwing (compares `parent ~= SoundService` and sets `s.Parent = parent`), and line 45 always substitutes `SoundService` if `root` is `nil` or detached.

14. **`src/client/Controllers/SoundscapeController.luau:273, 275`** *(throttled 0.15s inside `BindToRenderStep` via `Bootstrap.client.luau:236`)*
    - Line text:
      ```lua
      -- 273:
      if move == "BulletJumping" then Audio.play("BulletJump", own.Root, 0.65)
      -- 275:
      self.Loop = Audio.play(if move == "Gliding" then "Glide" else "Slide", own.Root, 0.3, true)
      ```
    - Guard: line 232 (`if not own or not own.Root then ... return end`), with no yields between lines 232 and 275.
    - Callee: `SpatialAudio.play` (`SpatialAudio.luau:76`). Does not throw on `nil` (assigns `s.Parent = parent`, leaving the `Sound` unparented).

15. **`src/client/Controllers/WeaponTrails.luau:252, 260, 274`** *(throttled 1/30s inside `GameFeelController:Update` -> `BindToRenderStep` via `Bootstrap.client.luau:234`)*
    - Line text:
      ```lua
      -- 252:
      bakedTrail(self, id, root, e.Model, data, clip, key, strike, debug, move)
      -- 260:
      draw(self.Folder, root, fresh)
      -- 274:
      strikeTrail(self, id, root, now)
      ```
    - Guard: line 227 (`if not root or (own.Root.Position - root.Position).Magnitude > RANGE then continue end`).
    - Callees: `bakedTrail` (:151), `draw` (:105), `strikeTrail` (:184). None tolerate `nil` (all index `root.CFrame`).

---

## 3. `WorldStateController.luau` Lifecycle Summary

File: `src/client/Controllers/WorldStateController.luau` (823 lines).

- **`Entity` type (lines 30–43):** `Humanoid: Humanoid?`, `Root: BasePart?`, `Model: Model`, `Snapshot: Snapshot?`, `Connections: { RBXScriptConnection }`.
- **Every assignment to `Root` or `Humanoid`:**
  - `Track` (lines 266–272): initial lookup via `model:FindFirstChildOfClass("Humanoid")` and `model:FindFirstChild("HumanoidRootPart")` (with `:IsA("BasePart")` check; `nil` if absent).
  - `Track` (`model.ChildAdded`, lines 305–311): sets `entity.Humanoid = child` when `child:IsA("Humanoid")`, or `entity.Root = child` when `child.Name == "HumanoidRootPart" and child:IsA("BasePart")`.
  - No other writes exist anywhere in the codebase.
- **`Get` (lines 395–401):** returns `self.Entities[id]` if `entity and entity.Model.Parent`, else `nil`. Does not check `entity.Root` or `entity.Humanoid`.
- **`Own` (lines 403–405):** calls `self:Get(self.LocalId)`.
- **`IsAlive` (lines 412–420):** returns `entity.Model.Parent ~= nil and entity.Root ~= nil and ...` (already treats `entity.Root == nil` as not alive).
- **`Untrack` (lines 320–331):** disconnects and clears `entity.Connections`, deletes from `self.Entities` and `self.ByModel`, fires `RemovedListeners`. Triggered by `model.AncestryChanged` when `parent == nil` (lines 312–316) or when a new model replaces the same `Id` (lines 262–265).
- **Direct table access:** `self.Entities` is public; 13 client modules iterate `state.Entities` directly instead of going through `Get()`.

---

## 4. All SAFE Reads of `Entity.Root` and `Entity.Humanoid`

| File | Line(s) | Field | Per-frame? | Guard / Reason SAFE |
|---|---|---|---|---|
| `WorldStateController.luau` | 418 | `entity.Root` | Called per-frame (see below) | Nil comparison (`entity.Root ~= nil`). |
| `WorldStateController.luau` | 515–516 | `own.Root` | No (input) | `if not own or not snapshot or not root ... then return false end`. |
| `WorldStateController.luau` | 642, 650 | `own.Root` | No (rollback) | `if not own or not root ... then return end`. |
| `WorldStateController.luau` | 722–723 | `own.Root` | **Yes** (`BindToRenderStep`) | `if not own or not snapshot or not root then return end`. |
| `BlazingSunShow.luau` | 33–34 | `cast.Entity.Root` | No (cue/timer) | Helper `root(cast)` returns `if r and r.Parent then r else nil`; callers check at :39, :72, :77. |
| `BossCinematics.luau` | 33, 37–38 | `entity.Root` | **Yes** (`BindToRenderStep`, during shot) | Line 33 returns `false` if `not entity or not entity.Root`. |
| `BossEffects.luau` | 58 | `entity.Root` | No (cue) | `elseif entity and entity.Root then entity.Root.Position else Vector3.zero`. |
| `BossEffects.luau` | 90–91 | `entity.Root` | No (cue) | `if entity and entity.Root and ...`. |
| `CameraController.luau` | 187–188 | `entity.Root` | **Yes** (`BindToRenderStep`) | `targetPoint`: `if not root then return nil end`. |
| `CameraController.luau` | 197 | `own.Root` | No (input) | `if own and own.Root then own.Root.Position else ...`. |
| `CameraController.luau` | 200–201 | `entity.Root` | No (input) | `if ... and entity.Root then`. |
| `CameraController.luau` | 234–235 | `entity.Root` | No (input) | Safe via synchronous `self:Candidates()` filter at :200 (see Section 1 caveat). |
| `CameraController.luau` | 249, 256 | `current.Root` | No (input) | `if not current or not current.Root then return end`. |
| `CameraController.luau` | 261 | `entity.Root` | No (input) | Safe via synchronous `self:Candidates()` filter at :200 (see Section 1 caveat). |
| `CameraController.luau` | 376–377 | `own.Root` | **Yes** (`BindToRenderStep`) | `if not own or not root then return end`. |
| `CameraController.luau` | 385–386 | `target.Root` | **Yes** (`BindToRenderStep`) | Short-circuit `or not target.Root or ((target.Root :: BasePart).Position ...)`. |
| `CameraController.luau` | 397, 412, 427 | `own.Humanoid` | **Yes** (`BindToRenderStep`) | Checked with `if humanoid then` (:412) and `elseif humanoid then` (:427). |
| `CameraController.luau` | 398–399 | `target.Root` | **Yes** (`BindToRenderStep`) | `if target and target.Root then` before `targetPoint(target)`. |
| `CameraController.luau` | 494–495 | `entity.Root` | **Yes** (`BindToRenderStep`) | `if body and ...` before adding to `bodies`. |
| `CameraController.luau` | 512–513 | `own.Humanoid` | No (`Destroy`) | `if own and own.Humanoid then`. |
| `CelestialForms.luau` | 111–112 | `cast.Entity.Root` | No (timer) | `if not cast.Own or not root then return end`. |
| `ColosseumController.luau` | 674, 676 | `root.Root` | No (cue) | `if not part or ... then return end`. |
| `CombatCallouts.luau` | 60–61 | `entity.Root` | No (event) | `if not root or view.Live >= MAX_POPUPS then return end`. |
| `CombatCallouts.luau` | 82 | `source.Root`, `me.Root` | No (event) | `source and source.Root and me and me.Root and ...`. |
| `CombatHud.luau` | 80 | `own.Root`, `focus.Root` | **Yes** (`BindToRenderStep`) | `own and own.Root and focus.Root and ...`. |
| `CoreGuiPolicy.luau` | 19–20 | `entity.Humanoid` | No (init / `OnEntityAdded`) | `if not humanoid then return end`. |
| `CreatureMotion.luau` | 71–73 | `entity.Root` | **Yes** (`BindToRenderStep`) | Checked at :72 (`and root`) and :73 (`if not attire or not root ... continue end`). |
| `DuoBars.luau` | 101, 117 | `entity.Root` | **Yes** (`BindToRenderStep`) | Line 117 guards `if not row.Tag and entity.Root then`; :101 passes to `BillboardGui.Adornee`. |
| `EnemyBars.luau` | 43 | `own.Root` | **Yes** (`BindToRenderStep`) | `own and own.Root and own.Root.Position`. |
| `EnemyBars.luau` | 49–50, 58 | `entity.Root` | **Yes** (`BindToRenderStep`) | Line 49 guards `and entity.Root ... and origin` before :50 and :58. |
| `EnemyBars.luau` | 80–82 | `entity.Root` | **Yes** (`BindToRenderStep`) | Unreachable if nil (`not seen[entity]` destroys plate at :74–77); assignment to `Adornee` also accepts nil. |
| `EnemyPlate.luau` | 29, 68 | `entity.Root` | **Yes** (`BindToRenderStep`) | Guarded by `EnemyBars.luau:49`; stored in `Adornee: BasePart?`. |
| `EnemyDissolve.luau` | 79–80 | `entity.Root` | **Yes** (`BindToRenderStep`) | `if entity.Kind == "Enemy" and root ...`. |
| `EnemyDissolve.luau` | 81–82 | `entity.Humanoid` | **Yes** (`BindToRenderStep`) | `if humanoid then humanoid.HipHeight ... else 3`. |
| `EnvironmentController.luau` | 77 | `actor.Root` | **Yes** (`BindToRenderStep`) | `if actor and actor.Root then actor.Root.Position else nil`. |
| `EnvironmentController.luau` | 82, 90 | `own.Root` | Throttled 0.2s (`BindToRenderStep`) | `if not own or not own.Root then return end`. |
| `FighterAnimations.luau` | 443 | `entity.Root` | **Yes** (`BindToRenderStep`) | `eligible`: `if ... or not entity.Root then return false end`. |
| `FighterAnimations.luau` | 640–642 | `entity.Humanoid` | **Yes** (`BindToRenderStep`) | Fallback to `FindFirstChildOfClass("Humanoid")`; short-circuits on `not animator` if nil. |
| `FighterAnimations.luau` | 645, 663 | `entity.Root` | **Yes** (`BindToRenderStep`) | Behind `if not eligible(entity) then continue end` (:634); stale actors released at :680–684 before :686. |
| `FighterAnimations.luau` | 695 | `own.Root` | **Yes** (`BindToRenderStep`) | `own and own.Root and own.Root.Position`. |
| `GameFeelController.luau` | 87, 90 | `attacker.Root` | No (event) | `if attacker and attacker.Root and ...`. |
| `GameFeelController.luau` | 94 | `attacker.Root` | No (event) | `if attacker and attacker.Root then point - attacker.Root.Position else ...`. |
| `GameFeelController.luau` | 113 | `own.Root` | **Yes** (from `FighterAnimations` release watch) | `if ... or not own or not own.Root or ... then return end`. |
| `GameFeelController.luau` | 133 | `own.Root` | No (event) | `if own and own.Root and ...`. |
| `GameFeelController.luau` | 136 | `target.Root` | No (event) | `if target and target.Root then target.Root.Position else nil`. |
| `GameFeelController.luau` | 137 | `own.Root` | No (event) | `if not point or not own or not own.Root or ... then return end`. |
| `GameFeelController.luau` | 145 | `source.Root`, `target.Root` | No (event) | `if source and source.Root and target and target.Root then ...`. |
| `GameFeelController.luau` | 147 | `source.Root` | No (event) | `if kind == "Whiff" and source and source.Root and ...`. |
| `GameFeelController.luau` | 185, 189, 191, 195 | `own.Root` | No (cue) | `if not own or not own.Root then return end`. |
| `InputController.luau` | 401–402 | `own.Humanoid` | **Yes** (from `InputController:Step` on `BindToRenderStep` when evading) | `if humanoid and humanoid.MoveDirection.Magnitude > 0.1 then`. |
| `InputController.luau` | 415, 417–418, 428 | `own.Root`, `target.Root` | **Yes** (on attack input / `Step`) | `if root and target and target.Root then`; :428 checks `or not root`. |
| `InputController.luau` | 423–424 | `own.Humanoid` | **Yes** (on attack input / `Step`) | `if humanoid and humanoid.MoveDirection.Magnitude > 0.1 then`. |
| `InputController.luau` | 437, 439 | `own.Root` | **Yes** (on attack dispatch in `Step`) | `if not root or not aim then return end`. |
| `InterfaceController.luau` | 1095–1096 | `entity.Root` | No (cue) | `if not root then return end`. |
| `InterfaceController.luau` | 1320 | `body.Root` | No (`task.delay` from cue) | `if body and body.Root then`. |
| `InterfaceController.luau` | 1398, 1403, 1407 | `target.Root`, `own.Root` | **Yes** (`BindToRenderStep`) | `if not target or not target.Root ... return end`; :1407 checks `if own and own.Root`. |
| `InterfaceController.luau` | 1483–1484 | `own.Root` | **Yes** (`BindToRenderStep`, altar open) | `if not altar or not root then self:CloseAltar() else ...`. |
| `MasteryEffects.luau` | 17 | `own.Root` | No (cue) | `if own and own.Root and ...`. |
| `SakuraHud.luau` | 37, 41–42 | `own.Root`, `entity.Root` | Throttled 0.25s (`BindToRenderStep`) | `if not own or not own.Root then return false end`; :41 checks `if entity.Root and ...`. |
| `SakuraHud.luau` | 89–90 | `own.Root` | **Yes** (`BindToRenderStep`) | `root and root.Position.X, root and root.Position.Z`. |
| `SakuraMinimap.luau` | 131–132 | `own.Root` | **Yes** (`BindToRenderStep`, in lobby) | `if not camera or not root then return end`. |
| `SakuraMinimap.luau` | 150–151 | `entity.Root` | **Yes** (`BindToRenderStep`, in lobby) | `if entity ~= own and entity.Root and view.State:IsAlive(entity) then`. |
| `SanguineController.luau` | 21 | `own.Root` | **Yes** (`BindToRenderStep`) | `or not own or not own.Root`. |
| `SanguineController.luau` | 27 | `own.Root` | **Yes** (`BindToRenderStep`) | `own ~= nil and own.Root ~= nil and ...`. |
| `SanguineController.luau` | 45–46 | `entity.Root` | **Yes** (`BindToRenderStep`) | `if not snap or not root or ... continue end`. |
| `SanguineDispatch.luau` | 17, 19, 39 | `target.Root`, `source.Root`, `entity.Root` | No (event/cue) | All guarded with `if <e> and <e>.Root then ... else ...`. |
| `SkillAudio.luau` | 44–45 | `cast.Entity.Root` | No (cue/timer) | `not (root and root.Parent)`. |
| `SkillShowcase.luau` | 49–50 | `entity.Humanoid` | No (cue) | `if entity.Humanoid then`. |
| `SkillShowcase.luau` | 68 | `own.Root` | No (cue) | `own ~= nil and own.Root ~= nil and ...`. |
| `SkinWeaponFx.luau` | 105, 109 | `e.Root`, `own.Root` | Throttled 1/30s (`BindToRenderStep`) | `if not skin or not root or (own and own.Root and ...) then continue end`. |
| `SoundscapeController.luau` | 94, 96 | `own.Root` | **Yes** (while heartbeat playing; else 0.15s) | `if not root or ... then stopHeartbeat(self); return end`. |
| `SoundscapeController.luau` | 232, 239 | `own.Root` | Throttled 0.15s (`BindToRenderStep`) | `if not own or not own.Root then ... return end`. |
| `SpellVfx.luau` | 54 | `own.Root` | No (cue) | `if own and own.Root and ...`. |
| `SpellVfx.luau` | 88, 90 | `e.Root` | No (cue) | `if ... and root then`. |
| `SpellVfx.luau` | 103, 108 | `e.Root` | Loop (`task.wait(0.05)`) | `while ward.Parent and root and root.Parent and ...`. |
| `SpellVfx.luau` | 119 | `e.Root` | No (cue) | `if e and e.Root then e.Root.CFrame.LookVector else Vector3.zAxis`. |
| `SunShots.luau` | 16–17 | `cast.Entity.Root` | **Yes** (`SkillCinema` `BindToRenderStep`, during cast) | `return if r and r.Parent then r.CFrame else nil`; callers check `if not cf then return nil end` (:40, :51, :65). |
| `SupernovaShow.luau` | 33–34 | `cast.Entity.Root` | **Yes** (`RunService.Heartbeat` at :64; `SkillCinema` `BindToRenderStep` via :56) | `return if root and root.Parent then root.Position else nil`; callers fallback via `or floor` / `or Vector3.zero` / `or ground + ...`. |
| `SutraShow.luau` | 26–27 | `cast.Entity.Root` | **Yes** (`RunService.Heartbeat` at :40, :111) | `return if r and r.Parent then r else nil`; callers check at :42, :60, :113. |
| `SutraShow.luau` | 141–142 | `entity.Root` | No (cue) | `if r and r.Parent and cast.Bag.Folder then`. |
| `TutorialController.luau` | 98, 102, 110, 112 | `own.Root` | **Yes** (`BindToRenderStep`) | `root and root.Position` (:102), `root ~= nil and ...` (:110), `if snapshot and root and ...` (:112). |
| `WeaponTrails.luau` | 220, 226–227 | `own.Root`, `e.Root` | Throttled 1/30s (`BindToRenderStep`) | `if not own or not own.Root then return end`; `if not root or ... continue end`. |
| `WeatherController.luau` | 189–190 | `own.Root` | Throttled 0.2s (`BindToRenderStep`) | `if not own or not own.Root then return self:Reset() end`. |
| `WeatherController.luau` | 246–247, 254, 263 | `own.Root` | **Yes** (`BindToRenderStep`) | `if own and own.Root then` (:246), `elseif own and own.Root then own.Root.Position else nil` (:254, :263). |
| `WorldMapController.luau` | 239, 241, 259, 279 | `own.Root` | No (UI open/refresh) | `if root then`. |
| `WorldMapController.luau` | 480–481 | `own.Root` | **Yes** (`SakuraHud:Update` -> `BindToRenderStep`) | `if not way or not root then return nil end`. |
| `WorldMapController.luau` | 487–488, 498–499 | `own.Root` | **Yes** (`BindToRenderStep`) | `root and root.Position.X/Z` (:488); `if not root then return end` (:498). |

*(Non-Entity `.Root` / `.Humanoid` reads verified and excluded: UI containers in `ArsenalPanel`, `Bootstrap`, `CombatHud`, `DuoBars`, `InterfaceController`, `ItemInspection`, `PauseMenu`, `SakuraCompass`, `SakuraHud`, `SakuraMinimap`, `SpellController`, `SpellHud`, `TargetPlate`, `UiWindow`, `WorldMapController`; rig/model-local lookups in `BossAnimations`, `BossCloth`, `MovementController`, `ShenPresentation`, `DialogueController`, `ObjectiveController`; `Overworld.Root` string; `ArsenalFacts.luau:69` root-status number.)*

---

## 5. Per-Frame Readers Summary

All main client updates run inside one `RunService:BindToRenderStep` callback (`src/client/Bootstrap.client.luau:225-249`) plus `RunService.PreSimulation` (`Bootstrap.client.luau:217-222`) and temporary `RunService.Heartbeat` / `SkillCinema` `BindToRenderStep` hooks during active spells. Every per-frame reader of `entity.Root` or `entity.Humanoid` is nil-safe:

- **Every frame (`BindToRenderStep`):** `WorldStateController:Step`, `CameraController:Update` (+ `BossCinematics.step`), `CombatHud:Update` (+ `EnemyBars.step`, `EnemyPlate.build`), `CreatureMotion:Update`, `EnemyDissolve:Update`, `EnvironmentController:Update` (Ash), `FighterAnimations:Update` (+ `AssignPoses` -> `ActorPose.attach`), `InterfaceController:Update` (`UpdateLock`, `UpdateBoss` -> `DuoBars.update`, altar range), `SakuraHud:Update` (+ `SakuraMinimap.step`, `WorldMapController:WaypointBearing`), `SanguineController:Update`, `SoundscapeController:Update` (`updateHeartbeat` when active), `TutorialController:Update`, `WeatherController:Update` (+ `OverworldAmbience:Update`), `WorldMapController:Update`.
- **Throttled inside `BindToRenderStep`:** `SkinWeaponFx:Update` (1/30s), `WeaponTrails:Update` (1/30s), `SoundscapeController:Update` (0.15s), `EnvironmentController:Update` (0.2s), `WeatherController:Sample` (0.2s), `SakuraHud` `engaged` (0.25s).
- **Every frame during active showcase spells (`Heartbeat` / `SkillCinema` `BindToRenderStep`):** `SupernovaShow.luau:64`, `SutraShow.luau:40, 111`, `SunShots.luau:39, 50, 64`.
- **Every frame (`PreSimulation`):** `FighterAnimations:PostAnimate` -> `ActorPose:Apply` (reads its own copied `self.Root`, not `entity.Root`).

---

## 6. Conclusion and Recommendation

- **UNSAFE reads:** `0` (in `0` files).
- **Is a `ChildRemoved` nil-out safe now?** **Yes.** No code needs to change first to prevent runtime errors.
- **Implementation detail when adding `ChildRemoved` in `WorldStateController.luau` (near lines 305–316):** compare by instance identity so removing a replaced or duplicate child cannot clear a newly added replacement:
  ```lua
  table.insert(entity.Connections, model.ChildRemoved:Connect(function(child: Instance)
      if child == entity.Humanoid then
          entity.Humanoid = nil
      elseif child == entity.Root then
          entity.Root = nil
      end
  end))
  ```
- **Expected behavioral effects (all benign or beneficial, no crashes):**
  - `WorldStateController:IsAlive(entity)` (`WorldStateController.luau:418`) immediately returns `false` while `Root` is streamed out, dropping lock-on, overhead plates, target plate, and minimap dots cleanly.
  - `FighterAnimations:Update` (`FighterAnimations.luau:443, 680-684`) immediately releases `Actor` and `ActorPose` instead of driving joints against a detached `Root`.
  - Pre-existing re-stream quirks (not introduced by `ChildRemoved`, already present on `ChildAdded`): `DuoBars.luau:117` never re-adorns an existing `row.Tag` to a newly streamed-in `Root`, and `CoreGuiPolicy.luau:18-31` only runs on `OnEntityAdded`, so a newly streamed-in `Humanoid` is not re-silenced.
- **Optional defensive cleanup:** add `if not root then continue end` at `CameraController.luau:234` and `261` so `ToggleLock` and `SwitchTarget` no longer rely on `Candidates()`'s implicit non-nil invariant.

### Lowest-risk alternative (if avoiding field mutation is preferred)

- **Alternative 1 — Helper method or inline `root.Parent` check (`Controller.RootOf(entity)` returning `entity.Root` only when `entity.Root.Parent == entity.Model`, plus updating `IsAlive` to check `entity.Root.Parent ~= nil`):**
  - *Pros:* Zero chance of breaking any future or overlooked reader that expects `entity.Root` to stay non-nil once set; no extra `ChildRemoved` connection per tracked model.
  - *Cons:* Does not fix callers that read `entity.Root` directly unless all ~25 reader files are updated to call the helper; keeps strong references to streamed-out `BasePart`/`Humanoid` instances on `Entity` until `Untrack` or replacement `ChildAdded`.
- **Alternative 2 — Filtering detached roots inside `WorldStateController:Get` (`WorldStateController.luau:395-401`):**
  - *Pros:* Small localized change.
  - *Cons:* Misses all 13 modules that iterate `state.Entities` directly (`CameraController`, `CreatureMotion`, `EnemyBars`, `EnemyDissolve`, `FighterAnimations`, `SakuraHud`, `SakuraMinimap`, `SanguineController`, `SkinWeaponFx`, `WeaponTrails`, etc.), hides the entire `Entity` (breaking `Snapshot`/`Model`-only readers like `BossHud`, `DuoBars`, `CombatFeedback`, `InterfaceController:UpdateBoss`) when only `Root` streams out, and still holds strong references to the streamed-out parts.

Given `0` UNSAFE reads and universal `--!strict` optional handling across `src/client`, the direct identity-checked `ChildRemoved` nil-out in `WorldStateController:Track` is both safe now and strictly better than either alternative.
