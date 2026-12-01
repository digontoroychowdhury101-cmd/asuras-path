# Client Audio Hooks Map

Read-only map of client audio hook points in `C:\Users\disha\AsurasPath`. None of the proposed sound keys (`EnemyDefeat`, `PlayerHurt`, `Heartbeat`, `AnvilHammer`, `ForgeInterior`) exist in `src/shared/PresentationAssets.luau` or client controllers yet.

---

## 1. Enemy Death / KO (`EnemyDefeat` SFX)

- **Event kind:** `"KO"` (`Combat.EventCodes.KO = 15`, `src/simulation/CombatRules.luau:274`). Server emits `"KO"` with `Source = killerId` (or `0` for external/forced KO) and `Target = fallenId` (`src/simulation/CombatRules.luau:797, 893, 1224, 1412, 1482, 1518, 1530`), then broadcasts batches via `StateSnapshots` (`src/server/CharacterService.luau:1512-1537`).
- **Dispatcher:** `WorldStateController` listens on `StateSnapshots.OnClientEvent` (`src/client/Controllers/WorldStateController.luau:185-188`), decodes `Combat.EventNames[item.k]` inside `Controller.Receive` (`src/client/Controllers/WorldStateController.luau:344-359`), and invokes `state:OnEvent(...)` subscribers (`src/client/Controllers/WorldStateController.luau:405-407`).
- **Primary audio controller:** `GameFeelController` subscribes via `state:OnEvent` (`src/client/Controllers/GameFeelController.luau:19`) into `Controller.OnEvent` (`src/client/Controllers/GameFeelController.luau:23-56`). It already resolves `target = self.State:Get(event.Target)` and `point` within 70 studs (`:24-26`) and owns combat `Audio.at(...)` calls (`:34, 38, 41, 47, 52`), then calls `self.Feedback:Event(event, direction)` (`:55`, where `src/client/Controllers/CombatFeedback.luau:28, 102` applies a `KO = 0.6` camera impulse). There is no `kind == "KO"` branch in `GameFeelController.OnEvent` today; an `EnemyDefeat` SFX belongs there (`kind == "KO"` with `target and target.Kind == "Enemy"`, optionally checking `event.Source == own.Id` if restricted to local-player kills).
- **Other client controllers observing enemy death:**
  - `CombatHud` (`src/client/Controllers/CombatHud.luau:39-42`) -> `CombatCallouts.event` (`src/client/Controllers/CombatCallouts.luau:115-116`) displays `"DEFEATED"` when `event.Kind == "KO" and mine` (`event.Source == own and event.Target ~= own`).
  - `EnemyDissolve` (`src/client/Controllers/EnemyDissolve.luau:76-87`, owned and updated by `GameFeelController` at `src/client/Controllers/GameFeelController.luau:17, 78`) detects any fallen enemy via `entity.Kind == "Enemy"` and `model:GetAttribute("AsuraDissolve") ~= nil` (set server-side in `settleCorpse` at `src/server/CharacterService.luau:1430, 1457-1461`).
  - Boss encounters also receive cue `"BossDefeated"` in `InterfaceController.OnCue` (`src/client/Controllers/InterfaceController.luau:1188-1215`, which plays UI chimes via `HudKit.cue` at `:1203-1204`) and `SanguineDispatch.cue` (`src/client/Controllers/SanguineDispatch.luau:43`).
  - `InterfaceController.OnEvent` (`src/client/Controllers/InterfaceController.luau:1113`) and `SanguineDispatch.event` (`src/client/Controllers/SanguineDispatch.luau:15`) only handle `"KO"` when `event.Target == LocalId` (local player death), not enemies.

```luau
-- src/client/Controllers/CombatCallouts.luau:115-116
	elseif event.Kind == "KO" and mine then
		shout(view, "DEFEATED", C.Ivory, 34)
```

---

## 2. Local Player Took Damage (`PlayerHurt` SFX)

- **Authoritative combat-damage events (`state:OnEvent`):** Delivered through `WorldStateController.Receive` (`src/client/Controllers/WorldStateController.luau:344-359`) with `event.Target == own.Id` (or `self.State.LocalId`). Combat damage kinds are `"Hit"`, `"CounterHit"`, `"Armored"`, `"BleedProc"`, and `"Deathblow"` (emitted for melee hits, spell hits/burn ticks via `Characters.ApplyArea` -> `Combat.applyArea`, and boss attacks in `src/simulation/CombatRules.luau:1220, 1294, 1470, 1476-1477`; `"Block"` can also carry non-zero chip damage in `event.Value` at `:1216, 1427`).
- **Primary audio hook (`GameFeelController`):** `src/client/Controllers/GameFeelController.luau:42-54` handles `Hit`, `CounterHit`, `Armored`, `BleedProc`, and `Deathblow` for all actors within 70 studs and plays impact SFX, but does not yet check `event.Target == own.Id`. Adding an `if event.Target == own.Id` check inside that branch is the direct hook for a local `PlayerHurt` SFX.
- **Existing local-target checks:**
  - `CombatFeedback.Event` (`src/client/Controllers/CombatFeedback.luau:94-103`, called from `GameFeelController.luau:55`) scales camera impulse by `event.Target == id` at `:102`.
  - `CombatCallouts.event` (`src/client/Controllers/CombatCallouts.luau:12, 97-105`) computes `onMe = event.Target == own and event.Source ~= own` and checks `DAMAGE_KINDS` (`Hit`, `CounterHit`, `BleedProc`, `Deathblow`; excludes `Armored`).
- **Eventless damage caveat (snapshot delta):** `Combat.applyExternalDamage` (`src/simulation/CombatRules.luau:1513-1521`, falls/hazards) and weapon-infusion burn DoT (`src/simulation/CombatRules.luau:891-893`) reduce `ActiveHP` without emitting a `"Hit"` event (only `"KO"` if fatal). The only existing client code that detects damage via snapshot HP delta is `DialogueController` (`src/client/Controllers/DialogueController.luau:55-61`, `RunService.Heartbeat`, active only while dialogue is open). If `PlayerHurt` must also cover environmental/burn damage, track `own.Snapshot.ActiveHP < lastHp` in addition to `GameFeelController.OnEvent`.

```luau
-- src/client/Controllers/CombatCallouts.luau:97-98, 101
	local mine, onMe = event.Source == own and event.Target ~= own, event.Target == own and event.Source ~= own
	if not mine and not onMe then return nil end
	if DAMAGE_KINDS[event.Kind] then
```

---

## 3. Local Player Current and Max Health Reads (Low-Health Heartbeat < ~25%)

- **On-change decode (`WorldStateController`):** `WorldStateController.Track` (`src/client/Controllers/WorldStateController.luau:278-295`) connects `model:GetAttributeChangedSignal("AsuraState"):Connect(decode)` (`:295`), unpacking `ActiveHP`, `MaxHP`, `PermanentDeficit`, `RecoverableHP`, and `State` into `entity.Snapshot` (previous sample stored in `entity.Previous` at `:285`). No dedicated health-changed signal exists on `WorldStateController`; consumers call `state:OwnSnapshot()` (`:374-377`) or read `own.Snapshot`. No client controller reads `Humanoid.Health` / `Humanoid.MaxHealth` for vitals (`CoreGuiPolicy.luau:10, 21` disables Roblox's default health bar).
- **Per-frame reads (driven by `RunService:BindToRenderStep` in `src/client/Bootstrap.client.luau:225-249`):**
  - **Primary vitals read (`InterfaceController`):** `Controller.Update` (`src/client/Controllers/InterfaceController.luau:1340-1343`) calls `Controller.UpdateVitals` (`src/client/Controllers/InterfaceController.luau:1261-1281`) every render frame, reading `snapshot.MaxHP`, `snapshot.PermanentDeficit`, and `snapshot.ActiveHP` (`:1262-1265, 1278`) and passing `snapshot` to `VitalsTags.update` (`src/client/Controllers/VitalsTags.luau:51-61`).
  - **Audio-loop owner (`SoundscapeController`):** `Controller.Update` (`src/client/Controllers/SoundscapeController.luau:185-236`, throttled to `0.15s` at `:187`) already retrieves `own = self.State:Own()` (`:189`), checks `own.Snapshot.State ~= "KO"` (`:227`), and manages looped non-positional sounds via `setLoop(self, key, enabled, gain)` (`:60-78`) with automatic cleanup on missing character (`:193-194`) and `Destroy` (`:242-243`). It does not read `ActiveHP` or `MaxHP` today, but reading `own.Snapshot.ActiveHP` / `math.max(own.Snapshot.MaxHP, 1)` (or effective max `math.max(own.Snapshot.MaxHP - own.Snapshot.PermanentDeficit, 1)`) while `active` (`State ~= "KO"`) inside `SoundscapeController.Update` is the cleanest fit for a looped low-health heartbeat.
  - **Other local-snapshot readers:** `DialogueController` (`src/client/Controllers/DialogueController.luau:56-61`) reads `own.ActiveHP` on `Heartbeat` while dialogue is open (does not read `MaxHP`); `CombatFeedback.Update` (`src/client/Controllers/CombatFeedback.luau:111-121`) reads `OwnSnapshot()` per frame for `State ~= "KO"` and `Injuries` only.

```luau
-- src/client/Controllers/InterfaceController.luau:1262-1264
	local maxHP = math.max(snapshot.MaxHP, 1)
	local deficit = math.clamp(snapshot.PermanentDeficit / maxHP, 0, 1)
	local active = math.clamp(snapshot.ActiveHP / maxHP, 0, 1 - deficit)
```

---

## 4. `GameFeelController.luau` Contact Branches & `StanceBreak` vs. `Block`

In `src/client/Controllers/GameFeelController.luau` (`Controller.OnEvent`, `:23-56`):

- **`DeflectSpark` (`:35-38`):** `elseif kind=="DeflectSpark" then` — spawns spark burst (`:36`) and ring (`:37`), plays `Audio.at("Clash", point, 0.85)` and `Audio.at("ParryBass", point, 0.65)` (`:38`).
- **`Block`, `GuardBreak`, `StanceBreak` (`:39-41`):** Combined in one branch (`elseif kind=="Block" or kind=="GuardBreak" or kind=="StanceBreak" then`). Spawns burst (`12` particles for `Block`, `30` otherwise, `:40`) and plays `Audio.at("Clash", point, if kind=="Block" then 0.5 else 0.9)` (`:41`).
- **Armoured vs. flesh hits (`:42-54`):** Outer branch `elseif kind=="Hit" or kind=="CounterHit" or kind=="Armored" or kind=="BleedProc" or kind=="Deathblow" then` (`:42`), checking `stone` (`weapon=="CalamityBoneCleaver"` or `ColossalWarhammer` child, `:43-44`):
  - **Armoured / stone / unarmed (`:45-47`):** `if stone or weapon=="Unarmed" or kind=="Armored" then` — spark burst (`:46`) and `Audio.at(if stone then "GithubHeavyImpact" elseif kind=="Armored" then "Clash" else "GithubLightImpact", point, 0.75)` (`:47`).
  - **Flesh (`:48-53`):** `else` — blood VFX (`self.Vfx:blood(...)`) and `Audio.at("Flesh", point, 0.7)` (`:52`).
- **Can a `StanceBreak` be told apart from a `Block` today?**
  - **In event data (`event.Kind`): Yes.** They are distinct event kinds (`Block` = 2 vs. `StanceBreak` = 7 in `src/simulation/CombatRules.luau:261, 266`), and `GameFeelController.luau:40-41` already branches on `if kind=="Block"` for particle count and gain (likewise `CombatFeedback.luau:15, 22, 26, 33`, `CombatCallouts.luau:106, 113`, and `InterfaceController.luau:1116` handle them distinctly).
  - **In the audio asset played by `GameFeelController`: No.** Both `Block` and `StanceBreak` (plus `GuardBreak`) play the same `"Clash"` sound key at `:41`, differing only in volume (`0.5` vs. `0.9`). Splitting `kind == "StanceBreak"` onto its own SFX key requires only branching on `kind` at `:39-41`.

```luau
-- src/client/Controllers/GameFeelController.luau:39-41
 elseif kind=="Block" or kind=="GuardBreak" or kind=="StanceBreak" then
  self.Vfx:burst(point,-direction,Color3.fromRGB(247,196,127),if kind=="Block" then 12 else 30,34)
  Audio.at("Clash",point,if kind=="Block" then 0.5 else 0.9)
```

---

## 5. `Characters.Cue("WeaponReinforced", ...)` Server-to-Client Flow (`AnvilHammer` SFX)

- **Path correction:** `src/server/Services/ForgeService.luau` was **not found**. The actual file is `src/server/ForgeService.luau`, where `Forge.Upgrade` (`:24-35`) calls `Characters.Cue("WeaponReinforced", id, { weapon = weapon, level = reached })` at `src/server/ForgeService.luau:33` (`Characters` is `src/server/CharacterService.luau`, required at `:7`).
- **Transport to client:**
  1. `Service.Cue` (`src/server/CharacterService.luau:2055-2057`) broadcasts to all clients over `ReplicatedStorage.AsurasPath.Net.StateSnapshots` (`eventRemote`, `src/server/CharacterService.luau:204-206`): `eventRemote:FireAllClients({ v = PROTOCOL_TAG, t = simTime, cue = kind, s = sourceId, d = payload })`.
  2. `WorldStateController.new` (`src/client/Controllers/WorldStateController.luau:185-188`) receives `StateSnapshots.OnClientEvent` and passes the payload to `Controller.Receive` (`src/client/Controllers/WorldStateController.luau:327-340`). When `type(payload.cue) == "string"`, it fires `self.CueListeners` (`state:OnCue`, `:409-411`) with `{ Kind = "WeaponReinforced", Source = payload.s, Data = payload.d, Time = time }`.
- **Client handler:** The **only** client handler for `"WeaponReinforced"` is `InterfaceController.OnCue` (`src/client/Controllers/InterfaceController.luau:714-716, 1241-1243`), gated on `cue.Source == own`, which shows the `"WEAPON REINFORCED"` banner. `InterfaceController.luau:38` already requires `SpatialAudio` as `Audio` (used at `:748`), so `AnvilHammer` can be played directly inside `:1241-1243` for the upgrading player (or in `GameFeelController.OnCue` at `src/client/Controllers/GameFeelController.luau:57-73` if nearby players should also hear it positionally at Gao's forge).

```luau
-- src/client/Controllers/InterfaceController.luau:1241-1243
	elseif cue.Kind == "WeaponReinforced" and cue.Source == own then
		local weapon = tostring(data.weapon or "")
		self:ShowBanner("WEAPON REINFORCED", string.format("%s  +%d", WEAPON_NAME[weapon] or weapon, tonumber(data.level) or 0), 2.6)
```

---

## 6. `SoundscapeController.luau` Proximity Loops (`VesperTorch` Pattern & `ForgeInterior`)

- **How `setLoop` works (`src/client/Controllers/SoundscapeController.luau:60-78`):** Signature is `setLoop(self, key: string, enabled: boolean, gain: number, at: Vector3?, min: number?, max: number?)`.
  - `enabled == false`: fades out and destroys `self.EnvironmentLoops[key]` via `stop(sound)` (`:49-53, 62-66`).
  - `enabled == true` and inactive: creates a looped sound with `Audio.at(key, at, gain, true)` when `at` is supplied (positional part in `workspace`, `src/client/Controllers/SpatialAudio.luau:131-140`) or `Audio.play(key, SoundService, gain, true)` when `at == nil` (`:67-69`), then sets `RollOffMinDistance = min or 7` and `RollOffMaxDistance = max` when `max` is provided (`:70-73`).
  - `enabled == true` and already active with `at`: updates `source.Position = at` (`:74-77`) so a moving/nearest emitter reuses one `Sound`.
- **The `VesperTorch` proximity pattern:**
  - Precomputes emitter positions at module load (`src/client/Controllers/SoundscapeController.luau:32-37`) and selects the nearest within 45 studs via `nearestTorch(position)` (`:92-99`).
  - Inside `updateEnvironment` (`:112-178`, invoked every `0.15s` by `Controller.Update` at `:187, 216`), resolves `torch` and calls `setLoop(self, "VesperTorch", torch ~= nil, 0.34, torch, 6, 45)` (`:146-147`).
  - Fixed single-point proximity loops in `updateEnvironment` use a module-level `Vector3` constant (`nearIce`, `ravineSound`, `crypt` at `:38-42`) with a direct distance check in `setLoop` (`VesperCryptDrips` at `:148`, `BasinRibbons` at `:157`, `BasinChimes` at `:160`, `AmberfallRoar` at `:161`).
- **Where `ForgeInterior` at Gao's forge `(-86, 603, 899)` goes:**
  - Confirming coordinates & region: `(-86, 603, 899)` matches `Catalog.NPCs.Gao` (`src/shared/NarrativeCatalog.luau:12`) inside `World.Sanctuary.Loggia` (`src/shared/WorldDefinitions.luau:228`), for which `World.regionAt(-86, 603, 899)` returns `"Sanctuary"` (`src/shared/WorldDefinitions.luau:239-243, 688-695`; read into `region` at `src/client/Controllers/SoundscapeController.luau:198`).
  - Add a module-level constant alongside `:38-42` (e.g., `local forge = Vector3.new(-86, 603, 899)`).
  - Add a single-point proximity `setLoop` call inside `updateEnvironment` (`src/client/Controllers/SoundscapeController.luau:112-178`, e.g., after `:172`), following the `VesperCryptDrips` line (`:148`): `setLoop(self, "ForgeInterior", region == "Sanctuary" and (position - forge).Magnitude < max, gain, forge, min, max)`. `Controller.Update` (`:193-194`) and `Controller.Destroy` (`:242-243`) will automatically fade and clean it up via `self.EnvironmentLoops`.

```luau
-- src/client/Controllers/SoundscapeController.luau:146-148
	local torch = if ridgeWeight > 0 then nearestTorch(position) else nil
	setLoop(self, "VesperTorch", torch ~= nil, 0.34, torch, 6, 45)
	setLoop(self, "VesperCryptDrips", region == "Snowfields" and (position - crypt).Magnitude < 60, 0.48, crypt, 8, 60)
```
