# Azure Wyrm Apex — Code Audit

- **Repo / Branch:** `C:\Users\disha\AsurasPath` (`ux/onboarding-overhaul`)
- **Scope:** Read-only code audit for restoring `AzureWyrm` ("Skarn, Wyrm of the Ashen Stair", Archetype `"Dragon"`, Motion `"Aerial"`, scale `2.2`, 1 phase) on an open-rim `480 x 480` mountain apex (`MountainAscent`, proposed centre `(-6200, 1800, -8400)`).
- **Working-tree note:** `src/shared/Overworld.luau` already has an uncommitted diff adding `TerrainDef.WyrmApex` (`(-6400, -8450)`, `Y = 1638`, `Half = 262`) and `Overworld.apexRim` (`src/shared/Overworld.luau:868, 1605-1648`). All line numbers below match the current file on disk.

---

## 1. Court Pipeline

### End-to-End Checklist (Every File & Function a New Court Needs)

1. **Court data & reserved footprint (`src/shared/Overworld.luau`)**
   - Keep `Overworld.ReservedArenas.<Id>` (`:304-321`) synced with the court footprint so clearance checks (`BiomeDressing.luau:2397`, `test_overworld_terrain.luau:429`, `test_bowl_memories.luau:260`, `test_easter_eggs.luau:184`, `test_odd_corners.luau:496`, `test_walls_that_remember.luau:98`, `test_witness_birds.luau:201`) stay valid.
   - Add `Overworld.Courts.<Id>` (`:338-390`) with `Id`, `Name`, `Region`, `Requires`, `Floor`, `PadY`, `Arena` (`Center`, `Size`, optional `Entrance`, `FillSpacing`), `Spawn`, `Gate` (`Id`, `Boss`, `Requires`, `Court = true`, `Placement`, `Size`, `Trigger`, `Inside`, `Outside`, `Muster`, `Grounds`), `Pads`, `Lines` (`Sealed`, `Settling`), `Palette`.
   - **Hardcoded pad loop** (`src/shared/Overworld.luau:1148-1153`): currently iterates `for _, id in { "TwinSentinels" } do` — must add `"AzureWyrm"` or iterate `Overworld.Courts`.
   - **Dressing generator** (`Overworld.courtDressing(id)` at `:397-487`): currently generates walled masonry (`CourtWall`, `FarStair`, `GatePier`, `ClueStandard`) unconditionally. Must branch for an open-rim apex.
   - **World activation** (`Overworld.apply(world)` at `:2149-2163`): already loops all `world.Bosses`; any id in `Overworld.Courts` automatically drops its legacy `FogGate`, clears `boss.Inactive`, sets `Region/Arena/Spawn/FogGate`, and registers `world.CourtGates[court.Gate.Id] = court.Gate`.
   ```lua
   -- src/shared/Overworld.luau:2149-2154
   for id, boss in world.Bosses do
   	local court = Overworld.Courts[id]
   	if court then
   		world.FogGates[boss.FogGate] = nil -- the old monastery gate (BossRoster)
   		boss.Region, boss.Arena, boss.Spawn, boss.FogGate, boss.Inactive = court.Region, court.Arena, court.Spawn, court.Gate.Id, nil
   		world.CourtGates[court.Gate.Id] = court.Gate
   ```
2. **Manifest & `World.CourtGates` (`src/shared/WorldDefinitions.luau`)**
   - `World.CourtGates` (`:827`) is populated by `Overworld.apply`, validated at `:1035-1046` (`gate.Court == true`, boss live, `Trigger`/`Inside` inside `Arena`, `Outside` outside `Arena`), and bridged via metatable `setmetatable(World.FogGates, { __index = World.CourtGates })` (`:1077`) so `World.FogGates[boss.FogGate]` resolves while `pairs(World.FogGates)` yields only Shen's lake gate. No code change needed here.
3. **Arena geometry & lighting (`src/server/Services/BossArenas.luau`, `src/server/Services/ArenaLighting.luau`)**
   - `BossArenas.build` (`:177-197`) builds `<Id>Floor` (top at `boss.Spawn.Y - 3 + Arenas.FloorLift`), sets `shut[boss.FogGate] = true`, calls `dressCourt(folder, boss.Id)`, builds `<Id>Approach` and 5 `AshPerimeter` walls from `ArenaFaces.walls(s, entrance)`. **Note:** `BossArenas.ready(bossId)` (`:121-130`) checks `#(walls[boss.FogGate] or {}) > 0` and `Map_Overworld:GetAttribute("RegionReadySeconds_" .. boss.Region)`.
   - `ArenaLighting.Build` (`:28-50`) skips corner braziers when `gate.Court == true`, lifts lights by `arena.Center.Y - 20`, and builds `ArenaLightPlan.fills(boss.Arena)`.
4. **Gate admission, muster & fight lifecycle (`src/server/Services/WorldService.luau`)**
   - Already loops `World.CourtGates` generically in: `Start()` (`:1694-1708`, builds bronze `FogGate_<Id>` door + `Open` prompt on `CourtGateHandle`), `Interact` (`:1610-1613`), `updateGates()` (`:1278-1368`, trespass enforcement + arena containment + reset), `admits()` (`:967-969`), `courtReady()` (`:972-974`), `victorOf()`/`friendWaiting()`/`helpFriend()` (`:979-1001, 1236-1249`), `traverseGate()` (`:1251-1269`), `openGate()` (`:1380-1398`, fires `DialogueIntent` `"Refused"` with `court.Lines.Sealed`/`Settling`), `startFight()` (`:1173-1232`, teleports `Muster` party inside + calls `AI.SpawnBoss`), `endFight()` (`:1103-1171`, teleports survivors to `gate.Outside`, records defeat, spawns loot at `boss.Spawn.Y`).
5. **Boss spawn & combat height (`src/server/Services/AIService.luau`, `src/server/Services/BossAttackService.luau`)**
   - `AIService.SpawnBoss` (`:1548-1573`), `AIService.SetBossTargets` (`:1588-1600`), `AIService.releaseShockwave` (`:756`, uses `boss.Spawn.Y` when `gate.Court`), and `BossAttackService.start` (`:49`, `rootY = boss.Spawn.Y` when `gate.Court`) all work automatically for any court.
6. **Rewards, flags, codex & objectives**
   - **Already wired for `AzureWyrm`:** `ProfileStore.RecordBossDefeat` (`src/server/ProfileStore.luau:962-1015`, sets `souls.world.bosses.AzureWyrm = true`, grants `Essence`, materials, and calls `Arsenal.award`), `ArsenalCatalog.luau:23-24, 90, 95, 98` (`WyrmChainScythe` / `WyrmDragonsMaw`, soul line `"Skarn paid with his human shape"`), `NarrativeCatalog.luau:49` & `EndingRules.luau:14` (`Sovereigns` includes `"AzureWyrm"`), `CodexView.summary` (`src/client/Controllers/CodexView.luau:52-70`, reveals `"Skarn"` + `"at rest"` once `bosses.AzureWyrm == true`; note R-05 unpaid-boss hiding at `:65` currently checks `id == "TwinSentinels"` only).
   - **Must add for a new court:** `src/shared/Objectives.luau:323-328` currently hardcodes `Overworld.Courts.TwinSentinels` only; add an `AzureWyrm` branch if the objective tracker should point to Skarn's gate. `BiomeDressing.luau:2400-2404` already loops all `Overworld.Courts` pads automatically.

### What Twins Court vs. Baize Court Actually Added

- **Twin Sentinels (`TwinSentinels` — LIVE court):** `Overworld.Courts.TwinSentinels` (`Overworld.luau:339-389`), `Overworld.ReservedArenas.TwinSentinels` (`:319`, resized to `240x100x280`), pad loop entry (`:1148`), `Overworld.courtDressing` (`:397-487`), `Objectives.luau:323-328`, `NarrativeCatalog.Carvings.TwinOath` (`NarrativeCatalog.luau:54`), `CodexView.luau:65` R-05 guard, `TwinsPresentation.luau` + `TwinsPresentationData.luau`, and offline suites `tools/test_twins_court.luau`, `tools/test_twins_orders.luau`, `tools/test_twins_entrance.luau`.
- **Venerable Baize (`VenerableBaize` — NOT yet a live court):** `Overworld.Courts.VenerableBaize` is **not found**; `World.Bosses.VenerableBaize.Inactive == true`. What exists so far is the **site & skin prep**: `Overworld.ReservedArenas.VenerableBaize` (`Overworld.luau:308-311`, `220x100x220`, `Entrance = "-X"`, `FillSpacing = 70`), `Overworld.TerrainDef.Frostmere` (`:887-894`, cirque `frostmereLift` + 4 pads `Court/TowerFoot/Forecourt/GateTerrace` + `Way` ramp bed at `:1155-1157, 1212-1220, 1564, 1699`), `ArenaFaces.luau` (rotated entrance support), `BossBodies.BaizeP1Sculpt`/`BaizeSculpt`, `CreatureBones.Maps.AsuraBoss_VenerableBaize_P1/P2`, and Studio templates in `PreSaveAssetCheck.luau:35-36`.

### `Requires` Boss Gating for `AzureWyrm`

- `FogGate.Requires` is a single `string?` (`src/shared/WorldDefinitions.luau:198`), enforced at `src/server/Services/WorldService.luau:967-969`:
  ```lua
  local function admits(s: Session, gate: FogGate): boolean
  	return gate.Requires == nil or s.Bosses[gate.Requires] == true
  end
  ```
- Today only `TwinSentinels` sets `Requires = "GrandmasterShen"`. Any single-boss prerequisite (`"GrandmasterShen"`, `"TwinSentinels"`, or `"SovereignWu"`) works with zero `WorldService` changes. Multi-boss gating (e.g. requiring all 5 prior sovereigns) is **not found**; it would require changing `Requires` (or adding `RequiresAll: { string }?`) and updating `admits()`.

---

## 2. Arena Pad & Terrain Rules

### Current `ReservedArenas` & `Pad` Mechanics

- **Height rule (`src/shared/Overworld.luau:299-301`):** `ReservedArenas.<Id>.Arena.Center.Y` is the spawn height (`math.ceil(heightAt(c.X, c.Z) + 4.5)`), so the future floor slab top `c.Y - 3 + Arenas.FloorLift` (`Arenas.FloorLift = 1`, `BossArenas.luau:29, 168`) equals `c.Y - 2` and sits `0.05..2` studs above the written voxel surface (`heightAt + 2`).
- **Pad entries in `Overworld.luau` (`data()` at `:1126-1161`):**
  - `Arena_AshColosseum` (`:1143-1146`): one rectangular pad (`R = 0, HX = arena.Size.X/2 + 6, HZ = arena.Size.Z/2 + 6, Blend = 56`) at `gateFloor = gate.Placement.Y - gate.Size.Y/2 - 2`.
  - `Court_TwinSentinels_*` (`:1148-1153`): 3 rectangular pads (`Arena`, `Forecourt`, `Way`) at `court.PadY = court.Floor - 2` (`177`). Note `ReservedArenas.TwinSentinels.Center.Y = 182` (`182 - 2 - (177 + 2) = 1.0`), whereas `Courts.TwinSentinels.Arena.Center.Y = COURT_FLOOR + 20 = 199` (required by `ArenaLighting.luau:13-15`, `CENTER_ABOVE_FLOOR = 20`).
  - `Frostmere_*` (`:1155-1157`): 4 rectangular pads at `Y = 373` / `410`.
  - Blending in `Overworld.sampleAt` (`:1742-1765`): each rectangular pad computes Euclidean distance outside `(HX, HZ)` and applies `w = 1 - smooth((d - p.R) / p.Blend)` weighted-averaged into `h`.
- **Terrain-seating test (`tools/test_boss_encounters.luau:217-221`):**
  ```lua
  for id, site in Overworld.ReservedArenas do
  	local c = site.Arena.Center
  	local gap = c.Y - 3 + (lift or 0) - (Overworld.heightAt(c.X, c.Z) + 2)
  	check(gap >= 0.05 and gap <= 2, string.format("reserved %s floor sits on the terrain (gap %.1f)", id, gap))
  end
  ```

### What Must Change for a `480 x 480` Arena at Centre `Y = 1800`

1. **`Overworld.Regions.MountainAscent.Bounds` (`src/shared/Overworld.luau:54`):** Currently `box(-10000, -5600, -9200, -4200, 100, 1750)` — **top Y is `1750`!** Centre `Y = 1800` (and box top `1850`) is **outside the region**, failing `WorldDefinitions.luau:1018`, `test_overworld_data.luau:90, 322`, and `test_overworld_terrain.luau:410-416`. Must raise `MountainAscent` max Y to `>= 1900` (e.g. `2000`).
2. **`tools/test_overworld_terrain.luau:210-223` (Section 5, Summit max height):** Hardcodes that `TerrainDef.Summit.Peak` (`(-7200, -8440)`, `Y = 1650`) is the **highest terrain point in the frame** (`<= Summit.Y + 60 = 1710`). Raising terrain to `1800` at `(-6200, -8400)` fails this check (which is why the uncommitted `WyrmApex` diff set `Y = 1638`). Either keep terrain `<= 1640` and elevate the summit structure, or update Section 5.
3. **`tools/test_overworld_terrain.luau:41-60` (Section 2, Continuity):** Enforces `worst <= 12` per 4-stud step (and `> 6` `< 0.02%`) everywhere outside channels/chasm/edge/`inLateBed`. A sheer terrain cliff dropping ~640 studs (from `1800` to ~`1160`) fails this unless the cliff rim is built with Parts/meshes over a blended terrain cone or exempted like `inLateBed`.
4. **World-edge inset (`tools/test_overworld_terrain.luau:429-436`):** Checks every `ReservedArenas` corner has `Overworld.edgeInset(x, z) >= 40`. At `(-6200, -8400)` with `480 x 480`, north corners are `Z = -8640` (`560` studs inside `Frame.MinZ = -9200`, `Edge.Foot = 300`, `Wobble = 60`, `Scale.N = 1` -> inset `~200..260 >= 40`, passes).
5. **Pad & `ReservedArenas` Y convention:** Add `"AzureWyrm"` to the court pad loop (`Overworld.luau:1148`), set `PadY = Floor - 2`, keep `ReservedArenas.AzureWyrm.Arena.Center.Y = PadY + 5` (so `test_boss_encounters.luau:219` gap = `1.0`), and set `Courts.AzureWyrm.Arena.Center.Y = Floor + 20` (for `ArenaLighting.lift`).
6. **Arena fill-light budget (`src/shared/ArenaLightPlan.luau:13, 38-47`; `tools/test_combat_presentation.luau:80-120`):** `withinFillBudget` caps fill lanterns at `9` (default `MaxSpacing = 80`) or `16` (declared `FillSpacing <= 70`). A `480 x 480` arena spawns `6 x 6 = 36` lanterns at spacing `80` (and fails `worstReach <= 0.85`), or `7 x 7 = 49` at spacing `70`. Both `ArenaLightPlan` / `test_combat_presentation` need a wider-arena rule or open-sky lighting exemption.

### Tests Hard-Coding Old Wyrm Values, `180 x 180`, or Single Court

- **Literal `-6200`, `1166`, `-8400`, or Wyrm `180 x 180`:** **not found** in any test under `tools/`.
- **Tests that DO hardcode assumptions that break when Wyrm becomes a `480 x 480` live court:**
  - `tools/test_boss_encounters.luau:217-221`: `ReservedArenas` centre Y vs `heightAt + 2` gap `0.05..2`.
  - `tools/test_twins_court.luau:224-232`: asserts `count(World.CourtGates) == 1` and `others == 4` archived bosses.
  - `tools/test_cutover.luau:43-52`: asserts every boss except `GrandmasterShen` and `TwinSentinels` has `boss.Inactive == true`.
  - `tools/test_overworld_data.luau:313-324`: same `TwinSentinels`-only live court assumption.
  - `tools/test_combat_presentation.luau:80-109`: asserts `#fills <= 16` (`FillSpacing <= 70`) or `<= 9`.
  - `tools/test_overworld_terrain.luau:41-60, 210-223, 410-416`: 4-stud step `<= 12`, Summit highest (`<= 1710`), all surface points inside region Y band (`<= 1750`).
  - `tools/test_bellwood_fit.luau:159` and `tools/test_landmark_layout.luau:316`: hardcode radius `90` (`180 / 2`) for `ReservedArenas` clearance checks (harmless for Bellwood distance, but stale for `480 x 480`).

---

## 3. Arena Size Limits & Fall-Off-Rim Handling

| System | File:Line | Current Behavior | 480x480 Open Rim Impact |
|---|---|---|---|
| **Boss arena clamp** | `src/server/Services/BossMotion.luau:11-19` | `math.clamp` on X/Z to `Center +- (Size/2 - 12)` (`12`-stud inset). | **Works** for keeping Wyrm on the plateau; **blocks** flight laps that swing outside the rim unless bypassed. |
| **Aerial flight height** | `src/server/Services/BossMotion.luau:149, 159` | Hardcodes `Height = 28` for `"Aerial"` (ignores `attack.Height`); single `sin(pi*t) * 28` arc. | **Low / flat** over a 480-stud span; no circling/hovering. |
| **Lunge ground probe** | `src/server/Services/BossMotion.luau:105-130` | `wallStop` only runs for `kind == "Lunge"`; raycasts down `-(stand + 60)`. | Safe on a flat plateau; ignored by `"Aerial"`. |
| **AI perception & leash** | `src/shared/BossRoster.luau:39`; `AIService.luau:391-423, 1127` | `SightRange = 220`, `HearingRange = 200`, `LeashRange = 1000`. | **`LeashRange = 1000` OK** (diagonal 679). **`SightRange = 220` / `HearingRange = 200` BREAKS:** Wyrm at centre cannot see a player at the rim (240 studs) or opposite side (>220 studs), causing target loss and `Return` mode (`AIService.luau:1208-1210`). |
| **Gap closer** | `BossRoster.luau:46`; `BossTactics.luau:72-81` | `Pursuit` aerial leap if `distance > 40` for `2.5s` (`7s` cooldown). | Works; will fire frequently on a 480-stud arena. |
| **Camera lock-on** | `src/client/Controllers/CameraController.luau:29-30` | `LOCK_RANGE = 60`, `LOCK_BREAK_RANGE = 80`. | **Breaks tracking** during wide flight laps / across-plateau retreats. |
| **Creature anim range** | `src/client/Controllers/CreatureMotion.luau:13`; `BossBones.luau:73` | `Motion.Range = 260` studs from camera — stops updating joints/bones beyond 260 studs. | **Freezes animations** when Wyrm is on the far side of a 480x480 plateau (>260 studs). |
| **BossCinematics span** | `src/client/Controllers/BossCinematics.luau:13-17` | `math.clamp(math.max(size.Y, size.Z * 0.8), 6, 40)`. | May frame too tight if scale-2.2 Wyrm exceeds 40 studs long. |
| **Perimeter walls** | `BossArenas.luau:177-197, 124`; `ArenaFaces.luau:24-51`; `Overworld.luau:409-432` | `BossArenas` builds 100-stud solid `AshPerimeter` ForceField walls (`shut[gateId] = true`), `ready()` requires `#walls > 0`, and `courtDressing` adds 4 masonry `CourtWall`s. | **Directly breaks a wall-less rim** — walls physically stop anyone reaching the drop. |
| **Participant OOB return** | `src/server/Services/WorldService.luau:1346-1348` | Every `6` ticks (10 Hz), any living fight participant outside `boss.Arena` is teleported to `gate.Inside`. | **Breaks fall-to-death:** stepping off the rim teleports you back inside within `<= 0.1s`! |

```lua
-- src/server/Services/WorldService.luau:1345-1349
living += 1
if not inBounds(boss.Arena, e.Root.Position) then
	Characters.Teleport(userId, toCFrame(gate.Inside))
end
```

### What a Fall Off the Rim Does Today

- **During a boss fight:** `WorldService.luau:1346-1348` teleports the player back to `gate.Inside` within `0.1s` of leaving `boss.Arena` (horizontally past `+-240` or vertically below `Center.Y - Size.Y/2`). No damage, no death.
- **Outside a boss fight (or if the teleport is disabled):**
  - **Fall damage:** **not found** anywhere in `CharacterService.luau` or client controllers.
  - **`FallenPartsDestroyHeight`:** `-400` (`src/shared/Config.luau:134`, verified in `src/server/Services/EnvironmentService.luau:68`). Dropping from `Y = 1800` lands on `MountainAscent` terrain (~`Y = 1160..1400`) alive, never reaching `-400`.
  - **Humanoid death hook:** `src/server/CharacterService.luau:501-512` connects `humanoid.HealthChanged` and `humanoid.Died` -> `Combat.knockOut(e.Fighter, simTime, frameEvents)`. Authoritatively killing a falling player (setting `Humanoid.Health = 0` or calling `Combat.knockOut`) cleanly triggers KO, drops them from `fight.Participants` on the next `updateGates` tick, and resets the fight on wipe.
  - **Catch / Rescue / OutOfBounds volumes:**
    - `CampaignBounds.luau:36-37`: skips any player with `AsuraEncounter ~= nil` and is retired in `Overworld.Active`.
    - `SanctuaryService.luau:65-67, 372-375` + `RecoveryRules.luau:54-65`: catches only bodies with `Aloft == true` (last seen in `"Sanctuary"`).
    - Overworld `OutOfBounds` / `Rescue` volumes: **not found**.

---

## 4. The Wyrm's Current Kit & Wanted Behaviours

### Current Moves (`src/shared/BossAttackCatalog.luau:56-60`; `src/shared/BossRoster.luau:39-65`)

| Move ID | Kind | Shape & Hit Rule | Range / Radius | Damage / Posture | Windup | Extra Options |
|---|---|---|---|---|---|---|
| `HeavenlyBreathRun` | `Breath` | Static corridor (`Rules.segmentHit`, half-width `14`, `Origin -> Aim + 2*(Aim-Origin)`, `altitude <= 10`, ticks every `0.8s`; `BossHazards.luau:71-80`) | `140` | `36` / `57.6` | `2.0s` | `Motion = "Aerial"`, `Duration = 3`, `Height = 10`, `Element = "Thunder"`, `Unblockable = true` |
| `AzureTail` | `Tail` | Rear/side cone (`LookVector:Dot(flat.Unit) < 0.3`, `flat <= 28`, `dy <= 5`; `BossAttackService.luau:103-106`) | `28` | `32` / `51.2` | `1.15s` | `Unblockable = true` |
| `DescendingThunder` | `Leap` | Expanding swept ring from landing `Aim` (`Rules.waveHit`, speed `42`, clearance `9`; `BossAttackService.luau:139`, `BossHazards.luau:83-88`) | `110` | `42` / `67.2` | `1.8s` | `Motion = "Aerial"`, `Speed = 42`, `Height = 9`, `Element = "Thunder"`, `Unblockable = true` |

- **Cadence & stats (`BossRoster.luau:41-65`):** `HP = 1600`, `PostureCapacity = 384`, `AttackInterval = 3.2s` (P1) / `2.2s` (P2), `GapCloser = { Range = 40, Delay = 2.5, Cooldown = 7, Motion = "Aerial" }`, `Weapon = "Guandao"` (still legacy!), `Scale = 2.2`, 2 phases (not yet trimmed to 1).
- **`BossMotion` `"Aerial"` (`BossMotion.luau:131-173`):** Anchors `Root`, clamps destination (`inset 12`), lerps `From -> To` with `+ Vector3.new(0, math.sin(math.pi * t) * 28, 0)`, faces travel vector, unanchors at `t = 1`. No takeoff, hover, orbit, or landing sub-phases. For `Breath`, `BossAttackService.luau:68, 146-150` starts one `"Aerial"` flight during windup to `approach(aim)` and a second `"Aerial"` flight at impact to `aim + dir * 70` over `Duration`.
- **`CreatureMotion` Dragon joints (`src/client/Controllers/CreatureMotion.luau:41-68`):** `LegFL/FR/HL/HR` diagonal trot; `Neck` dips `-12 deg` on `Breath`/`PerilousGrab`; `Jaw` opens `+28 deg` on `Breath`/`PerilousGrab`; `Tail1..4` sweeps `+-34 deg` at `7 rad/s` on `Tail`; `WingL/R` & `WingTipL/R` beat `sin(t*7) * 34 deg` while `airborne = root.Anchored or |vel.Y| > 12`, fold `-14 deg` grounded.
- **`BossBodies` Dragon (`src/shared/BossBodies.luau:71-80, 89`):** 7 capsules (`Head`, `Torso` trunk, `Torso` tail to `z = 5.2`, 4 legs), `Box = { -0.6, 2.1, 2.4, 4.9 }`, `Reach = 5.8`, `Hull = { 2.6, 1.7, 6.2, 0, -0.45, 0.4 }`.
- **Fallback look (`src/shared/LooksSovereigns.luau:77-115`; not in `LooksBeasts`):** `AzureWyrm`, `Rig = "Creature"`, `HideBody = true`, `OwnWeapon = true`, `Phases = 2`, articulated wings (`WingArm`/`WingMembrane`/`WingFinger`/`WingTipMembrane` with `Pivot2`), `Tail1..3` + `TailFin`/`ThunderFin`, `Jaw`, `Horns`, `Barbels`, `StormHeart`/`StormSpine`.
- **Existing Lightning / Breath VFX:**
  - `src/client/Controllers/BossEffects.luau:23-50, 153-178`: `COLORS.Thunder = (100,170,255)`, `COLORS.Lightning = (220,205,90)`, expanding `ring()` (32 neon arcs), static `lane()` (28-stud wide neon strip for `Breath`). **Bug to note:** line `153` hardcodes `y = 0.4` (`lane(Vector3.new(d.ox, 0.4, d.oz), ...)`) for `Breath` telegraphs instead of `origin.Y`, putting the warning 1800 studs below an apex arena!
  - `src/client/Controllers/SkillFx.luau:67-99`: `Fx.lightning(trove, parent, from, to, color, seconds)` — 9-segment jagged neon bolt recut every `0.5s`.
  - `src/client/Controllers/SpellVfx.luau:45-54, 102`: `beam()` using `Assets.Textures.GithubThunderHorizontal` for `CelestialThunder` spells.
  - `src/client/Controllers/SanguineMagic.luau:16`: `G.lightning()` helper.
  - `src/client/Controllers/TwinsPresentation.luau` + `src/shared/TwinsPresentationData.luau:46`: layered lightning audio (riser + crack + air tail).
  - `src/client/Controllers/VesperholdAtmosphere.luau:135-145, 191`: ambient sky lightning flash.
  - Dedicated sweeping dragon breath beam or multi-bolt ground-strike VFX: **not found**.

### Wanted Behaviours: Status & Smallest Server-Authoritative Path

| Behaviour | Status | Existing Hook | Smallest Server-Authoritative Addition |
|---|---|---|---|
| **(a) Coiled at rest on arrival; wakes on approach** | **Partly exists** | `AIService.PreviewBoss` + `AwaitingEntry` + `AsuraBossAwaiting` (`AIService.luau:1491-1504, 1541-1559`); `WorldService` `gate.Trigger` (`:1308-1319`). | Spawn Wyrm via `PreviewBoss("AzureWyrm")` when a player approaches/enters the court (or on court ready), play coiled rest pose while `AsuraBossAwaiting == true`, and wake via `gate.Trigger` (expanded to approach ring) calling `AIService.SpawnBoss`. |
| **(b) Flight laps of the arena** | **Missing** | `BossMotion.luau` (`Aerial` is point-to-point only). | Add `Motion = "Orbit"` (or `"Lap"`) in `BossMotion.luau` orbiting `boss.Arena.Center` at configurable `OrbitRadius` / `Height` (bypassing the 12-stud inset clamp during the lap) and descending to a clamped landing point over the final `t` segment. |
| **(c) Vanish into storm & reappear elsewhere** | **Partly exists** | `BossMotion.luau:160` (`Teleport` holds `t < 0.75` then snaps); `BossTactics.luau:83-92` (`BossTeleport` cue + `Combat.cinematic(0.4)`). | Add a `"StormVanish"` move/motion: call `Combat.cinematic` for invulnerability, set `Model:SetAttribute("AsuraBossVanished", true)` (client hides skin/costume + emits storm burst), pick a clamped arena point away from target, clear attribute & dive (`Motion = "Aerial"`) with full `Telegraph` windup before impact. |
| **(d) Lightning strikes with ground telegraph rings** | **Partly exists** | `BossAttackService` `Telegraph` -> `BossEffects.ring`; `BossHazards` aimed `Gravity` (`:68-70`); `SkillFx.lightning` bolts. | Add `Kind = "Strikes"` (or multi-spot option on `BossAttack`) in `BossAttackService`/`BossHazards`: sample `Count` clamped target/offset points at `start`, fire `Telegraph` rings at each `(x, rootY - 3, z)`, then on impact check cylinder `flat <= a.Radius` per spot via `Characters.ApplyBossAttack` and fire `BossHazard` for vertical `SkillFx.lightning` bolts. |
| **(e) Sweeping breath beam** | **Partly exists** | `HeavenlyBreathRun` (`Kind = "Breath"`, `BossHazards.luau:71-74`, `BossEffects.luau:153, 163`, `CreatureMotion` jaw open) — currently a **static** corridor. | Add `Arc` to `HeavenlyBreathRun`; in `BossHazards.step` sweep the beam direction across `[-Arc/2, +Arc/2]` by `elapsed / duration` from the boss's origin (or live root) and test `Rules.segmentHit` against the rotating ray. Mirror the same `(start, duration, arc, ax, az)` sweep in `BossEffects` and fix `:153` `y = 0.4` -> `origin.Y`. |
| **(f) Tail sweep & wing sweep** | **Tail exists; Wing missing** | `AzureTail` (`Kind = "Tail"`, `BossAttackCatalog.luau:58`, `BossAttackService.luau:103-106`); `PerilousCut` (`:100-102`) & `PerilousSweep` (`:103-104`) already exist. | Keep `AzureTail`; add `WingSweep` to `Attacks.Wyrm` as `Kind = "PerilousCut"` (`Arc = 180`, wide radius) or `PerilousSweep` (`Height = 6`) with optional knockback impulse on hit in `BossAttackService.strike`, plus wing-sweep pose in `CreatureMotion.angles`. |
| **(g) Edge / rim hazard** | **Missing** (actively blocked) | `CharacterService.luau:509-510` (`humanoid.Died` -> `Combat.knockOut`); `WorldService.luau:1346-1348`. | Add `OpenRim = true` / `FallKills = true` on `Overworld.Courts.AzureWyrm` & `Gate`: skip solid `AshPerimeter` walls in `BossArenas` (update `Arenas.ready`), and in `WorldService.luau:1346-1348` kill participants who drop below `Floor - 25` (set `Humanoid.Health = 0` or `Characters.KnockOut`) instead of teleporting to `gate.Inside`. |

---

## 5. Skinned Boss Path (`AsuraBoss_AzureWyrm_P1`)

### How Baize P1 and the Titan Are Wired

1. **Template authoring (`tools/qa/BuildBossTemplate.luau:1-162`; `tools/qa/PreSaveAssetCheck.luau:34-38, 83-105`):**
   - Built in Studio Edit mode into `ServerStorage.AsuraAssets.AsuraBoss_<Look>_P1` (Studio-only, not Rojo-mapped).
   - Structure: `Model` containing a hidden non-mesh `RootPart` (holding all `Bone`s), 1+ `MeshPart`s (uploaded `MeshId` + `SurfaceAppearance` with all 4 `*MapContent` URIs validated by `src/server/Services/PbrAssets.luau:5-20`, except `AsuraRole = "Glow"` parts), and 1 `Motor6D` from main `MeshPart` to `RootPart`.
   - Per-MeshPart setup (`BuildBossTemplate.luau:148-156`): `AsuraBone = "HumanoidRootPart"`, `AsuraSkinned = "true"`, and `Attachment` named `AsuraBind` with `CFrame = mesh.CFrame:ToObjectSpace(CFrame.new(0, Config.SoleDrop, 0))` (so the inverse weld lowers the worn skin by `SoleDrop` along actor Y while keeping the template grounded at `SOLE_Y = -3`).
   - Model attributes (`:158-159`): `AsuraSoleDrop = Config.SoleDrop` (recorded for audit; runtime offset is baked into `AsuraBind.CFrame`) and `AsuraOwnsWeapon = Config.OwnsWeapon` (`false` for Baize P1/P2, `true` for Titan P1).
2. **Server attachment (`src/server/Services/PresentationService.luau:57-75` -> `src/server/Services/BossSkin.luau`):**
   - `Skin.resolve` (`:57-70`) resolves `AsuraBoss_<LookKey>_P<phase>` via `CostumeSchema.templates` (`CostumeSchema.luau:67-74`).
   - `bindClone` (`:91-132`) clones & scales by `actor:GetScale()`, reads `template:GetAttribute("AsuraOwnsWeapon") == true`, welds every `AsuraSkinned == "true"` `MeshPart` to `HumanoidRootPart` with `Weld.C0 = bind.CFrame:Inverse()`, skips `RequiredBones` when `anySkinned`, and sets `Template = template.Name`.
   - `Skin.attach` (`:166-247`) tags the skin `"AsuraSkinnedBoss"` (`:199`), sets `AsuraTurnRate = Rigs.TurnRate` (`:218`), sets `OwnsWeapon` (`:217`), hides rig/costume/weapon parts (`:234-243`), and calls `applyBody(actor, template.Name)` (`:23-44`):
   ```lua
   -- src/server/Services/BossSkin.luau:23-29
   local function applyBody(actor: Model, templateName: string)
   	local key = Bodies.ByTemplate[templateName]
   	local current = actor:GetAttribute("AsuraBody")
   	if key == current then return end
   	local archetype = actor:GetAttribute("AsuraArchetype")
   	local bodyKey = key or (if type(archetype) == "string" then archetype else nil)
   ```
   - `applyBody` swaps hurt capsules (`Characters.ScaleEnemy(id, scale, shape)`), resizes `AsuraHull`, and writes `actor:SetAttribute("AsuraBody", key)`.
3. **Client bone animation (`src/client/Controllers/BossBones.luau`, `src/shared/CreatureBones.luau`):**
   - `BossBones` listens to `CollectionService` tag `"AsuraSkinnedBoss"`, looks up `CreatureBones.Maps[skin:GetAttribute("Template")]`, requires **every** listed bone to exist under `skin` (`BossBones.luau:37-39` returns `nil` if even one is missing!), and drives `bone.Transform` from `CreatureMotion.angles` until `AsuraAuthoredMotion == true`.

### Exact Requirements for `AsuraBoss_AzureWyrm_P1`

1. **Studio template (`ServerStorage.AsuraAssets.AsuraBoss_AzureWyrm_P1`):** Run `tools/qa/BuildBossTemplate.luau` with `TemplateName = "AsuraBoss_AzureWyrm_P1"`, `OwnsWeapon = true` (hides held weapon, matching Titan), `SoleDrop` calibrated so lowest claw/belly rests at `y = -3` at scale 1, full 4-map `SurfaceAppearance` on every non-`Glow` `MeshPart`, `AsuraBone = "HumanoidRootPart"`, `AsuraSkinned = "true"`, `AsuraBind` Attachment. Add its `{ Name, Meshes, Bones, OwnsWeapon = true }` entry to `tools/qa/PreSaveAssetCheck.luau:34-38`.
2. **`src/shared/CreatureBones.luau:47-52`:** Add a `dragon()` map and register `AsuraBoss_AzureWyrm_P1 = dragon()` in `Bones.Maps` binding the uploaded rig's exact bone names to `CreatureMotion` roles (`LegFL/FR/HL/HR`, `Neck`, `Jaw`, `Tail1..N`, `WingL`, `WingR`, `WingTipL`, `WingTipR`).
3. **`src/shared/BossBodies.luau:20-100`:** Add `WyrmSculpt` to `Bodies.Shapes` (fitted capsules + `Box` + `Reach` + `Swing`) and `Bodies.Hulls`, and register `AsuraBoss_AzureWyrm_P1 = "WyrmSculpt"` in `Bodies.ByTemplate`.
4. **`src/shared/BossRoster.luau:65-71`:**
   - **Single phase (like Titan):** Add `local wyrm = world.Bosses.AzureWyrm; wyrm.Phases = { wyrm.Phases[1] }` (matching `titan.Phases = { titan.Phases[1] }` at `:70-71`). Check `BossAnimationRules.luau:35` & `LooksSovereigns.luau:114` (`Phases = 2`) and `test_boss_presentation.luau:624` if phase-2 slots are retired.
   - **Weapon:** Change `AzureWyrm`'s weapon in `BossRoster.luau:65` from `"Guandao"` to `"Unarmed"` (matching Baize `:61` and Titan `:62, 69`) so `BossBodies.bodyFight` (`BossBodies.luau:142-146`) applies muzzle standoff and claw reach bonus from `WyrmSculpt`, and no guandao is equipped.

---

## 6. Lighting, Weather & Cloud Deck

### Existing Per-Region / Per-Landmark / Per-Arena Systems

- **Single Lighting owner (`src/client/Controllers/EnvironmentController.luau:92-174`):** Tweens `Lighting`, `CB_Atmosphere`, `CB_ColorCorrection`, `CB_SunRays`, `CB_Bloom`, and swaps `Sky` faces (`applySky` at `:58-72`).
- **Overworld weather & local storm hooks (`src/client/Controllers/WeatherController.luau:187-241`; `src/shared/EnvironmentProfiles.luau:388-511`):**
  - `EnvironmentProfiles.compose` already supports weighted local atmosphere overrides on top of biome + time + weather: `Vesperhold` (`:405-426`, darker overcast storm grade + haze + red cast), `Basin` (`:429-440`), and `Cavern` (`:446-470`).
  - `src/client/Controllers/VesperholdAtmosphere.luau` (owned by `WeatherController`) is a ready-made blueprint for a localized summit storm: fog banks, sky disc, comfort-gated double-flash lightning (`VesperholdFlash` `ColorCorrectionEffect` + sky `BillboardGui` burst + far `PointLight`s + cloud flash), without fighting `EnvironmentController`.
- **Critical fight-mode caveat (`WeatherController.luau:228-241`; `EnvironmentController.luau:125-153`):**
  ```lua
  -- src/client/Controllers/WeatherController.luau:228-230, 239-241
  -- Weather stays out of a fight: the arena look and readability floor belong to the encounter.
  local fighting = type(encounter) == "string" and encounter ~= ""
  precipitation(self, position, if fighting then {} else info.Precip, fighting or covered)
  ...
  function Controller.Profile(self: any, boss: any?): any?
  	return if boss then nil else self.Composed
  end
  ```
  During a boss fight (`AsuraEncounter ~= ""`), `WeatherController` stops precipitation and yields Lighting to `EnvironmentController`'s static keyed profile `Combat:<boss.Region>` (`Combat:MountainAscent` at `EnvironmentProfiles.luau:109` — cool grey daylight `ClockTime = 13.6`), which `test_combat_presentation.luau:42-58` holds above `Profiles.Floor` (`Ambient >= 60`, `OutdoorAmbient >= 95`, `Exposure >= -0.1`, `Density <= 0.34`, `Haze <= 2.2`).
  - **Best hook for a Wyrm summit storm:** (1) Add a `WyrmApex` weight in `Overworld.luau` + `EnvironmentProfiles.compose` + `EnvironmentProfiles.clouds` (for the approach & exploration, mirroring `Vesperhold`); (2) for the live fight, either register a dedicated fight-safe storm controller (mirroring `src/client/Controllers/ShenLakeController.luau`, wired in `src/client/Bootstrap.client.luau:133`, which drives storm particles/wind/sky/audio while keeping Lighting above `Profiles.Floor`), or add a per-boss combat profile override in `EnvironmentProfiles.resolve` that still passes `Profiles.Floor`.

### Cloud Deck / Cloud Sea

- **Overworld volumetric cloud deck (`WeatherController.luau:206-216`; `EnvironmentProfiles.luau:478-511`):** One `Instance.new("Clouds")` (`OverworldClouds`) parented to `workspace.Terrain`. `MountainAscent` base is `Cover = 0.72, Density = 0.52`; `Vesperhold` storm override pushes to `Cover <= 0.98, Density = 0.82, Color = (88, 90, 99)`. Roblox's `Terrain.Clouds` renders in the sky dome and has **no configurable world Y**.
- **Physical "CloudSea" at a world Y:** Exists **only under the Sanctuary lobby** (`src/server/Services/SanctuaryHorizon.luau:69-95`), built from non-colliding `RollingCloud` `ParticleEmitter` banks at `Origin.Y - 100` to `Origin.Y - 78` (`Y = 500..522`, since `SANCTUARY_ORIGIN.Y = 600` at `WorldDefinitions.luau:260`).
- **Overworld / `MountainAscent` cloud sea at a world Y:** **not found**. A ring of cloud banks below the Wyrm apex rim (e.g. `Y = Floor - 80..-100`) would need to be added using the same non-colliding `ParticleEmitter` pattern (budget-capped and comfort-scaled).
