# Vertical Slice Integration Map: "The Bell With No Tongue"

Read-only codebase map for implementing `story.md` section 4 (`outputs/research/asuras-path-development/story.md:109-175`). Exact `file:line` citations; no repo files were modified.

## 1. `src/server/Services/WorldService.luau`

- **Where a mob kill is credited:** `onEvent(event, _point)` (`src/server/Services/WorldService.luau:1206-1234`) handles `event.Kind == "KO"`. Non-player KOs look up the victim agent at `:1217`, skip zero-essence mobs (Sparring Phantom) at `:1218`, resolve `killer = sessions[event.Source]` at `:1219-1220`, and credit mastery XP (`30` mob / `250` boss), `killer.PendingOre += 1`, and (for `agent.Kind == "Mob"`) `killer.Unbanked += agent.Essence` plus `AsuraUnbanked` at `:1221-1231`. Miniboss one-time rewards follow at `:1232-1233`.
- **Spawn id (`"Fo01_A"`) availability:** **Yes.** `AI.GetAgent(event.Target)` (`src/server/Services/AIService.luau:39, 1213-1219`) returns `{ Kind, Definition, SpawnId, Region, Essence }`, where `agent.SpawnId` is set to `"Fo01_A"` at spawn (`AIService.luau:994` from `WorldDefinitions.luau:662-665`). On `"KO"`, `AIService` only transitions mode to `"Dead"` (`AIService.luau:1300-1301`) and `CharacterService` holds the corpse until `Settings.Respawn.EnemyCorpseTime` (`src/server/CharacterService.luau:1457-1464`), so `agent.SpawnId` is live at `WorldService.luau:1217`.
- **How `p.souls.world.story` reaches the client:** `publish(s)` (`WorldService.luau:215-267`) reads `record = souls(s.UserId)` (`profile.souls`, `:157-160`), collects truthy keys from `record.world.story or {}`, sorts them, and replicates a comma-separated string on the `Player` via `AsuraStory` (`:257-262`). `publish(s)` runs on `onPlayerAdded` (`:1257`), `onCharacterSpawned` (`:1277`), after `processQueue` commits (`:296`), on boss/miniboss rewards (`:1003, 1193`), and via `WorldService.Refresh`.
- **What `World.Refresh` does:** `WorldService.Refresh(userId)` (`WorldService.luau:1535-1537`) looks up the player's `Session` and calls `publish(s)` to re-mirror all `Asura*` attributes immediately. `DialogueActions.refresh` (`src/server/Services/DialogueActions.luau:76-77`) calls it after profile transactions.

Excerpt (`WorldService.luau:1217, 262, 1536`):
```luau
 local agent = AI.GetAgent(event.Target)
		player:SetAttribute("AsuraStory", table.concat(story, ","))
 local s=session(userId);if s then publish(s) end
```

## 2. `src/client/Controllers/ObjectiveController.luau`

- **How `Facts.Story` is filled:** `Controller:Facts()` (`src/client/Controllers/ObjectiveController.luau:91-122`) reads the replicated `AsuraStory` player attribute at `:120` and parses it with `Objectives.parseAltars` (`src/shared/Objectives.luau:74-82`), which splits on `[^,]+` into a `{ [string]: boolean }` set (empty table if nil or non-string).
- **How often objectives re-resolve:** `src/client/Bootstrap.client.luau:225, 240` calls `objective:Update(frame)` every render frame (`BindToRenderStep`), and `Controller:Update` (`ObjectiveController.luau:146-157`) throttles `Objectives.resolve(self:Facts())` by `REFRESH = 0.2` s (`:23, 149-154`) — i.e., **every 0.2 s (5 Hz)**. Any server cue handled in `state:OnCue` (`:74-87`) sets `self.Elapsed = REFRESH` (`:86`), forcing re-resolution on the next frame.

Excerpt (`ObjectiveController.luau:23, 120, 154`):
```luau
local REFRESH = 0.2
		Story = Objectives.parseAltars(player:GetAttribute("AsuraStory")),
	local objective = Objectives.resolve(self:Facts())
```

## 3. `src/shared/Overworld.luau`

- **Encounter group `Fo01` and member `Fo01_A`:** Built by local helper `group(id, region, edge, spawns)` (`src/shared/Overworld.luau:160-166`) inside `Overworld.Encounters.Groups[1]` (`Overworld.luau:173-174`).
  - Group table fields: `Id = "Fo01"`, `Region = "Forest"`, `Edge = "Altar_MonasteryGate>Altar_BellTerrace"`, `Spawns = { ... }`.
  - Member `Fo01_A` (`Spawns[1]`): `Id = "Fo01_A"`, `Mob = "CorruptWanderingMonk"`, `Region = "Forest"`, `X = -2540`, `Z = -1606`, `Y = 83.8`, `Yaw = 263`, `Radius = 5`, `Group = "Fo01"`.
  - Flattened into `Overworld.EncounterSpots` (`Overworld.luau:215-220`) as `{ Spawn = "Fo01_A", Mob = "CorruptWanderingMonk", Region = "Forest", Placement = { X = -2540, Y = 83.8, Z = -1606, Yaw = 263 }, Radius = 5 }`. `src/shared/WorldDefinitions.luau:662-665` spawns each spot at floor `p.Y + 2` because written terrain voxels surface ~2 studs above `heightAt` (`Overworld.luau:138-139, 153-154`).
- **Ground height helper:** `Overworld.heightAt(x: number, z: number): number` (`Overworld.luau:1371-1374`), returning the first value (`h`) of `Overworld.sampleAt(x, z)`. Companion `Overworld.surfaceAt(x, z)` (`:1494-1499`) returns `(h, material, slope)`.

Excerpt (`Overworld.luau:174, 1372-1373`):
```luau
		group("Fo01", "Forest", "Altar_MonasteryGate>Altar_BellTerrace", { { "Fo01_A", "CorruptWanderingMonk", -2540, -1606, 83.8, 263, 5 } }),
function Overworld.heightAt(x: number, z: number): number
	return (Overworld.sampleAt(x, z))
```

## 4. `src/server/Services/AIService.luau`

- **How mobs are spawned per region:** `WorldService.Start()` (`src/server/Services/WorldService.luau:1490-1498`) spawns a background task that iterates `World.RegionOrder` and `World.spawnsIn(id)`, calling `AI.SpawnMob(entry.Id)` for each spawn. `AIService.SpawnMob(spawnId)` (`src/server/Services/AIService.luau:960-1002`) waits up to `GROUND_TIMEOUT = 300` s for `Map_Overworld`'s `SiteReady_Spawn_<spawnId>` attribute (`awaitGround`, `:941-958`), skips if already alive in `spawnAgents`, creates the enemy via `Characters.SpawnEnemy`, registers `newAgent(...)` with `agent.SpawnId = spawnId` (`:994`), and maps `spawnAgents[spawnId] = id` (`:1000`).
- **How a dead mob respawns:** There is no timed respawn. `CharacterService.luau:1457-1464` removes a KO'd mob's corpse after `Settings.Respawn.EnemyCorpseTime`, triggering `AIService`'s `onRemoved` (`AIService.luau:1323-1338`) to clear `agents[id]` and `spawnAgents[spawnId]`. Dead mobs respawn only via `AIService.RespawnRegion(region, skipEngaged, freed)` (`AIService.luau:1027-1048`): for every `World.Spawns` entry in `region`, living non-engaged mobs call `AIService.ResetMob` (`:1004-1021`), while KO or missing mobs are despawned if present and recreated with `AIService.SpawnMob(entry.Id)` (`:1039-1045`). `WorldService` calls `AI.RespawnRegion` on **altar rest** (`WorldService.luau:737`, `AI.RespawnRegion(altar.Region, true)`) and after **player death delay** (`WorldService.luau:681-686`, `AI.RespawnRegion(altar.Region, true, s.UserId)`).
- **What `AI.IsHunting` checks:** `AIService.IsHunting(playerId)` (`AIService.luau:1232-1239`) returns `true` if any live `agent` has `agent.Target == playerId` and `agent.Mode` is `"Engage"`, `"Combat"`, or `"Cinematic"` (ignoring `"Alert"`, `"Return"`, `"StanceBroken"`, and `"Dead"`). Used to block altar rest (`WorldService.luau:715`), altar travel (`:816`), NPC dialogue/summon/lore reading (`src/server/Services/DialogueService.luau:28, 49, 62, 80`), and colosseum actions (`src/server/Services/ColosseumService.luau:412`).

Excerpt (`AIService.luau:1232-1234`):
```luau
function AIService.IsHunting(playerId: number): boolean
	for _, agent in agents do
		if agent.Target == playerId and (agent.Mode == "Engage" or agent.Mode == "Combat" or agent.Mode == "Cinematic") then
```

## 5. Streaming

- **Is `Workspace.StreamingEnabled` on?** **Yes.** `default.project.json:15-19` sets `StreamingEnabled = true`, `StreamOutBehavior = "Opportunistic"`, `StreamingIntegrityMode = "PauseOutsideLoadedArea"`, `StreamingMinRadius = 128`, and `StreamingTargetRadius = 1024` (checked at startup in `src/server/Services/EnvironmentService.luau:63-66`).
- **How existing world props handle this (`NarrativeWorld` et al.):** `src/server/Services/NarrativeWorld.luau:16-39` sets **no** `ModelStreamingMode`. `JadeCataclysm` is a plain `Folder` (`:17`), lore stones are anchored `Part`s directly under it (`:31`) with `ProximityPrompt` (`MaxActivationDistance = 12`) parented to `stone` (`:11-15, 36`), and NPCs from `CastFigures.statue` (`src/server/Services/CastFigures.luau:24-49`) are `Model`s with default streaming mode. `src/server/Services/LootWorld.luau:21-32` (`WorldDiscoveryCaches` `Folder` + anchored `Part` chests) and `WorldService.luau:485-538` (`IncenseAltar_<id>` `Model`) likewise set no streaming mode.
- **What keeps a server-built `ProximityPrompt` at `Fo01` from being streamed out:**
  - Under `Opportunistic` stream-out, **nothing** prevents a plain `Folder`-parented `Part` from streaming out while the player is far away. It still works at the site because the server retains the `Part`, `ProximityPrompt`, and `Triggered` connection, and Roblox streams them back in once the player enters `StreamingMinRadius` (128) / `StreamingTargetRadius` (1024) — well before the 12-stud prompt range. (`src/client/Controllers/WaypointMarker.luau:36-37` locates `{ Kind = "Point" }` targets by raw coordinates, so objective guidance does not need the prop streamed in.)
  - To guarantee a multi-part `Fo01` bell rack + prompt never loads piecemeal or streams out, place them inside a `Model` and set `ModelStreamingMode`: `Enum.ModelStreamingMode.Atomic` (all parts + prompt stream together, as in `SliceDressingService.luau:396`, `BiomeDressingService.luau:448`, `LandmarkWorld.luau:1093`) or `Enum.ModelStreamingMode.Persistent` (never streams out, as in `SanctuaryService.luau:394-396`, `SliceDressingService.luau:410`, `BiomeDressingService.luau:440`, `OverworldService.luau:203, 213`, `GothicCitadel.luau:75, 206, 345`).

Excerpt (`default.project.json:15-16, 18`):
```json
        "StreamOutBehavior": "Opportunistic",
        "StreamingEnabled": true,
        "StreamingMinRadius": 128,
```

## 6. Existing Bell Assets

### Direct candidates for a roadside bell rack / hanging bell

| Name | Source | Asset ID | Mesh ID(s) | Size (X × Y × Z studs) | Notes |
|---|---|---|---|---|---|
| `Amber_Bell_Cluster` | `src/shared/AmberfallKitRegistry.luau:34-39`, `assets/AMBERFALL_KIT_UPLOADED.json:325, 2027`, `src/shared/BiomeDressing.luau:175` | `rbxassetid://124972834167251` | `__Bronze`: `87519318389435`, `__Cloth`: `94010406379559`, `__Roof`: `88678733509948`, `__Stone`: `103746344893819`, `__Timber`: `112658286579251` | `11.24 × 12.32 × 3.73` | Multi-bell roofed timber arch with cloth ties |
| `Amber_Bell_Post` | `src/shared/AmberfallKitRegistry.luau:41-46`, `assets/AMBERFALL_KIT_UPLOADED.json:332, 2104`, `src/shared/BiomeDressing.luau:165` | `rbxassetid://103610614249609` | `__Bronze`: `87610069404154`, `__Cloth`: `81146093258773`, `__Roof`: `121832757132050`, `__Stone`: `96756301285560`, `__Timber`: `113639923816188` | `5.91 × 12.02 × 3.48` | Single roadside bell post with roof & cloth |
| `Foundry_Bell` | `assets/FOUNDRY_KIT_UPLOADED.json:10-28`, `default.project.json:859-860` (`ServerStorage/AsuraFoundryKit`), `src/server/Services/BambooFoundry.luau:166` | `rbxassetid://108714581351373` | `rbxassetid://91122780225828` | `6.95 × 9.67 × 6.95` | Standalone bronze bell mesh (16,648 tris), scalable |
| `Foundry_BellMould` | `assets/FOUNDRY_KIT_UPLOADED.json:86-104`, `BambooFoundry.luau:115-116` | `rbxassetid://107349796085159` | `rbxassetid://91535578276229` | `7.70 × 7.42 × 11.40` | Split bell casting mould (4,678 tris) |

### Other Bell-named kit models & sub-meshes

Note: `Bell_*` in `BellwoodKitRegistry` / `SliceKitRegistry` and `Bellwood_*` in `LandmarkKitRegistry` use `Bell`/`Bellwood` as a biome prefix; pieces with a `__Bronze` sub-mesh or explicit `Bells` sub-mesh are listed below (sizes from `src/shared/SliceDressing.luau:46-67, 161-174`).

| Name | Source | Asset ID | `__Bronze` / `Bells` MeshId | Size (X × Y × Z studs) |
|---|---|---|---|---|
| `Bell_Shrine_Roadside` | `BellwoodKitRegistry.luau:62-66`, `SliceDressing.luau:165` | `rbxassetid://113327166276033` | `rbxassetid://78128614772237` | `9.2 × 9.9 × 11.7` |
| `Bell_Grave_A` | `BellwoodKitRegistry.luau:20-24`, `SliceDressing.luau:166` | `rbxassetid://125622149809910` | `rbxassetid://122667341784976` | `5.3 × 6.2 × 4.0` |
| `Bell_Grave_B` | `BellwoodKitRegistry.luau:26-29`, `SliceDressing.luau:167` | `rbxassetid://131037235026663` | `rbxassetid://117311749925874` | `5.3 × 4.2 × 3.9` |
| `Bell_Grave_C` | `BellwoodKitRegistry.luau:31-34`, `SliceDressing.luau:168` | `rbxassetid://94795816825169` | `rbxassetid://126042729411239` | `5.2 × 6.1 × 4.2` |
| `Bell_Tower_Broken` | `SliceKitRegistry.luau:25-28`, `SliceDressing.luau:53-57` | `rbxassetid://100308759094920` | `rbxassetid://111550103648342` | `29 × 29.6 × 29` |
| `Bell_Tower_Ruined` | `BellwoodKitRegistry.luau:92-100`, `SliceDressing.luau:174` | `rbxassetid://123178481788418` | `rbxassetid://103294968715199` | `53.8 × 76.7 × 52.9` |
| `Bell_Terrace_Pavilion` | `SliceKitRegistry.luau:11-15`, `SliceDressing.luau:46-52` | `rbxassetid://91707596872913` | `rbxassetid://84522974548544` | `66.7 × 89.2 × 67.3` |
| `Bell_Timber_Gate` | `SliceKitRegistry.luau:20-23`, `SliceDressing.luau:58-62` | `rbxassetid://127320223590675` | `rbxassetid://136840307969641` | `19 × 17.6 × 3.2` |
| `Bell_Timber_Gate_Side` | `BellwoodKitRegistry.luau:87-90`, `SliceDressing.luau:161` | `rbxassetid://84387299204165` | `rbxassetid://97803589085524` | `10 × 10.5 × 3.6` |
| `Bell_Lantern_Post` | `SliceKitRegistry.luau:3-6`, `SliceDressing.luau:63-67` | `rbxassetid://125402338623521` | `rbxassetid://105375408076143` | `4.1 × 10.6 × 4.1` |
| `Bell_Fence_Post` | `BellwoodKitRegistry.luau:12-15`, `SliceDressing.luau:164` | `rbxassetid://90221857312901` | `rbxassetid://115630553177606` | `2.6 × 6.6 × 2.3` |
| `Bell_Signpost_A` | `BellwoodKitRegistry.luau:68-71`, `SliceDressing.luau:171` | `rbxassetid://121915190506566` | `rbxassetid://123485644671707` | `6.5 × 9.4 × 2.5` |
| `Bell_Signpost_B` | `BellwoodKitRegistry.luau:73-76`, `SliceDressing.luau:172` | `rbxassetid://95290670258834` | `rbxassetid://92108528986085` | `4.8 × 5.5 × 3.0` |
| `Bell_Well` | `BellwoodKitRegistry.luau:102-106`, `SliceDressing.luau:173` | `rbxassetid://140652568551044` | `rbxassetid://117587043477872` | `9.9 × 12.5 × 8.6` |
| `Amberfall_CliffMonastery__Bells` / `__Bells_2` | `LandmarkKitRegistry.luau:28-29`, `assets/LANDMARK_KIT_UPLOADED.json:11495-11524` | `rbxassetid://87320159616605` | `108711187083395` / `133796140550997` | Not recorded in registry/JSON |

Remaining `Bell_*` entries in `BellwoodKitRegistry` / `SliceKitRegistry` (`Edging_*`, `Fence_Picket/Rail`, `Paving_*`, `Prayer_Flags_*`, `Retain_Wall_*`, `Stair_*`, `Terrace_Wall`) and `Bellwood_*` in `LandmarkKitRegistry` are non-bell biome architecture. No bell entries exist in `AshenKitRegistry`, `BellwoodFarKitRegistry`, `FrostmereKitRegistry`, `HeroKitRegistry`, `SaltreachKitRegistry`, `VesperholdKitRegistry`, or `LOBBY_KIT_UPLOADED.json`.

### Procedural primitive bells in `src/server/Services`

- `src/server/Services/BambooDressing.luau:190-191`: `ShrineBell` — `Ball` Part, `1.6 × 2 × 1.6` studs.
- `src/server/Services/MonasteryLandmarks.luau:40-63`: `BellTower` + `FallenBell` — `Cylinder` Parts (`Body` `7 × 7 × 7`, `Lip` `1.2 × 8.6 × 8.6`, `Crown` `1.4 × 3 × 3`, four `Band`s `0.3 × 7.3 × 7.3`).
- `src/server/Services/OverworldService.luau:128-135`: `BrokenBellTower` — `BellFrame` `22 × 2 × 3`, `Cylinder` `Bell` `10 × 9 × 9`.
- `src/server/Services/PagodaDressing.luau:88-94`: `BellFrame` `12 × 1 × 1`, `BellPost` `1 × 16 × 1`, `Cylinder` `GreatBell` `6 × 8 × 6`.

Excerpt (`BiomeDressing.luau:165, 175`):
```luau
	{ "Amber_Bell_Post", "b", "Column", 5.91, 12.02, 3.48, "Bronze:144 Cloth:32 Roof:736 Stone:88 Timber:148" },
	{ "Amber_Bell_Cluster", "b", "Arch", 11.24, 12.32, 3.73, "Bronze:720 Cloth:40 Roof:736 Stone:132 Timber:164" },
```

## 7. `src/client/Controllers/DialogueController.luau` and `DialogueView.luau`

- **Function that shows a node `(npc, node)`:** `Controller:Receive(p)` (`src/client/Controllers/DialogueController.luau:119-145`) receives `{ action = "Dialogue", npc, node, ... }` from `DialogueService` (`src/server/Services/DialogueService.luau:33-37`). At `:129-132` it calls `View.render(self.View, p, send)` (`src/client/Controllers/DialogueView.luau:75-142`), which looks up `Catalog.NPCs[p.npc].Nodes[p.node]` (`:78`) and renders title, status, subtitle, panel, and choices (`:91-141`), followed by `Controller:Receive`'s typewriter loop (`DialogueController.luau:134-143`, ticking `Kit.Sounds.Tick` every 4 graphemes at `:140`). Note: `DialogueView.luau:124` calls `View.render` recursively when switching weapons in Gao's Forge panel, so audio hooks belong in `Controller:Receive`, not `View.render`.
- **Where a voice clip for `(npc, node)` should start and stop:**
  - **Start:** inside `Controller:Receive(p)` at `DialogueController.luau:129-132` (after `self.Generation += 1` at `:126`, when `p.action == "Dialogue"` — both `p.npc` and `p.node` are on `p`). If a voice clip plays, guard or mute the typewriter `Kit.cue(Kit.Sounds.Tick, ...)` at `:140`.
  - **Stop:** (1) at the top of `Controller:Receive(p)` when advancing/replacing a node or switching to Codex (`:125-126` / `:133`), and (2) inside `Controller:Close(toAltar)` (`DialogueController.luau:81-88`), which already handles Leave (`:35`), Backspace/Escape/ButtonB (`:57`), server `"Close"` (`:120`), death (`:60, 71`), taking damage (`:65`), respawn/character removal (`:75-76`), and `Controller:Destroy` (`:147`).
- **Is any `SoundGroup` used for dialogue?** **No — none found.** Searching all of `src/` and `default.project.json` finds zero `SoundGroup` instances or references. Dialogue only calls `HudKit.cue(HudKit.Sounds.Tick, 0.08, 0.8)` (`DialogueController.luau:140`), which creates a transient `Sound` via `SoundService:PlayLocalSound(sound)` with no `SoundGroup` (`src/client/Controllers/HudKit.luau:148-157`). `default.project.json:1268-1281` defines only `SoundService/AsuraAudio` (a `Folder` of ambient `Sound`s).

Excerpt (`DialogueController.luau:129-131`):
```luau
 if p.action=="Dialogue" then
  self.Revision=p.revision;self.ReturnAltar=p.altar
  View.render(self.View,p,function(packet: any) packet.revision=self.Revision;self.Remote:FireServer(packet) end)
```
