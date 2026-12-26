--!strict
-- ModuleScript: ServerScriptService/AsurasPath/Services/WorldService
-- Story Mode world rules: Incense Altar checkpoints, elixir gourd, death penalty bloodstains and
-- boss fog gates. Live session state (unbanked essence, gourd charges) is committed to the profile
-- through a per-player serial queue so progression writes never overlap or race a release.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local PhysicsService = game:GetService("PhysicsService")

local Shared = ReplicatedStorage:WaitForChild("AsurasPath")
local Config = require(Shared:WaitForChild("Config") :: ModuleScript) :: any
local BloodstainLook = require(Shared.Shared.BloodstainLook)
local World = require(Shared.Shared.WorldDefinitions)
local Overworld = require(Shared.Shared.Overworld)
local InputMap = require(Shared.Shared.InputMap)
local Settings = require(Shared.Shared.CombatSettings) :: any
local Weapons = require(Shared.Simulation.WeaponSchema) :: any
local Characters = require(script.Parent:WaitForChild("CharacterService") :: ModuleScript)
local AI = require(script.Parent:WaitForChild("AIService") :: ModuleScript)
local PreStream = require(script.Parent:WaitForChild("PreStream") :: ModuleScript)
local FarGate = require(script.Parent:WaitForChild("FarGate") :: ModuleScript) :: any
local PartyScaling = require(Shared.Shared.PartyScaling)
local Crews = require(Shared.Shared.RobberCrews)
local BossArenas = require(script.Parent.BossArenas)
local EncounterHandoff = require(script.Parent.EncounterHandoff)
local BossRules = require(Shared.Shared.BossEncounterRules)
local LakeRules = require(Shared.Shared.ShenLakeRules)
local Scenes = require(Shared.Shared.AnselmScenes)
local Progression = require(Shared.Shared.ProgressionRules)
local Hearth = require(Shared.Shared.HearthScene)
local Flashback = require(Shared.Shared.AbbotFlashback)
local Persistence = require(script.Parent:WaitForChild("PersistenceService") :: ModuleScript) :: any
local ProfileStore = require(script.Parent:WaitForChild("ProfileStore") :: ModuleScript)
local Recovery = require(script.Parent:WaitForChild("RecoveryRules") :: ModuleScript)
local Shrines = require(Shared.Shared.Shrines)
local hasTelemetry, Telemetry = pcall(function() return require(script.Parent:FindFirstChild("Telemetry") :: ModuleScript) :: any end) -- absent: plays the same, unlogged

type Altar = World.Altar
type FogGate = World.FogGate
type Souls = ProfileStore.Souls

-- Keep: a write that must not be lost and may be made twice; it is tried again until the store answers (processQueue)
type Commit = { Label: string, Run: (engine: any) -> (boolean, string?), OnFailure: (() -> ())?, Keep: boolean? }

type Session = {
	UserId: number,
	Player: Player,
	Elixirs: number,
	MaxElixirs: number,
	Potency: number,
	ElixirsDirty: boolean,
	Unbanked: number,
	PendingMastery: { [string]: number },
	PendingOre: number,
	ActiveAltar: string,
	Altars: { [string]: boolean },
	Bosses: { [string]: boolean },
	Unpaid: { [string]: boolean }, -- felled with under a tenth of the damage: the road is open, the reward still to be earned (settled)
	Minibosses: { [string]: boolean },
	Discoveries: { [string]: boolean },
	Wake: { Missed: boolean }?, -- the showing of Anselm's awakening they were last sent; Missed: it broke off by itself on their screen (awaken)
	Region: string?,
	Fight: string?,
	Stain: BasePart?,
	StainDeath: number,
	Leaving: boolean,
	Queue: { Commit },
	Processing: boolean,
	Hurry: boolean?, -- a flush is waiting for the queue: no long pauses
	LastFlush: number,
	Life: number,
	DeathLife: number,
	Over: boolean?, -- the last flush of the visit has ended
	Fallen: { Region: string, At: Vector3, Unbanked: number }?, -- a death whose record is not being written yet (onPlayerDeath)
	Hearth: { From: Vector3, Last: Vector3, Begun: boolean, Since: number? }?, -- M5-02: live only, never saved
	Faults: { [string]: string }?, -- the last fault reported for each step of the once-a-second pass (guarded)
	FlashbackSince: number?, -- the Abbot's flashback: when the player began standing in it; live only
	LakeTold: number?, -- the lake's Since when this player was told that Anselm rises only for his relic; live only
}

type Fight = {
	Gate: FogGate,
	BossId: string,
	BossEntity: number,
	Participants: { [number]: boolean },
	StartedAt: number,
	Stalking: boolean?, -- the gate is closed, the boss only comes nearer yet (FogGate.Meet)
	Struck: boolean?, -- and somebody in there has already struck at him
	Credited: { [number]: boolean }?, -- M2-03: set on victory; a participant not credited earns no boss reward
}

local WorldService = {}

local TAG_ALTAR = "AsuraAltar"
local TAG_STAIN = "AsuraBloodstain"
local INTERACT_RADIUS = 6
-- Fog-gate prompt reach; the Interact fallback below uses the same reach as each visible prompt
-- plus a latency slack, so a key press never acts on something whose prompt is out of range.
local GATE_RADIUS = 18
local PROMPT_SLACK = 2
local ALTAR_SHELTER = 4 -- studs past an altar's radius that its rest/respawn shelter covers (AIService.Shelter)
local FLUSH_INTERVAL = 20
local MAX_SAFE_INTEGER = 9007199254740991
local GATE_INTERVAL = 6 -- ticks (10 Hz)
local BUSY_RETRIES = 3 -- ProfileStore.Transaction itself waits up to 10 s for a busy profile
local KEEP_PAUSE = 30 -- seconds, the longest pause before a kept write is tried again
local POTENCY_STEP = 0.04
-- Static level geometry joins WorldGeometry; CameraProbe collides with nothing else, so client
-- camera spherecasts cast as CameraProbe see walls and floors but never characters or effects.
local WORLD_GROUP = "WorldGeometry"
local PROBE_GROUP = "CameraProbe"

local sessions: { [number]: Session } = {}
local fights: { [string]: Fight } = {}
local altarParts: { [string]: BasePart } = {}
local gateParts: { [string]: BasePart } = {}
-- Shen's lake trial (ShenLakeRules): one server-wide state. Summoners = players who took the relic and can still face him; the lake
-- sleeps again when none is left (outside a fight). Since = os.clock() at the state's start.
local LAKE_RELIC_DISTANCE = 14
local lake = { State = "Dormant" :: LakeRules.State, Since = 0, Summoners = {} :: { [number]: boolean } }
local relicPrompts: { [ProximityPrompt]: boolean } = {}
local connections: { RBXScriptConnection } = {}
local disconnectors: { () -> () } = {}
local worldFolder: Folder? = nil
-- Other services' interactables (e.g. the Sanctuary blacksmith) answer the Interact intent so a
-- press beside them is acknowledged instead of reporting "nothing nearby".
type Interactable = (userId: number, position: Vector3) -> (boolean?, string?)
local interactables: { Interactable } = {}
local tickCounter = 0
local running = false
local lift: any = nil -- Expansion M2-04: LiftService, started at the end of WorldService.Start

-------------------------------------------------------------------------------------------------
-- Geometry helpers
-------------------------------------------------------------------------------------------------

local function toCFrame(p: World.Placement): CFrame
	return CFrame.new(p.X, p.Y, p.Z) * CFrame.Angles(0, math.rad(p.Yaw), 0)
end

local function vec(v: World.Vec3): Vector3
	return Vector3.new(v.X, v.Y, v.Z)
end

local function inBounds(bounds: World.Bounds, position: Vector3): boolean
	return World.contains(bounds, position.X, position.Y, position.Z)
end

local function material(name: string): Enum.Material
	local ok, value = pcall(function()
		return (Enum.Material :: any)[name]
	end)
	return if ok and value then value else Enum.Material.Slate
end

local function folder(name: string, parent: Instance): Folder
	local existing = parent:FindFirstChild(name)
	if existing and existing:IsA("Folder") then
		return existing
	end
	local created = Instance.new("Folder")
	created.Name = name
	created.Parent = parent
	return created
end

local function entityPosition(userId: number): Vector3?
	local e = Characters.GetEntity(userId)
	return if e then e.Root.Position else nil
end

-------------------------------------------------------------------------------------------------
-- Sessions and the serial commit queue
-------------------------------------------------------------------------------------------------

local function engine(): any
	return Persistence.Engine
end

local function souls(userId: number): Souls?
	local profile = Persistence.Get(userId)
	return if profile then profile.souls else nil
end

local function session(userId: number): Session?
	local existing = sessions[userId]
	local player = Players:GetPlayerByUserId(userId)
	if existing then
		if not player or existing.Player == player then return existing end
		if existing.Processing and not existing.Over then return nil end -- the same player has come back while their last visit is still being saved
	end
	local record = souls(userId)
	if not player or not record then
		return nil
	end
	local created: Session = {
		UserId = userId,
		Player = player,
		Elixirs = record.inventory.elixirs.charges,
		MaxElixirs = record.inventory.elixirs.max,
		Potency = record.inventory.elixirs.potency,
		ElixirsDirty = false,
		Unbanked = 0,
		PendingMastery = {},
		PendingOre = 0,
		ActiveAltar = record.world.activeAltar,
		Altars = table.clone(record.world.altars),
		Bosses = table.clone(record.world.bosses),
		Unpaid = table.clone((record.world :: any).unpaidBosses or {}),
		Minibosses = table.clone(record.world.minibosses or {}),
		Discoveries = table.clone(record.world.discoveries or {}),
		Region = nil,
		Fight = nil,
		Stain = nil,
		StainDeath = 0,
		Leaving = false,
		Queue = {},
		Processing = false,
		LastFlush = os.clock(),
		Life = 1,
		DeathLife = 0,
	}
	sessions[userId] = created
	player:SetAttribute("AsuraElixirs", created.Elixirs)
	player:SetAttribute("AsuraElixirsMax", created.MaxElixirs)
	player:SetAttribute("AsuraUnbanked", 0)
	return created
end

-- Read-only mirror for the world map (like AsuraAltars): sorted, comma-joined discovery ids.
local function publishDiscoveries(s: Session)
	local ids: { string } = {}
	for id in s.Discoveries do
		if not Scenes.Saved[id] then table.insert(ids, id) end
	end
	table.sort(ids)
	s.Player:SetAttribute("AsuraDiscoveries", table.concat(ids, ","))
end

-- Read-only mirror of the guards this session has beaten (world.minibosses flags), sorted and comma-joined. The client's
-- ClearedGround scenes read it (expansion M5-01); the server never reads it back.
local function publishCleared(s: Session)
	local ids: { string } = {}
	for id, beaten in s.Minibosses do
		if beaten then
			table.insert(ids, id)
		end
	end
	table.sort(ids)
	s.Player:SetAttribute("AsuraGuardsCleared", table.concat(ids, ","))
end

-- Expansion M5-04 (D11): does this player's live session hold a guard's defeat flag? AIService asks it for a foe that
-- stays down (World.Mobs[...].StaysDown). A player with no session does not, so the guard rises for them as before.
local function holdsGuardFlag(userId: number, flag: string): boolean
	local s = sessions[userId]
	return s ~= nil and s.Minibosses[flag] == true
end

local function publish(s: Session)
	local record = souls(s.UserId)
	local player = s.Player
	if not player.Parent then
		return
	end
	player:SetAttribute("AsuraElixirs", s.Elixirs)
	player:SetAttribute("AsuraElixirsMax", s.MaxElixirs)
	player:SetAttribute("AsuraUnbanked", s.Unbanked)
	if record then
		player:SetAttribute("AsuraEssence", record.essence)
		player:SetAttribute("AsuraLevel", record.level)
  player:SetAttribute("AsuraMaxQi",ProfileStore.DeriveStats(record).MaxQi)
		player:SetAttribute("AsuraLevelCost", ProfileStore.LevelCost(record.level))
		player:SetAttribute("AsuraActiveAltar", record.world.activeAltar)
		player:SetAttribute("AsuraMainhand", record.inventory.mainhand)
		player:SetAttribute("AsuraOffhand", record.inventory.offhand)
		local forged = ProfileStore.ReinforceLevel(record, record.inventory.mainhand)
		player:SetAttribute("AsuraReinforce", forged)
		player:SetAttribute("AsuraReinforceCost", if forged >= ProfileStore.ReinforceMax then 0 else ProfileStore.ReinforceCost(forged))
		-- Read-only mirrors for the objective tracker: durable milestones and the next tier's material in hand.
		local profile = Persistence.Get(s.UserId)
		if profile then
			local _, material = Progression.upgradeCost(forged)
			player:SetAttribute("AsuraOpening", Progression.milestones(profile))
			player:SetAttribute("AsuraOre", profile.inventory.Materials[material] or 0)
		end
		local altars: { string } = {}
		for id in record.world.altars do
			table.insert(altars, id)
		end
		table.sort(altars)
		player:SetAttribute("AsuraAltars", table.concat(altars, ","))
		publishDiscoveries(s)
		publishCleared(s)
		-- Read-only progress mirror for the client objective tracker; never read back by the server.
		local bosses: { string } = {}
		for id, defeated in s.Bosses do
			if defeated then table.insert(bosses, id) end
		end
		table.sort(bosses)
		player:SetAttribute("AsuraBosses", table.concat(bosses, ","))
		-- Six-sovereign ending flags (batch 22): Released / Remained / Crossed, read by the objective tracker.
		local story: { string } = {}
		for id, on in record.world.story or {} do
			if on then table.insert(story, id) end
		end
		table.sort(story)
		player:SetAttribute("AsuraStory", table.concat(story, ","))
		for _, name in ProfileStore.Attributes do
			player:SetAttribute("Asura" .. name, record.attributes[name])
		end
	end
end

local function flushPending(s: Session): boolean
	return s.Unbanked > 0 or s.PendingOre > 0 or s.ElixirsDirty
end

local function processQueue(s: Session)
	if s.Processing then
		return
	end
	s.Processing = true
	task.spawn(function()
		while #s.Queue > 0 do
			local commit = table.remove(s.Queue, 1) :: Commit
			local ok, err, thrown = false, "Profile is busy", false
			local pause = 2
			while true do
				for _ = 1, BUSY_RETRIES do
					local ran, result, problem = pcall(function()
						return commit.Run(engine())
					end)
					-- A commit that throws may have written before it threw, so it is not rolled back (that could pay twice);
					-- the thread lives on for the commits behind it.
					ok, err = (if ran then result else false), (if ran then problem else tostring(result))
					thrown = not ran
					if ok or thrown or err ~= "Profile is busy" then
						break
					end
					task.wait(0.25)
				end
				-- A kept write waits at the head, so everything is still written in the order it happened. Only a store that does not
				-- answer is asked again: what it refuses for good must not hold up the writes behind it.
				if ok or thrown or not commit.Keep or not (err == "Profile is busy" or string.find(tostring(err), ProfileStore.NoAnswer, 1, true) == 1) then
					break
				end
				if pause == 2 then warn(string.format("[WorldService] %s for %d waits for the store: %s", commit.Label, s.UserId, tostring(err))) end
				local again = os.clock() + pause
				repeat task.wait(0.25) until s.Hurry or os.clock() >= again
				pause = math.min(pause * 2, KEEP_PAUSE)
				if sessions[s.UserId] ~= s then break end -- they have left, and their last flush is over
			end
			if not ok then
				if commit.OnFailure and not thrown then
					local ran, problem = pcall(commit.OnFailure)
					if not ran then warn("[WorldService] " .. commit.Label .. " rollback failed: " .. tostring(problem)) end
				end
				warn(string.format("[WorldService] %s for %d failed: %s", commit.Label, s.UserId, tostring(err)))
			end
		end
		s.Processing = false
		if not s.Leaving and s.Player.Parent then
			publish(s)
		elseif sessions[s.UserId] == s and (s.Over or not flushPending(s)) then
			sessions[s.UserId] = nil
		end
	end)
end

local function enqueue(s: Session, label: string, run: (engine: any) -> (boolean, string?), onFailure: (() -> ())?, keep: boolean?)
	table.insert(s.Queue, { Label = label, Run = run, OnFailure = onFailure, Keep = keep })
	processQueue(s)
end

local placesById: { [string]: string } = {}
for id, landmark in Overworld.Landmarks do
	placesById[id] = landmark.Region
end
for _, poi in Overworld.POIs do
	if poi.Kind ~= "Cache" then
		placesById[poi.Id] = poi.Region
	end
end

-- Server-validated discovery: standing near a POI or landmark records it once (idempotent in the store).
local function discover(s: Session, position: Vector3)
	for _, id in Overworld.revealedAt(position.X, position.Y, position.Z) do
		if not s.Discoveries[id] then
			s.Discoveries[id] = true
			publishDiscoveries(s)
			local region = placesById[id]
			local essence = if region then Progression.regionEssence(Progression.PlaceEssence, region) else nil
			enqueue(s, "Discovery", function(store: any): (boolean, string?)
				local ok, err = store:RecordDiscovery(s.UserId, id, essence)
				if ok and essence then publish(s) end -- P-02: the paid Essence shows at once, as ReadPaidFind does
				return ok, err
			end, function()
				s.Discoveries[id] = nil
			end)
		end
	end
end

-- Expansion M5-02, the hearth scene: a session holding any sovereign's defeat flag, out of a boss fight and near Lin or
-- Gao, saves the scene's discovery once through ReadFind (pays nothing) and only then tells this player's client to play
-- it, through the read-only attribute Hearth.Attribute. The client cannot ask for it; a seen scene never starts again.
-- The server is not told when the title screen closes, and a returning player spawns beside Lin under it, so the step
-- also waits until the session has walked away from where it was first seen (Hearth.begun; a server placement moves that
-- point, Hearth.placed) and has then stood near the speakers for Hearth.Settle seconds.
local function hearth(s: Session, position: Vector3, now: number)
	local mark = s.Hearth
	if not mark then
		s.Hearth = { From = position, Last = position, Begun = false, Since = nil }
		return
	end
	if not mark.Begun and Hearth.placed(mark.Last.X, mark.Last.Z, position.X, position.Z) then
		mark.From = position
	end
	mark.Last = position
	mark.Begun = mark.Begun or Hearth.begun(mark.From.X, mark.From.Z, position.X, position.Z)
	if not mark.Begun or s.Fight or not Hearth.due(s.Bosses, s.Discoveries, position.X, position.Y, position.Z) then
		mark.Since = nil
		return
	end
	mark.Since = mark.Since or now
	if now - (mark.Since :: number) < Hearth.Settle then
		return
	end
	if WorldService.ReadFind(s.UserId, Hearth.Id) == "Read" then
		s.Player:SetAttribute(Hearth.Attribute, Hearth.Id)
	end
end

-- The Abbot's flashback (AbbotFlashback): once due for Settle seconds out of a fight, saved once through ReadFind, then the
-- read-only attribute tells that player's client to play it. A seen scene never starts again.
local function flashback(s: Session, position: Vector3, now: number)
	if not Flashback.Enabled or s.Fight or not Flashback.due(s.Bosses, s.Discoveries, position.X, position.Y, position.Z) then
		s.FlashbackSince = nil
		return
	end
	if not s.FlashbackSince then Flashback.stageCast() end -- the cast replicates while the player settles
	s.FlashbackSince = s.FlashbackSince or now
	if now - (s.FlashbackSince :: number) >= Flashback.Settle and WorldService.ReadFind(s.UserId, Flashback.Id) == "Read" then
		s.Player:SetAttribute(Flashback.Attribute, Flashback.Id)
	end
end

local function flush(s: Session)
	s.LastFlush = os.clock()
	local amount, mastery, ore = s.Unbanked, s.PendingMastery, s.PendingOre
	local charges = if s.ElixirsDirty then s.Elixirs else nil
	if amount == 0 and ore == 0 and charges == nil then
		return
	end
	s.Unbanked = 0
	s.PendingMastery = {}
	s.PendingOre = 0
	s.ElixirsDirty = false
	enqueue(s, "WorldFlush", function(store: any): (boolean, string?)
		local unlocked: { string } = {}
		local ok, err = store:Transaction(s.UserId, function(p: any)
			table.clear(unlocked)
			p.souls.essence = math.min(MAX_SAFE_INTEGER, p.souls.essence + amount)
			if charges ~= nil then
				local elixirs = p.souls.inventory.elixirs
				elixirs.charges = math.min(charges, elixirs.max)
			end
			for weapon, xp in mastery do
				local rank = Progression.masteryRank(p.weaponMastery[weapon] or 0)
				Progression.mastery(p, weapon, xp)
				if rank < 5 and Progression.masteryRank(p.weaponMastery[weapon] or 0) >= 5 then
					table.insert(unlocked, weapon)
				end
			end
			if ore > 0 then
				local materials = p.inventory.Materials
				materials.SpiritIronOre = math.min(MAX_SAFE_INTEGER, (materials.SpiritIronOre or 0) + ore)
			end
		end)
		if ok and ore > 0 and not s.Leaving and s.Player.Parent then
			Characters.RefreshProgression(s.UserId)
			Characters.Cue("MaterialFound", s.UserId, { material = "SpiritIronOre", count = ore })
			for _, weapon in unlocked do
				Characters.Cue("SignatureUnlocked", s.UserId, { weapon = weapon })
			end
		end
		return ok, err
	end, function()
		s.Unbanked = math.min(MAX_SAFE_INTEGER, s.Unbanked + amount)
		for weapon, xp in mastery do
			s.PendingMastery[weapon] = math.min(MAX_SAFE_INTEGER, (s.PendingMastery[weapon] or 0) + xp)
		end
		s.PendingOre = math.min(MAX_SAFE_INTEGER, s.PendingOre + ore)
		s.ElixirsDirty = s.ElixirsDirty or charges ~= nil
	end)
end

-- Runs one step for one player and keeps its fault from the other steps and the other players. A step that keeps
-- failing the same way is reported once, since the pass comes round every second; once it works again it is forgotten.
local function guarded(s: Session, name: string, step: (...any) -> (), ...: any)
	local ok, problem = pcall(step, ...)
	local faults: { [string]: string } = s.Faults or {}
	if ok then
		faults[name] = nil
	elseif faults[name] ~= tostring(problem) then
		faults[name] = tostring(problem)
		s.Faults = faults
		warn(string.format("[WorldService] %s failed for %d: %s", name, s.UserId, tostring(problem)))
	end
end

-- Once a second, for every player: progress is saved first, then the place they stand in and the story extras.
local function sweepSessions(clock: number)
	for userId, s in sessions do
		if s.Leaving then continue end
		if clock - s.LastFlush >= FLUSH_INTERVAL then guarded(s, "Save", flush, s) end
		guarded(s, "Place", function()
			local position = entityPosition(userId)
			if not position then return end
			local region = World.regionAt(position.X, position.Y, position.Z)
			if region ~= s.Region then
				s.Region = region
				s.Player:SetAttribute("AsuraRegion", region)
			end
			guarded(s, "Discovery", discover, s, position)
			guarded(s, "Hearth scene", hearth, s, position, clock)
			guarded(s, "Flashback", flashback, s, position, clock)
		end)
	end
end

-- Blocking flush used on leave/shutdown before the profile lease is released, and before a talk (DialogueActions). `leaver`: only the
-- leave's own flush ends their session; a talk's short one ending first would drop what is still waiting for the store.
function WorldService.Flush(userId: number, timeout: number?, leaver: Player?)
	local s = sessions[userId]
	if not s then
		return
	end
	flush(s)
	local deadline = os.clock() + (timeout or 8)
	while (s.Processing or flushPending(s)) and os.clock() < deadline do
		s.Hurry = true -- each time round: another flush of the same player may just have ended
		task.wait(0.05)
		if not s.Processing and flushPending(s) and os.clock() < deadline then flush(s) end
	end
	s.Hurry = nil
	if leaver and s.Player == leaver then
		s.Over = true -- our own PlayerRemoving may still come and add something late: nobody waits for that any more
		if s.Leaving and sessions[userId] == s then sessions[userId] = nil end
	end
end

function WorldService.FlushAll(timeout: number?)
	local deadline = os.clock() + (timeout or 10)
	for _, s in sessions do
		flush(s)
	end
	while os.clock() < deadline do
		local busy = false
		for _, s in sessions do
			if not s.Processing and flushPending(s) then flush(s) end
			if s.Processing or flushPending(s) then
				s.Hurry = true
				busy = true
			end
		end
		if not busy then return end
		task.wait(0.05)
	end
end

-------------------------------------------------------------------------------------------------
-- World construction
-------------------------------------------------------------------------------------------------

local function registerGroups()
	for _, name in { WORLD_GROUP, PROBE_GROUP } do
		if not PhysicsService:IsCollisionGroupRegistered(name) then
			PhysicsService:RegisterCollisionGroup(name)
		end
	end
	for _, group in PhysicsService:GetRegisteredCollisionGroups() do
		PhysicsService:CollisionGroupSetCollidable(PROBE_GROUP, group.name, group.name == WORLD_GROUP)
	end
end

local function markGeometry(container: Instance)
	local function mark(instance: Instance)
		if instance:IsA("BasePart") and instance.Anchored and instance:FindFirstAncestorOfClass("Model") == nil then
			instance.CollisionGroup = WORLD_GROUP
		elseif instance:IsA("BasePart") and instance.Anchored then
			local model = instance:FindFirstAncestorOfClass("Model")
			if model and model:FindFirstChildOfClass("Humanoid") == nil then
				instance.CollisionGroup = WORLD_GROUP
			end
		end
	end
	for _, descendant in container:GetDescendants() do
		mark(descendant)
	end
	table.insert(connections, container.DescendantAdded:Connect(mark))
end

local function buildGreybox(root: Folder)
	local greybox = folder("Greybox", root)
	for _, id in World.RegionOrder do
		local region = World.Regions[id]
		if Workspace:FindFirstChild(region.MapFolder, true) == nil and greybox:FindFirstChild(id) == nil then
			local bounds = region.Bounds
			local floor = Instance.new("Part")
			floor.Name = id
			floor.Anchored = true
			floor.Size = Vector3.new(bounds.Size.X, 4, bounds.Size.Z)
			floor.CFrame = CFrame.new(bounds.Center.X, -2, bounds.Center.Z)
			floor.Material = material(region.Greybox.Material)
			floor.Color = Color3.fromRGB(region.Greybox.Color[1], region.Greybox.Color[2], region.Greybox.Color[3])
			floor.TopSurface = Enum.SurfaceType.Smooth
			floor:SetAttribute("AsuraRegion", id)
			floor.Parent = greybox
		end
	end
end

-- An authored part named AltarAnchor_<id> (e.g. the Sanctuary bonfire plinth) replaces the stock
-- censer: the rest prompt mounts on it and it becomes the altar's reference point.
local function anchoredAltar(altar: Altar): ProximityPrompt?
	local anchor = Workspace:FindFirstChild("AltarAnchor_" .. altar.Id, true)
	if not anchor or not anchor:IsA("BasePart") then
		return nil
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "RestPrompt"
	prompt.ActionText = "Rest"
	prompt.ObjectText = altar.Name
	prompt.HoldDuration = 0.4
	prompt.MaxActivationDistance = altar.Radius
	prompt.RequiresLineOfSight = false
	InputMap.applyPrompt(prompt)
	prompt.Parent = anchor
	anchor:SetAttribute("AltarId", altar.Id)
	CollectionService:AddTag(anchor, TAG_ALTAR)
	altarParts[altar.Id] = anchor
	return prompt
end

local function buildAltar(altar: Altar, parent: Folder): ProximityPrompt
	local authored = anchoredAltar(altar)
	if authored then
		return authored
	end
	local model = Instance.new("Model")
	model.Name = "IncenseAltar_" .. altar.Id
	local base = Instance.new("Part")
	base.Name = "Base"
	base.Anchored = true
	base.Size = Vector3.new(4, 1.5, 4)
	base.CFrame = toCFrame(altar.Placement) * CFrame.new(0, 0.75, 0)
	base.Material = Enum.Material.Slate
	base.Color = Color3.fromRGB(64, 58, 54)
	base.Parent = model
	local censer = Instance.new("Part")
	censer.Name = "Censer"
	censer.Anchored = true
	censer.CanCollide = false
	censer.Shape = Enum.PartType.Cylinder
	censer.Size = Vector3.new(0.8, 1.6, 1.6)
	censer.CFrame = base.CFrame * CFrame.new(0, 1.15, 0) * CFrame.Angles(0, 0, math.rad(90))
	censer.Material = Enum.Material.Metal
	censer.Color = Color3.fromRGB(122, 92, 46)
	censer.Parent = model
	local incense = Instance.new("Part")
	incense.Name = "Incense"
	incense.Anchored = true
	incense.CanCollide = false
	incense.Size = Vector3.new(0.12, 1.8, 0.12)
	incense.CFrame = base.CFrame * CFrame.new(0, 2.4, 0)
	incense.Material = Enum.Material.Neon
	incense.Color = Color3.fromRGB(255, 140, 60)
	incense.Parent = model
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 150, 80)
	light.Range = 14
	light.Brightness = 1.6
	light.Parent = incense
	local smoke = Instance.new("Smoke")
	smoke.Size = 0.4
	smoke.RiseVelocity = 2
	smoke.Opacity = 0.08
	smoke.Color = Color3.fromRGB(200, 196, 190)
	smoke.Parent = incense
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "RestPrompt"
	prompt.ActionText = "Rest"
	prompt.ObjectText = altar.Name
	prompt.HoldDuration = 0.4
	prompt.MaxActivationDistance = altar.Radius
	prompt.RequiresLineOfSight = false
	InputMap.applyPrompt(prompt)
	prompt.Parent = base
	model.PrimaryPart = base
	model:SetAttribute("AltarId", altar.Id)
	CollectionService:AddTag(model, TAG_ALTAR)
	model.Parent = parent
	altarParts[altar.Id] = base
	return prompt
end

local function buildGate(gate: FogGate, parent: Folder)
	local wall = Instance.new("Part")
	wall.Name = "FogGate_" .. gate.Id
	wall.Anchored = true
	wall.CanCollide = false
	wall.CanQuery = false
	wall.CanTouch = false
	wall.Size = vec(gate.Size)
	wall.CFrame = toCFrame(gate.Placement)
	wall.Material = Enum.Material.ForceField
	wall.Color = Color3.fromRGB(220, 214, 200)
	wall.Transparency = 0.45
	wall:SetAttribute("Sealed", false)
	wall:SetAttribute("Boss", gate.Boss)
	if gate.Court then
		-- A court's gate is shut for everyone, sealed or not: an unseen wall that collides, with a faint grey veil drifting in its
		-- plane until the arch art exists (the brown placeholder door read as a slab in every fight shot, 20 Dec). Only the
		-- server moves a player through it.
		wall.Transparency, wall.CastShadow = 1, false
		wall.CanCollide, wall.CanQuery = true, true
		wall:SetAttribute("Court", true)
		local assets = require(Shared.Shared.PresentationAssets)
		local veil = Instance.new("ParticleEmitter")
		veil.Name = "CourtVeil"
		veil.Texture = assets.Textures.Smoke
		veil.Shape, veil.ShapeStyle = Enum.ParticleEmitterShape.Box, Enum.ParticleEmitterShapeStyle.Volume
		veil.Color = ColorSequence.new(Color3.fromRGB(128, 130, 132), Color3.fromRGB(186, 186, 182))
		veil.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.4, 0.74), NumberSequenceKeypoint.new(1, 1) })
		veil.Size = NumberSequence.new(10, 15)
		veil.Lifetime, veil.Rate, veil.Speed = NumberRange.new(7, 10), 7, NumberRange.new(0.2, 0.5)
		veil.Acceleration, veil.Drag = Vector3.new(0, 0.12, 0), 0.4
		veil.Rotation, veil.RotSpeed = NumberRange.new(0, 360), NumberRange.new(-6, 6)
		veil.LightEmission, veil.LightInfluence = 0, 1 -- lit by the scene: dim in dim light, never a glow
		veil.Parent = wall
		local hush = Instance.new("Sound")
		hush.Name = "CourtVeilWind"
		hush.SoundId, hush.Volume, hush.Looped = assets.Audio.CourtVeilHush, 0.3, true -- its own hush, levelled to the -28 LUFS bed rule
		hush.RollOffMode, hush.RollOffMinDistance, hush.RollOffMaxDistance = Enum.RollOffMode.InverseTapered, 6, 40
		hush.Parent = wall
		hush:Play()
	end
	wall.Parent = parent
	gateParts[gate.Id] = wall
end

local function setGate(gateId: string, sealed: boolean)
	BossArenas.seal(gateId, sealed)
	local wall = gateParts[gateId]
	if not wall then
		return
	end
	if wall:GetAttribute("Court") then
		wall:SetAttribute("Sealed", sealed)
		return
	end
	wall.CanCollide = sealed
	wall.Transparency = if sealed then 0.1 else 0.45
	wall.Color = if sealed then Color3.fromRGB(218, 181, 88) else Color3.fromRGB(220, 214, 200)
	wall:SetAttribute("Sealed", sealed)
end

-------------------------------------------------------------------------------------------------
-- Bloodstains
-------------------------------------------------------------------------------------------------

local function destroyStain(s: Session)
	if s.Stain then
		s.Stain:Destroy()
		s.Stain = nil
	end
	s.StainDeath = 0
	s.Player:SetAttribute("AsuraBloodstain", nil)
end

local recoverStain: (s: Session) -> (boolean, string)

local function placeStain(s: Session, stain: ProfileStore.Bloodstain)
	local root = worldFolder
	if not root or s.Leaving or not s.Player.Parent then
		return
	end
	destroyStain(s)
	local part = Instance.new("Part")
	part.Name = "Bloodstain_" .. s.UserId
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1 -- it carries the prompt; what is seen is BloodstainLook's
	part.Size = Vector3.new(1, 0.1, 1)
	part.CFrame = BloodstainLook.ground(Vector3.new(stain.x, stain.y, stain.z))
	part:SetAttribute("Owner", s.UserId)
	part:SetAttribute("Essence", stain.essence)
	BloodstainLook.lay(part, s.UserId + stain.death)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Recover Essence"
	prompt.ObjectText = s.Player.DisplayName .. "'s Bloodstain"
	prompt.HoldDuration = 0.6
	prompt.MaxActivationDistance = INTERACT_RADIUS
	prompt.RequiresLineOfSight = false
	InputMap.applyPrompt(prompt)
	prompt.Parent = part
	-- Destroying the stain also disconnects its prompt.
	prompt.Triggered:Connect(function(player: Player)
		if player == s.Player and s.Stain == part then
			recoverStain(s)
		end
	end)
	CollectionService:AddTag(part, TAG_STAIN)
	part.Parent = folder("Bloodstains", root)
	s.Stain = part
	s.StainDeath = stain.death
	s.Player:SetAttribute("AsuraBloodstain", Vector3.new(stain.x, stain.y, stain.z))
end

recoverStain = function(s: Session): (boolean, string)
	local part = s.Stain
	local position = entityPosition(s.UserId)
	if not part or not position or (position - part.Position).Magnitude > INTERACT_RADIUS + 3 then
		return false, "NoBloodstain"
	end
	local death = s.StainDeath
	destroyStain(s)
	enqueue(s, "RecoverBloodstain", function(store: any): (boolean, string?)
		local ok, err, amount = store:RecoverBloodstain(s.UserId, death)
		if ok then
			Characters.Cue("EssenceRecovered", s.UserId, { amount = amount })
		end
		return ok, err
	end, nil, true) -- kept: the store pays a bloodstain by its number, once
	return true, "Recovered"
end

local function onPlayerDeath(s: Session)
	local e = Characters.GetEntity(s.UserId)
	if not e or not Recovery.claimDeath(s) then
		return
	end
	local position = e.Root.Position
	local region = World.regionAt(position.X, position.Y, position.Z) or s.Region or World.startingAltar().Region
	local far = Overworld.awayAt and Overworld.awayAt(position.X, position.Y, position.Z)
	local lost = if far then toCFrame(far.Gate.Outside).Position else position -- a far arena is shut to the fallen: what they lose waits at its gate
	local unbanked = s.Unbanked
	s.Unbanked = 0
	-- The previous bloodstain is forfeit the moment a new death occurs.
	destroyStain(s)
	-- The last death may still wait behind a kept write: then the two are one, where they fell last. A bloodstain nobody has seen is not forfeit.
	local waiting = s.Fallen
	if waiting then
		waiting.Region, waiting.At, waiting.Unbanked = region, lost, math.min(MAX_SAFE_INTEGER, waiting.Unbanked + unbanked)
	end
	local fallen = waiting or { Region = region, At = lost, Unbanked = unbanked }
	s.Fallen = fallen
	-- Not kept: a second one would find the purse empty and put nothing in the place of the first one's bloodstain.
	local function writeDeath(store: any): (boolean, string?)
		local till = os.clock() + 30 -- while the record is busy a next fall still joins this one
		while store.busy[s.UserId] and os.clock() < till do task.wait(0.05) end
		if s.Fallen == fallen then s.Fallen = nil end
		local ok, err, dropped = store:RecordDeath(s.UserId, fallen.Region, fallen.At.X, fallen.At.Y, fallen.At.Z, fallen.Unbanked)
		if ok then
			local record = souls(s.UserId)
			local stain = record and record.world.bloodstain
			if stain and dropped > 0 then
				placeStain(s, stain)
			end
			Characters.Cue("EssenceLost", s.UserId, { amount = dropped })
		end
		return ok, err
	end
	if not waiting then enqueue(s, "RecordDeath", writeDeath) end
	local altar = World.Altars[s.ActiveAltar] or World.startingAltar()
	local wake = toCFrame(altar.Spawn).Position
	if PreStream.Ground then PreStream.Ground(s.UserId, wake) end
	if far or PreStream.Ground then PreStream.start(s.Player, nil, wake) end -- the way back loads under the death screen
	local function refill()
		s.Elixirs = s.MaxElixirs
		s.ElixirsDirty = true
	end
	local function resetRegion()
		if running then
			AI.RespawnRegion(altar.Region, true, s.UserId)
			AI.Shelter(s.UserId, altar.Placement.X, altar.Placement.Z, altar.Radius + ALTAR_SHELTER)
		end
	end
	-- M2-04: with a party friend near, the Lift may hold the player down where they fell. The gourd refill and the region
	-- reset then wait until they return to the altar, and a Lift skips both. The Essence above has dropped either way.
	if lift then
		local asked, held = pcall(lift.Fell, s.UserId, position, function()
			refill()
			resetRegion()
		end)
		if asked and held == true then
			return
		end
	end
	refill()
	task.delay(Settings.Respawn.PlayerDelay, resetRegion)
end

-------------------------------------------------------------------------------------------------
-- Altars, elixirs, progression
-------------------------------------------------------------------------------------------------

local function nearestAltar(position: Vector3): (Altar?, number)
	local best: Altar? = nil
	local bestDistance = math.huge
	for id, altar in World.Altars do
		local part = altarParts[id]
		if part then
			local distance = (part.Position - position).Magnitude
			if distance < bestDistance then
				best, bestDistance = altar, distance
			end
		end
	end
	return best, bestDistance
end

local function restAt(s: Session, altar: Altar): (boolean, string)
	if s.Fight then
		return false, "InBossFight"
	end
	if Characters.IsInDuel(s.UserId) then
		return false, "InDuel"
	end
	if AI.IsHunting(s.UserId) then
		return false, "EnemiesNearby"
	end
	local position = entityPosition(s.UserId)
	local part = altarParts[altar.Id]
	if not position or not part or (position - part.Position).Magnitude > altar.Radius + 2 then
		return false, "TooFar"
	end
	-- The proximity prompt and the Interact intent can both fire for one press; resting is idempotent.
	local fighter = Characters.GetFighter(s.UserId)
	if fighter and fighter.State == "RestingAtShrine" then
		return true, "Resting"
	end
	local ok, reason = Characters.Rest(s.UserId)
	if not ok or reason == "Rose" then
		return ok, reason
	end
	s.ActiveAltar = altar.Id
	s.Altars[altar.Id] = true
	s.Elixirs = s.MaxElixirs
	s.ElixirsDirty = false
	Characters.SetRespawnPoint(s.UserId, toCFrame(altar.Spawn))
	AI.RespawnRegion(altar.Region, true)
	AI.Shelter(s.UserId, altar.Placement.X, altar.Placement.Z, altar.Radius + ALTAR_SHELTER)
	Characters.Cue("AltarRest", s.UserId, { altar = altar.Id, name = altar.Name })
	flush(s)
	enqueue(s, "ActivateAltar", function(store: any): (boolean, string?)
		return store:ActivateAltar(s.UserId, altar.Id, true, true)
	end, nil, true) -- kept: lighting it twice changes nothing
	return true, "Rest"
end

local function nearAltar(s: Session): Altar?
	local position = entityPosition(s.UserId)
	if not position then
		return nil
	end
	local altar, distance = nearestAltar(position)
	if altar and distance <= altar.Radius + 2 and s.Altars[altar.Id] then
		return altar
	end
	return nil
end

local function drink(s: Session): (boolean, string)
	if s.Elixirs <= 0 then
		return false, "GourdEmpty"
	end
	local ok, reason = Characters.TryHeal(s.UserId, Settings.Elixir.HealFraction + s.Potency * POTENCY_STEP)
	if not ok then
		-- Nothing below the ceiling to restore: the charge is kept; say so on every press.
		if reason == "FullHealth" or reason == "AtCeiling" then
			Characters.Cue("HealRefused", s.UserId, { reason = reason, charges = s.Elixirs })
		end
		return false, reason
	end
	s.Elixirs -= 1
	s.ElixirsDirty = true
	s.Player:SetAttribute("AsuraElixirs", s.Elixirs)
	return true, "Drink"
end

local function refreshStats(userId: number)
	local record = souls(userId)
	if record then
		local stats = ProfileStore.DeriveStats(record)
		Characters.ApplyStats(userId, stats, false)
	end
end

local function levelUp(s: Session, attribute: string): (boolean, string)
	if table.find(ProfileStore.Attributes, attribute :: any) == nil then
		return false, "UnknownAttribute"
	end
	if not nearAltar(s) then
		return false, "NotAtAltar"
	end
	flush(s)
	enqueue(s, "LevelUp", function(store: any): (boolean, string?)
		local ok, err = store:LevelAttribute(s.UserId, attribute)
		if ok then
			refreshStats(s.UserId)
			Characters.Cue("LevelUp", s.UserId, { attribute = attribute })
		elseif err == "Not enough essence" or err == "Attribute at maximum" or err == "Level refused" then
			Characters.Cue("LevelRefused", s.UserId, { reason = err })
			return true, nil
		end
		return ok, err
	end)
	return true, "LevelQueued"
end

-- Travel between activated altars: only while at an activated altar, then rest at the destination.
local TRAVEL_STREAM = 1 -- seconds altar travel waits at most for the destination to stream in (PreStream; perf-lag 8 Dec)
local travelling: { [number]: boolean } = {}
local function travelRefusal(s: Session, altarId: string): (string?, any)
	if s.Fight then
		return "InBossFight", nil
	end
	if AI.IsHunting(s.UserId) then
		return "EnemiesNearby", nil
	end
	local origin = nearAltar(s)
	if not origin then
		return "NotAtAltar", nil
	end
	if origin.Id == altarId then
		return "AlreadyHere", nil
	end
	local asleep = Shrines.refusal(origin.Id, altarId, s.Bosses)
	if asleep then
		return asleep, nil
	end
	return nil, origin
end
local function travel(s: Session, altarId: string): (boolean, string)
	local destination = World.Altars[altarId]
	if not destination or not s.Altars[altarId] then
		return false, "AltarNotKindled"
	end
	local refusal, origin = travelRefusal(s, altarId)
	if refusal then
		return false, refusal
	end
	if travelling[s.UserId] then
		return false, "Travelling"
	end
	-- Land within resting reach, facing the altar, so the rest below can set the checkpoint.
	local spawn, part = toCFrame(destination.Spawn), altarParts[altarId]
	local at = if part then Recovery.arrival(spawn.Position, part.Position, destination.Radius) else spawn.Position
	-- Stream the destination in before the pivot, then check again: the wait is up to TRAVEL_STREAM s.
	local player = Players:GetPlayerByUserId(s.UserId)
	local entity = Characters.GetEntity(s.UserId)
	travelling[s.UserId] = true
	local life = s.Life
	while player and player.Parent and s.Life == life and PreStream.Ground and not PreStream.Ground(s.UserId, at) do
		task.wait(0.1) -- still at the shrine: nobody is set down where the ground is not written yet
	end
	PreStream.start(player, if entity then entity.Root.Position else nil, at)(TRAVEL_STREAM)
	travelling[s.UserId] = nil
	if not player or player.Parent == nil or sessions[s.UserId] ~= s or s.Life ~= life then
		return false, "Unavailable"
	end
	refusal, origin = travelRefusal(s, altarId)
	if refusal then
		return false, refusal
	end
	Characters.Teleport(s.UserId, if part and at ~= spawn.Position then CFrame.lookAt(at, Vector3.new(part.Position.X, at.Y, part.Position.Z)) else spawn)
	Characters.Cue("AltarTravel", s.UserId, { from = origin.Id, to = altarId })
	local fighter = Characters.GetFighter(s.UserId)
	if fighter and fighter.State == "RestingAtShrine" then
		fighter.State = "Idle"
		fighter.StateEnd = math.huge
	end
	return restAt(s, destination)
end

local function swap(s: Session): (boolean, string)
	local record = souls(s.UserId)
	if not record then
		return false, "Unavailable"
	end
	local inventory = record.inventory
	if inventory.offhand == "None" then
		return false, "NoOffhand"
	end
	local main, off = inventory.offhand, inventory.mainhand
	local ok, reason = Characters.EquipWeapon(s.UserId, main :: any)
	if not ok then
		return false, reason
	end
	enqueue(s, "Swap", function(store: any): (boolean, string?)
		local ok, err = store:EquipLoadout(s.UserId, main, off)
		if ok then
			-- Reinforcement follows the weapon in hand.
			Characters.RefreshProgression(s.UserId)
		end
		return ok, err
	end)
	return true, main
end

-------------------------------------------------------------------------------------------------
-- Boss fog gates
-------------------------------------------------------------------------------------------------

local function lakeGate(): FogGate?
	for _, gate in World.FogGates do
		if gate.Summons then return gate end
	end
	return nil
end

-- Whether a gate lets this player in: a court's gate needs its Requires boss felled (Shen, for the Twin Sentinels).
local function admits(s: Session, gate: FogGate): boolean
	return gate.Requires == nil or s.Bosses[gate.Requires] == true
end

-- A court takes no one until BossArenas reports it ready.
local OPEN_COURT_PREVIEW = 100 -- studs from an open court's gate at which its guardian appears at rest
local previewAt: { [string]: number } = {}

local function courtReady(gate: FogGate): boolean
	return not gate.Court or BossArenas.ready(gate.Boss)
end

-- A win closes the way back to its boss only once it is paid. Under a tenth of the damage it opens the road onward (admits), but the reward
-- is still to be earned: until then this player counts as someone who has yet to fell him.
local function settled(s: Session, bossId: string): boolean
	return s.Bosses[bossId] == true and not s.Unpaid[bossId]
end

-- Expansion R-04 (O-D11): a court's victor (the court boss's flag already set) may re-enter only while helping a friend's
-- fight. "Helping" is the fight's own roster: a victor goes in only beside at least one player who has not yet felled
-- the boss, may enter the court and is ready to fight. The Twins stay down for a victor alone (D11).
-- Anselm's lake (Summons) keeps the same rule: the friend takes the relic, and the victor may stand in the fight beside them.
local function victorOf(s: Session, gate: FogGate): boolean
	return (gate.Court == true or gate.Summons == true) and settled(s, gate.Boss)
end

local function readyToFight(userId: number, s: Session, gate: FogGate): boolean
	local e = Characters.GetEntity(userId)
	return e ~= nil and e.Fighter.State ~= "KO" and not e.Respawning and not s.Fight and not Characters.IsInDuel(userId)
		and not settled(s, gate.Boss) and admits(s, gate)
end

-- Whether a friend (not a victor) is ready to fight beside `userId`, standing in the court's forecourt or its fight box.
local function friendWaiting(userId: number, gate: FogGate): boolean
	local boss = World.Bosses[gate.Boss]
	for otherId, other in sessions do
		if otherId ~= userId and readyToFight(otherId, other, gate) then
			local position = entityPosition(otherId)
			if position and (inBounds(boss.Arena, position) or (gate.Muster ~= nil and inBounds(gate.Muster, position))) then
				return true
			end
		end
	end
	return false
end

local function showRelic(prompt: ProximityPrompt, available: boolean)
	prompt.Enabled = available
	local anchor = prompt.Parent
	local altar = anchor and anchor.Parent
	if not altar then return end
	for _, name in { "Relic", "RelicHilt" } do
		local piece = altar:FindFirstChild(name)
		if piece and piece:IsA("BasePart") then
			piece.Transparency = if available then 0 else 1
		elseif piece then -- the kit beads are a model of mesh parts
			for _, part in piece:GetDescendants() do
				if part:IsA("BasePart") then part.Transparency = if available then 0 else 1 end
			end
		end
	end
end

local function setLake(state: LakeRules.State)
	lake.State, lake.Since = state, os.clock()
	if state == "Dormant" then
		for userId in lake.Summoners do
			local s = sessions[userId]
			if s then s.Player:SetAttribute("AsuraLakeKey", nil) end
		end
		table.clear(lake.Summoners)
	end
	Workspace:SetAttribute(LakeRules.StateAttribute, state)
	Workspace:SetAttribute(LakeRules.PhaseAttribute, state .. ":" .. tostring(Workspace:GetServerTimeNow()))
	local gate = lakeGate()
	if gate then BossArenas.still(gate.Boss, LakeRules.walkable(state)) end
	if state == "Summoning" and Scenes.on("Wake") then BossArenas.sink(true) end -- gone after four of its nine seconds, before the scene shows the lake
	for prompt in relicPrompts do
		showRelic(prompt, LakeRules.offered(state))
	end
end

-- The Fallen Abbot's beads teach the Sutra of Mending to whoever lifts them.
local RELIC_SPELL = "SutraOfMending"

local function grantBeads(s: Session): boolean
	local record = souls(s.UserId)
	if not record or record.inventory.spells[RELIC_SPELL] then return false end
	enqueue(s, "AbbotBeads", function(store: any): (boolean, string?)
		local ok, err = store:UnlockSpell(s.UserId, RELIC_SPELL)
		if ok then Characters.RefreshProgression(s.UserId) end
		return ok, err
	end, nil, true) -- kept: learning it twice changes nothing
	return true
end

-- Anselm comes up out of the lake: shown to whoever lifted the relic, once, on their own screen (AnselmScenes.Wake). Only they are held; he waits in his place.
local function awaken(s: Session, him: number, gate: FogGate)
	local wake = Scenes.Wake
	if not Scenes.on("Wake") or s.Fight or fights[gate.Id] or s.Discoveries[wake.Id] then return end
	local key = wake.Id .. s.UserId
	local showing = { Missed = false } -- its own, so that an earlier one that broke off is not counted by a later one
	s.Wake = showing
	EncounterHandoff.begin(key, "Intro", { s.UserId }, nil, wake.Length)
	Characters.CueTo(s.Player, "BossWakes", him, { boss = gate.Boss, scene = wake.Id, shot = wake.Length, participants = { s.UserId } })
	task.delay(wake.Length + 1, function()
		if s.Wake == showing then EncounterHandoff.forget(key) end
		if sessions[s.UserId] == s and not showing.Missed then WorldService.ReadFind(s.UserId, wake.Id) end -- saved once it has run its time or was skipped by hand; one that broke off comes again
	end)
end

-- The relic in the colossal temple's upper hall (LandmarkWorld.shenRelic, tagged ShenLakeRules.RelicTag): taking it wakes Shen.
-- A player who has already felled Shen only learns the Sutra; the lake stays quiet for them.
-- While he waits another player may take it too: only a win beside your own relic is yours (endFight).
local function takeRelic(userId: number, prompt: ProximityPrompt): (boolean, string)
	local s, e, gate = session(userId), Characters.GetEntity(userId), lakeGate()
	if not s or not e or not gate or e.Fighter.State == "KO" or e.Respawning then return false, "Unavailable" end
	if s.Fight or Characters.IsInDuel(userId) then return false, "InBossFight" end
	if not relicPrompts[prompt] or not prompt.Enabled or not prompt:IsDescendantOf(Workspace) then return false, "Unavailable" end
	local anchor = prompt.Parent
	if not (anchor and anchor:IsA("BasePart")) or (e.Root.Position - anchor.Position).Magnitude > LAKE_RELIC_DISTANCE + 2 then return false, "TooFar" end
	if settled(s, gate.Boss) then
		if grantBeads(s) then return true, "BeadsTaken" end
		return false, "BossFelled"
	end
	if lake.Summoners[userId] or not LakeRules.offered(lake.State) then return false, "LakeStirring" end
	local learned = grantBeads(s)
	lake.Summoners[userId] = true
	s.Player:SetAttribute("AsuraLakeKey", true) -- their tracker and thread lead to the lake; everyone else's still lead to the relic
	local first = lake.State == "Dormant"
	if first then setLake(LakeRules.step(lake.State, "Relic", 0)) end
	if first or Scenes.on("Wake") then
		task.spawn(function()
			local him = AI.PreviewBoss(gate.Boss) -- the one who waits already, or a new one
			if not him and Scenes.on("Wake") then -- he is on his way for somebody else
				task.wait(2)
				him = AI.PreviewBoss(gate.Boss)
			end
			if him then awaken(s, him, gate) end
		end)
	end
	return true, if learned then "SutraLearned" else "RelicTaken"
end

local function watchRelic(anchor: Instance)
	if not anchor:IsA("BasePart") or not anchor:IsDescendantOf(Workspace) or anchor:FindFirstChild("TakeShenRelic") then return end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name, prompt.ActionText, prompt.ObjectText = "TakeShenRelic", "Take", "The Abbot's Relic"
	prompt.HoldDuration, prompt.MaxActivationDistance, prompt.RequiresLineOfSight = 1.5, LAKE_RELIC_DISTANCE, false
	InputMap.applyPrompt(prompt)
	prompt.Parent = anchor
	relicPrompts[prompt] = true
	showRelic(prompt, LakeRules.offered(lake.State))
	table.insert(connections, prompt.Triggered:Connect(function(player: Player)
		if not prompt.Enabled then return end
		local ok, reason = takeRelic(player.UserId, prompt)
		player:SetAttribute("AsuraResult", (if ok then "" else "!") .. reason)
	end))
	table.insert(connections, prompt.Destroying:Connect(function() relicPrompts[prompt] = nil end))
end

local function tickLake()
	if lake.State == "Dormant" then return end
	local gate = lakeGate()
	for userId in lake.Summoners do
		local s = sessions[userId]
		if not s or (gate and settled(s, gate.Boss)) then lake.Summoners[userId] = nil end
	end
	if next(lake.Summoners) == nil then
		local after = LakeRules.step(lake.State, "Abandoned", 0)
		if after ~= lake.State then
			if gate then AI.DespawnBoss(gate.Boss) end
			setLake(after)
			return
		end
	end
	local after = LakeRules.step(lake.State, "Tick", os.clock() - lake.Since)
	if after ~= lake.State then setLake(after) end
end

local function endFight(gateId: string, victory: boolean, wipe: boolean?)
	-- "8 Spirit Iron Ore, 1 Crimson Fire Gem": a short, stable list for the reward line (expansion C-01).
	local function materialList(materials: { [string]: number }): string
		local names = {}
		for name in materials do table.insert(names, name) end
		table.sort(names)
		local parts = {}
		for _, name in names do
			table.insert(parts, string.format("%d %s", materials[name], (string.gsub(name, "(%l)(%u)", "%1 %2"))))
		end
		return table.concat(parts, ", ")
	end
	local fight = fights[gateId]
	if not fight then
		return
	end
	fights[gateId] = nil
	setGate(gateId, false)
	if fight.Gate.Away then
		-- Winners stay and look around; if the boss was lost instead, whoever still stands is set back to the threshold.
		if victory then
			FarGate.won(gateId, os.clock())
		else
			for userId in fight.Participants do Characters.Teleport(userId, toCFrame(fight.Gate.Threshold)) end
		end
	elseif (fight.Gate.Summons or fight.Gate.Court) and victory then
		-- Put the survivors on the causeway before releasing the water under them; a court's victors leave by its gate.
		for userId in fight.Participants do
			local e = Characters.GetEntity(userId)
			if e and e.Fighter.State ~= "KO" and not e.Respawning then
				Characters.Teleport(userId, toCFrame(fight.Gate.Outside))
			end
		end
	end
	local keys = if fight.Gate.Summons then table.clone(lake.Summoners) else nil -- the lake forgets them as it falls asleep
	if fight.Gate.Summons then
		setLake(LakeRules.step(lake.State, if victory then "Felled" else "Wipe", 0))
	end
	EncounterHandoff.forget(fight.BossId) -- no cutscene lock outlives its fight
	local boss = World.Bosses[fight.BossId]
	for userId in fight.Participants do
		local s = sessions[userId]
		if s then
			s.Fight = nil
			s.Player:SetAttribute("AsuraEncounter", nil)
			if victory then
				-- Whoever fought on the lake without the relic has helped: paid once, but it is not their win.
				local helped = keys ~= nil and not keys[userId] and not s.Bosses[fight.BossId]
				local credited = not fight.Credited or fight.Credited[userId] == true
				if helped then
					s.Player:SetAttribute("AsuraResult", "LakeHelped")
				else
					if credited then s.Unpaid[fight.BossId] = nil elseif not s.Bosses[fight.BossId] then s.Unpaid[fight.BossId] = true end
					s.Bosses[fight.BossId] = true
				end
				publish(s)
				flush(s)
				enqueue(s, "BossDefeat", function(store: any): (boolean, string?)
					local ok, err, paid = store:RecordBossDefeat(userId, fight.BossId, boss.Essence, credited, helped)
					-- Expansion C-01: once the write lands, the earner alone hears what it paid (BossHud's reward line). A victory
					-- that paid nothing, or a refused write, sends no cue. An offline suite may load this without the per-player cue.
					if ok and paid and Characters.CueTo and (paid.essence > 0 or next(paid.materials) ~= nil) then
						Characters.CueTo(s.Player, "BossPaid", fight.BossEntity, { boss = fight.BossId,
							paid = { essence = paid.essence, materials = materialList(paid.materials), owed = paid.owed == true } })
					end
					return ok, err
				end, nil, true) -- kept: a win already on record pays nothing again
				if hasTelemetry then Telemetry.bossWon(s.Player, fight.BossId) end
			end
		end
	end
	local participants = {}
	for userId in fight.Participants do table.insert(participants, userId) end
	if victory then
		local height = if fight.Gate.Summons or fight.Gate.Court then boss.Spawn.Y else 3
		BossArenas.loot(Vector3.new(boss.Arena.Center.X, height, boss.Arena.Center.Z), boss.Essence)
	end
	Characters.Cue(if victory then "BossDefeated" else "BossReset", fight.BossEntity,
		-- wipe: every participant fell inside, so a boss's victory line may play; a leave or a lost boss is not one (sound chat, 11 Dec).
		{ boss = fight.BossId, gate = gateId, participants = participants, banner = boss.Victory or "GREAT FOE VANQUISHED", essence = boss.Essence,
			wipe = not victory and wipe == true })
	if not victory then
		AI.DespawnBoss(fight.BossId)
		if fight.Gate.Summons and running and next(lake.Summoners) ~= nil then task.spawn(AI.PreviewBoss, fight.BossId) end
	end
end

-- The fight itself: he rises for them, his health and his music with him.
local function engage(fight: Fight, list: { number }): number?
	local entity = AI.SpawnBoss(fight.BossId, list)
	if not entity then return nil end
	fight.BossEntity, fight.Stalking = entity, nil
	for _, userId in list do
		local s = sessions[userId]
		if s then s.Player:SetAttribute("AsuraEncounter", fight.BossId) end
	end
	return entity
end
local function announceSeal(fight: Fight, list: { number })
	local gate = fight.Gate
	Characters.Cue("FogGateSealed", fight.BossEntity, { gate = gate.Id, boss = fight.BossId, title = World.Bosses[fight.BossId].Title, participants = list })
end

local function startFight(gate: FogGate, entrants: { number })
	local boss = World.Bosses[gate.Boss]
	local participants: { [number]: boolean } = {}
	local list: { number } = {}
	for _, userId in entrants do
		participants[userId] = true
		table.insert(list, userId)
	end
	for userId, s in sessions do
		local position = entityPosition(userId)
		local e = Characters.GetEntity(userId)
		if not participants[userId] and e and e.Fighter.State ~= "KO" and not e.Respawning and not Characters.IsInDuel(userId)
			and position and (inBounds(gate.Field or (if gate.Summons then gate.Trigger else boss.Arena), position) or (gate.Muster ~= nil and inBounds(gate.Muster, position)))
			and (not settled(s, boss.Id) or victorOf(s, gate)) and not s.Fight and admits(s, gate)
			and not (gate.Away and FarGate.moving(userId)) then
			participants[userId] = true
			table.insert(list, userId)
		end
	end
	if gate.Summons then
		-- Anselm rises only for his relic: someone who lifted it must stand on the water. The others are told once, except his
		-- victors: they wait for a friend, and the relic is no use to them.
		local held = false
		for _, userId in list do held = held or lake.Summoners[userId] == true end
		if not held then
			for _, userId in list do
				local s = sessions[userId]
				if s and not settled(s, gate.Boss) and s.LakeTold ~= lake.Since then
					s.LakeTold = lake.Since
					s.Player:SetAttribute("AsuraResult", "!RelicFirst")
				end
			end
			return
		end
	elseif gate.Court then
		-- R-04: a victor fights only beside a friend; with no one who has yet to fell the boss, the victors stay out.
		local helped = false
		for _, userId in list do
			local s = sessions[userId]
			if s and not victorOf(s, gate) then helped = true end
		end
		if not helped then
			return
		end
	end
	if gate.Court then
		-- A court's party goes in together: whoever was taken from the forecourt stands beside the opener, inside.
		local k = 0
		for _, userId in list do
			local position = entityPosition(userId)
			if position and not inBounds(boss.Arena, position) then
				k += 1
				local i = gate.Inside
				local dx = (if k % 2 == 1 then 4 else -4) * ((k + 1) // 2)
				Characters.Teleport(userId, toCFrame({ X = i.X + dx, Y = i.Y, Z = i.Z, Yaw = i.Yaw }))
			end
		end
	end
	local fight: Fight = { Gate = gate, BossId = boss.Id, BossEntity = 0, Participants = participants, StartedAt = Characters.Now() }
	if gate.Meet then
		-- He only comes nearer yet: `updateGates` lets the fight itself begin. AI.StalkBoss, once there is one, walks him.
		local waiting = AI.PreviewBoss(boss.Id)
		if not waiting then return end
		fight.BossEntity, fight.Stalking = waiting, true
	elseif not engage(fight, list) then
		return
	end
	fights[gate.Id] = fight
	for userId in participants do
		local s = sessions[userId]
		if s then s.Fight = gate.Id end
	end
	setGate(gate.Id, true)
	if gate.Summons then
		setLake(LakeRules.step(lake.State, "Enter", 0))
	end
	if not fight.Stalking then announceSeal(fight, list)
	elseif (AI :: any).StalkBoss then (AI :: any).StalkBoss(boss.Id, list) end
end

-- R-04: a victor's press with a friend ready in the forecourt or the fight box. The friend is taken in with them at the seal
-- (startFight); the victor goes in only on that roster. Same refusals as traverseGate for the rest.
local function helpFriend(userId: number, gate: FogGate): (boolean, string)
	local e = Characters.GetEntity(userId)
	if not e then return false, "Unavailable" end
	if fights[gate.Id] then return false, "ArenaOccupied" end
	if (e.Root.Position - toCFrame(gate.Placement).Position).Magnitude > 28 then return false, "TooFar" end
	if not courtReady(gate) then return false, "Unavailable" end
	Characters.Teleport(userId, toCFrame(gate.Inside))
	startFight(gate, { userId })
	if not fights[gate.Id] then
		Characters.Teleport(userId, toCFrame(gate.Outside))
		return false, "Unavailable"
	end
	return true, "FogTraversed"
end

-- A far arena's gate (gate.Away): the step in and the step back out both go through FarGate.
local farDeps: any = {
	Player = function(id: number): any return if sessions[id] then sessions[id].Player else nil end,
	Position = entityPosition,
	Able = function(id: number): boolean
		local s, e = sessions[id], Characters.GetEntity(id)
		return running and s ~= nil and not s.Leaving and s.Fight == nil and e ~= nil and e.Fighter.State ~= "KO" and e.Fighter.State ~= "DeathblowVictim" -- a hold would end the finish, and its death with it
			and not e.Respawning and not Characters.IsInDuel(id)
	end,
	Hold = function(id: number, seconds: number) Characters.Cinematic(id, seconds) end,
	Move = function(id: number, to: CFrame) Characters.Teleport(id, to) end,
	Veil = function(id: number, seconds: number)
		-- no name: a name is announced as an arrival at a checkpoint
		Characters.Cue("PortalTransit", id, { to = "", name = "", fade = seconds })
	end,
	Stream = function(player: any, from: Vector3?, to: Vector3): any return PreStream.start(player, from, to) end,
	Wait = function(seconds: number) task.wait(seconds) end,
}

-- Everyone at the gate who may enter goes along; a victor only beside someone who has yet to fell the boss (R-04). A fight under
-- way does not shut the gate: who comes later arrives at the threshold and watches.
local function stepIn(userId: number, gate: FogGate): (boolean, string)
	local s = sessions[userId]
	local door = toCFrame(gate.Placement).Position
	local at = entityPosition(userId)
	if FarGate.moving(userId) or not at then return false, "Moving" end
	if (at - door).Magnitude > 28 then return false, "TooFar" end
	if not admits(s, gate) or not courtReady(gate) then return false, "Unavailable" end
	local group, victors, fresh = { userId }, {}, not settled(s, gate.Boss)
	for otherId, other in sessions do
		local p = entityPosition(otherId)
		if otherId == userId or not p or not farDeps.Able(otherId) or not admits(other, gate) then continue end
		local here = (p - door).Magnitude <= 28
		if settled(other, gate.Boss) then
			if here then table.insert(victors, otherId) end
		elseif here then
			fresh = true
			table.insert(group, otherId)
		elseif gate.Place and inBounds(gate.Place, p) then
			fresh = true -- a friend already waits inside
		end
	end
	if not fresh then return false, "BossFelled" end
	for _, id in victors do table.insert(group, id) end
	task.spawn(FarGate.travel, farDeps, group, gate.Threshold)
	return true, "FogTraversed"
end

-- The key at the threshold: back into the world, alone. Once the fight is sealed only winning or dying leads out.
local function stepOut(userId: number, gate: FogGate): (boolean, string)
	local s, at = sessions[userId], entityPosition(userId)
	if not s or not at or not gate.Threshold or FarGate.moving(userId) then return false, "Moving" end
	if s.Fight then return false, "InBossFight" end
	if not farDeps.Able(userId) then return false, "Moving" end
	if (at - toCFrame(gate.Threshold).Position).Magnitude > 28 then return false, "TooFar" end
	task.spawn(FarGate.travel, farDeps, { userId }, gate.Outside)
	return true, "FogTraversed"
end

-- Ten times a second, for a far gate: what its place needs besides the fight rules in updateGates.
local function tendFar(gate: FogGate, floor: number, fighting: boolean)
	local now = os.clock()
	local door = toCFrame(gate.Placement).Position
	local awaited = false
	for userId, s in sessions do
		local p = entityPosition(userId)
		if not p or not farDeps.Able(userId) then continue end
		local inside = gate.Place ~= nil and inBounds(gate.Place, p)
		if inside and p.Y < floor - FarGate.Sink and not FarGate.moving(userId) then
			Characters.Teleport(userId, toCFrame(gate.Threshold)) -- off the edge of the ice
		end
		local coming = not settled(s, gate.Boss) and admits(s, gate)
		local near = coming and not inside and (p - door).Magnitude <= FarGate.Near
		if FarGate.approach(gate.Id, userId, near, now) then PreStream.start(s.Player, nil, toCFrame(gate.Threshold).Position) end
		if near or (coming and inside) then awaited = true end
	end
	if awaited and not fighting and now >= (previewAt[gate.Id] or 0) and not FarGate.resting(gate.Id, now) and courtReady(gate) then
		previewAt[gate.Id] = now + 1
		task.spawn(AI.PreviewBoss, gate.Boss)
	end
end

local function traverseGate(userId: number, gate: FogGate): (boolean, string)
	local s, e = session(userId), Characters.GetEntity(userId)
	if not s or not e or e.Fighter.State == "KO" or e.Respawning then return false, "Unavailable" end
	if s.Fight or Characters.IsInDuel(userId) then return false, "InBossFight" end
	if gate.Away then return stepIn(userId, gate) end
	if victorOf(s, gate) and friendWaiting(userId, gate) then return helpFriend(userId, gate) end -- R-04
	if settled(s, gate.Boss) then return false, "BossFelled" end
	if fights[gate.Id] then return false, "ArenaOccupied" end
	if (e.Root.Position - toCFrame(gate.Placement).Position).Magnitude > 28 then return false, "TooFar" end
	-- A court's gate stays shut to a player without its Requires boss, and to everyone until the court is ready
	-- (openGate tells them which, in the court's words).
	if not admits(s, gate) or not courtReady(gate) then return false, "Unavailable" end
	Characters.Teleport(userId, toCFrame(gate.Inside))
	startFight(gate, { userId })
	if not fights[gate.Id] then
		Characters.Teleport(userId, toCFrame(gate.Outside))
		return false, "Unavailable"
	end
	return true, "FogTraversed"
end

-- gateId -> userId -> seen outside the arena since last inside it. The trigger lies inside the arena, so only a
-- player who walked in (armed) seals it; one already inside (fight reset, teleport) walking out never does.
local armed: { [string]: { [number]: boolean } } = {}
local cameIn: { [number]: Vector3 } = {} -- FogGate.Meet: where each walker came into the field

local function updateGates()
	tickLake()
	-- The fog gates and the courts' gates (World.CourtGates, expansion M4-01).
	local gates: { [string]: FogGate } = table.clone(World.FogGates)
	for id, gate in World.CourtGates or {} do gates[id] = gate end
	for gateId, gate in gates do
		local boss = World.Bosses[gate.Boss]
		-- Inside the arena, or (a court) on its grounds out to the outer walls but not in the forecourt before the door.
		local function trespass(p: Vector3): boolean
			return inBounds(boss.Arena, p) or (gate.Grounds ~= nil and inBounds(gate.Grounds, p) and not (gate.Muster ~= nil and inBounds(gate.Muster, p)))
		end
		-- Along the edge, past him: nobody reaches the far side of the wide ring without meeting him.
		local function wandered(userId: number, p: Vector3): boolean
			local from = cameIn[userId]
			return gate.Meet ~= nil and gate.Field ~= nil and from ~= nil and inBounds(gate.Field, p) and Vector3.new(p.X - from.X, 0, p.Z - from.Z).Magnitude >= gate.Meet.Wander
		end
		local fight = fights[gateId]
		local gateArmed = armed[gateId] or {}
		armed[gateId] = gateArmed
		local wasArmed: { [number]: boolean } = table.clone(gateArmed)
		-- Disarm only past a 2-stud margin: the trigger stops 1 stud short of the arena edge (z -8191 vs -8190), and a
		-- walker sampled in that strip was disarmed before ever reaching the trigger, so walking in never started the fight.
		local reach = { Center = gate.Trigger.Center, Size = { X = gate.Trigger.Size.X + 4, Y = gate.Trigger.Size.Y + 4, Z = gate.Trigger.Size.Z + 4 }, Radius = if gate.Trigger.Radius then gate.Trigger.Radius + 2 else nil }
		for userId in gateArmed do
			if not sessions[userId] then gateArmed[userId], cameIn[userId] = nil, nil end
		end
		for userId in sessions do
			local e = Characters.GetEntity(userId)
			if e then
				local p = e.Root.Position
				if gate.Field then
					-- The wide ring: a walk of 60 studs inside it leads to the trigger, so only standing within that disarms, and only by a fight.
					if fight then gateArmed[userId] = nil elseif not inBounds(reach, p) then gateArmed[userId] = true end
					if not gateArmed[userId] or not cameIn[userId] or not inBounds(gate.Field, p) then cameIn[userId] = p end
				elseif not inBounds(boss.Arena, p) then
					gateArmed[userId] = true
				elseif not inBounds(reach, p) then
					gateArmed[userId] = nil
				end
			end
		end
		-- Shen's waiting rig only enters combat once the lake can support the fighters.
		if fight == nil and (not gate.Summons or lake.State == "Stilled") then
			local entrants: { number } = {}
			for userId, s in sessions do
				local e = Characters.GetEntity(userId)
				if e and e.Fighter.State ~= "KO" and not e.Respawning and (not settled(s, boss.Id) or victorOf(s, gate)) and not s.Fight and not Characters.IsInDuel(userId)
					and wasArmed[userId] and (inBounds(gate.Trigger, e.Root.Position) or wandered(userId, e.Root.Position)) and admits(s, gate) then
					table.insert(entrants, userId)
				end
			end
			if gate.Away then
				-- Winners may stand inside for as long as they like: only someone who has yet to fell the boss starts it again.
				local fresh = false
				for _, userId in entrants do fresh = fresh or not settled(sessions[userId], boss.Id) end
				if not fresh or FarGate.resting(gateId, os.clock()) then entrants = {} end
			end
			if #entrants > 0 and courtReady(gate) then
				startFight(gate, entrants) -- startFight turns away a party of victors alone (R-04)
			end
			if gate.Court and not gate.Away and fights[gateId] == nil then
				-- The court's door and walls are the server's: whoever stands inside with no fight (a client that dropped the
				-- door, a teleport) is put back at the gate.
				for userId, s in sessions do
					local e = Characters.GetEntity(userId)
					if e and e.Fighter.State ~= "KO" and s.Fight == nil and trespass(e.Root.Position) then -- a fallen player lies where he fell until he wakes
						Characters.Teleport(userId, toCFrame(gate.Outside))
					end
				end
			end
			-- An open court has no walls to hide its guardian: it lies at rest on the floor once anyone nears the gate.
			if gate.OpenRim and fights[gateId] == nil and os.clock() >= (previewAt[gateId] or 0) then
				previewAt[gateId] = os.clock() + 1
				local door = toCFrame(gate.Placement).Position
				for userId in sessions do
					local position = entityPosition(userId)
					if position and (position - door).Magnitude <= OPEN_COURT_PREVIEW then
						if courtReady(gate) then task.spawn(AI.PreviewBoss, gate.Boss) end
						break
					end
				end
			end
		elseif fight ~= nil then
			local court = if gate.Court then Overworld.Courts[boss.Id] else nil
			local fallY = if court and court.OpenRim then court.Floor - court.FallBelow else nil
			local top = boss.Arena.Center.Y + boss.Arena.Size.Y / 2
			local living = 0
			for userId in fight.Participants do
				local e = Characters.GetEntity(userId)
				local s = sessions[userId]
				if not s or not e or e.Fighter.State == "KO" or e.Respawning then
					fight.Participants[userId] = nil
					EncounterHandoff.release(userId)
					if s then
						s.Fight = nil
						s.Player:SetAttribute("AsuraEncounter", nil)
						Characters.Cue("BossParticipantLeft", userId, { boss = boss.Id })
						if hasTelemetry then Telemetry.bossLost(s.Player, boss.Id, if e then "Fell" else "Left") end
					end
				else
					living += 1
					local position = e.Root.Position
					if fallY and position.Y < fallY then
						-- Death runs the normal KO flow. Zero health debounces deferred death signals.
						if e.Humanoid.Health > 0 then e.Humanoid.Health = 0 end
					elseif (not fallY or position.Y > top) and not inBounds(boss.Arena, position) then
						Characters.Teleport(userId, toCFrame(gate.Inside))
					end
				end
			end
			for userId, s in sessions do
				if not fight.Participants[userId] then
					local e = Characters.GetEntity(userId)
					if e and e.Fighter.State ~= "KO" and trespass(e.Root.Position) and s.Fight == nil then
						Characters.Teleport(userId, toCFrame(if gate.Away then gate.Threshold else gate.Outside))
					end
				end
			end
			local remaining: { number } = {}
			for userId in fight.Participants do
				table.insert(remaining, userId)
			end
			AI.SetBossTargets(fight.BossId, remaining)
			if BossRules.lifecycle(living, false, AI.IsBossPresent(fight.BossId)) == "Reset" then
				endFight(gateId, false, living == 0)
			elseif fight.Stalking and gate.Meet then
				local him = Characters.GetEntity(fight.BossEntity)
				local met = him ~= nil and (Characters.Now() - fight.StartedAt >= gate.Meet.Seconds or fight.Struck or him.Fighter.ActiveHP < him.Fighter.MaxHP)
				for _, userId in remaining do
					local e = Characters.GetEntity(userId)
					met = met or (him ~= nil and e ~= nil and Vector3.new(e.Root.Position.X - him.Root.Position.X, 0, e.Root.Position.Z - him.Root.Position.Z).Magnitude <= gate.Meet.Near)
				end
				if met then
					if engage(fight, remaining) then announceSeal(fight, remaining) else endFight(gateId, false) end
				end
			end
		end
		if gate.Away then tendFar(gate, boss.Spawn.Y - 3, fights[gateId] ~= nil) end
	end
end

-------------------------------------------------------------------------------------------------
-- Event wiring
-------------------------------------------------------------------------------------------------

-- A gate press from the prompt or the Interact key. When the court itself keeps its gate shut, it says why in its own
-- words (Overworld.Courts[...].Lines) through the dialogue toast and answers CourtSealed or CourtSettling, which have no
-- REASONS toast, so only the line shows; every other refusal (a fallen or respawning player included) keeps
-- traverseGate's reason code.
local dialogueRemote: RemoteEvent? = nil
local function openGate(userId: number, gate: FogGate): (boolean, string)
	local ok, reason = traverseGate(userId, gate)
	local court = if gate.Court then Overworld.Courts[gate.Boss] else nil
	local s, e = sessions[userId], Characters.GetEntity(userId)
	if ok or not court or reason ~= "Unavailable" or not s or not e or e.Fighter.State == "KO" or e.Respawning then
		return ok, reason
	end
	local code = if not admits(s, gate) then "CourtSealed" elseif not courtReady(gate) then "CourtSettling" else nil
	if not code then
		return ok, reason
	end
	local player = Players:GetPlayerByUserId(userId)
	local net = Shared:FindFirstChild("Net")
	dialogueRemote = dialogueRemote or (if net then net:FindFirstChild("DialogueIntent") :: RemoteEvent? else nil)
	if player and dialogueRemote and court then
		dialogueRemote:FireClient(player, { action = "Refused", message = if code == "CourtSealed" then court.Lines.Sealed else court.Lines.Settling })
	end
	return false, code :: string
end

-- An optional foe's one-time reward (World.Mobs[...].Reward: the Hollow-Bell Warden's gourd charge
-- and 400 Essence) goes to the killer and every living player standing in the fight with it. The
-- profile flag (world.minibosses) makes it once per player; later defeats pay only the mob's Essence.
local MINIBOSS_SHARE = 40
local function grantMinibossReward(mob: any, victimId: number, killer: Session?, region: string)
	local reward = mob.Reward
	local essence = Progression.regionEssence(reward.Essence, region)
	local victim = Characters.GetEntity(victimId)
	local recipients: { [number]: Session } = {}
	if killer then recipients[killer.UserId] = killer end
	for userId, s in sessions do
		local e = Characters.GetEntity(userId)
		if not s.Leaving and victim and e and e.Fighter.State ~= "KO" and not Characters.IsInDuel(userId)
			and (e.Root.Position - victim.Root.Position).Magnitude <= MINIBOSS_SHARE
			and AI.Earned(victimId, userId, if killer then killer.UserId else nil) then
			recipients[userId] = s
		end
	end
	for userId, s in recipients do
		if s.Minibosses[reward.Flag] then continue end
		s.Minibosses[reward.Flag] = true
		flush(s) -- commit live gourd charges first, so the new capacity is not overwritten
		enqueue(s, "MinibossReward", function(store: any): (boolean, string?)
			local ok, err, claimed = store:RecordMinibossDefeat(userId, reward.Flag, essence, reward.ElixirCapacity)
			if ok and claimed then
				local record = souls(userId)
				local gourd = if record then record.inventory.elixirs else nil
				local grew = gourd ~= nil and gourd.max > s.MaxElixirs
				if gourd and grew then
					s.MaxElixirs = gourd.max
					s.Elixirs = math.min(s.Elixirs + 1, s.MaxElixirs)
				end
				publish(s)
				Characters.Cue("MinibossReward", userId, { mob = mob.Id, banner = reward.Banner, essence = essence,
					gourd = grew, max = s.MaxElixirs })
			elseif ok then
				s.Minibosses[reward.Flag] = true -- already claimed on an earlier visit
				publish(s) -- the cleared-guards mirror (AsuraGuardsCleared) follows the settled flag
			else
				s.Minibosses[reward.Flag] = nil -- a failed write may retry on the next defeat
				publish(s)
			end
			return ok, err
		end)
	end
end

-- M2-03: a mob kill also pays every other player near the foe who took a tenth of its health (creator, 3 Dec) their
-- own Essence and ore, party or not. onEvent pays the killer; this pays only the others, and never mastery.
local function onPartyKill(event: any, _point: Vector3?)
	if event.Kind ~= "KO" or sessions[event.Target] then
		return
	end
	local agent = AI.GetAgent(event.Target)
	local victim = Characters.GetEntity(event.Target)
	if not agent or agent.Kind ~= "Mob" or agent.Essence <= 0 or not victim then
		return
	end
	local at = victim.Root.Position
	for userId, recipient in sessions do
		if userId == event.Source or recipient.Leaving or not recipient.Player.Parent or Characters.IsInDuel(userId) then
			continue
		end
		local entity = Characters.GetEntity(userId)
		if not entity or not entity.Model.Parent or entity.Fighter.State == "KO" or entity.Respawning
			or (entity.Root.Position - at).Magnitude > PartyScaling.RADIUS or not AI.Earned(event.Target, userId, event.Source) then
			continue
		end
		recipient.PendingOre = math.min(MAX_SAFE_INTEGER, recipient.PendingOre + 1)
		recipient.Unbanked = math.min(MAX_SAFE_INTEGER, recipient.Unbanked + agent.Essence)
		recipient.Player:SetAttribute("AsuraUnbanked", recipient.Unbanked)
	end
end

local function onEvent(event: any, _point: Vector3?)
	if event.Kind == "Evade" then -- while a boss only comes nearer nothing hurts him yet: a blow that finds him is an Evade of his, and brings the fight on
		for _, fight in fights do
			if fight.Stalking and event.Source == fight.BossEntity and fight.Participants[event.Target] then fight.Struck = true end
		end
	end
	if event.Kind ~= "KO" then
		return
	end
	local victimSession = sessions[event.Target]
	if victimSession then
		if not victimSession.Leaving and not Characters.IsInDuel(event.Target) then
			onPlayerDeath(victimSession)
		end
		return
	end
 local agent = AI.GetAgent(event.Target)
 if not agent or agent.Essence <= 0 then return end -- the Sparring Phantom pays nothing (no farming)
 local killer=sessions[event.Source]
 if killer and (killer.Leaving or not killer.Player.Parent) then killer=nil end
 if killer and agent.Ledger and not agent.Ledger:earned(killer.UserId,event.Source) then killer=nil end -- M2-03: a tenth of the damage, or no reward
 if killer then
  local fighter=Characters.GetFighter(event.Source)
  local weapon=if fighter then fighter.Weapon else "Jian"
  local xp=if agent.Kind=="Mob" then 30 else 250
  killer.PendingMastery[weapon]=math.min(MAX_SAFE_INTEGER,(killer.PendingMastery[weapon] or 0)+xp)
  killer.PendingOre=math.min(MAX_SAFE_INTEGER,killer.PendingOre+1)
  if agent.Kind=="Mob" then
   killer.Unbanked=math.min(MAX_SAFE_INTEGER,killer.Unbanked+agent.Essence)
   killer.Player:SetAttribute("AsuraUnbanked",killer.Unbanked)
  end
 end
 local mob=if agent.Kind=="Mob" and agent.Definition then World.Mobs[agent.Definition] else nil
 if mob and mob.Reward then grantMinibossReward(mob,event.Target,killer,agent.Region) end
end

local function onBossDefeated(bossId: string, _entityId: number)
	local ledger = AI.BossLedger(bossId)
	for gateId, fight in fights do
		if fight.BossId == bossId then
			if ledger then
				local credited: { [number]: boolean } = {}
				for userId in fight.Participants do
					credited[userId] = ledger:earned(userId, nil)
				end
				fight.Credited = credited
			end
			endFight(gateId, true)
		end
	end
end

local function onPlayerAdded(id: number, kind: Characters.EntityKind)
	if kind ~= "Player" then
		return
	end
	local s = session(id)
	if not s then
		return
	end
	local record = souls(id)
	local stain = record and record.world.bloodstain
	if stain and s.Stain == nil then
		placeStain(s, stain)
	end
	publish(s)
end

-- Every admission (respawn or rejoin) opens a new life and refreshes region and resource state.
local function onCharacterSpawned(id: number, kind: Characters.EntityKind)
	local s = if kind == "Player" then session(id) else nil
	if not s then
		return
	end
	Recovery.spawned(s)
	-- This runs inside CharacterAdded, before the engine parents the new body, so the live lookup is
	-- still nil; the placed root already stands at the wake point. A nil here cleared the region and
	-- replayed the region banner on every respawn.
	local placed = Characters.Entities()[id]
	local position = if placed then placed.Root.Position else nil
	local region = if position then World.regionAt(position.X, position.Y, position.Z) else nil
	if region ~= s.Region then
		s.Region = region
		s.Player:SetAttribute("AsuraRegion", region)
	end
	publish(s)
end

-- Overworld.GroundFirst: each foe rises as soon as its own ground stands, so those round a player never wait for a region far away.
local function populate()
	local waiting: { any } = {}
	for _, id in World.RegionOrder do
		for _, entry in World.spawnsIn(id) do
			table.insert(waiting, entry)
		end
	end
	while running and #waiting > 0 do
		local map = Workspace:FindFirstChild(Overworld.Root)
		local later = {}
		for _, entry in waiting do
			if not running then
				return
			elseif map and Overworld.Regions[entry.Region] and not (map:GetAttribute("SiteReady_Spawn_" .. entry.Id) or map:GetAttribute("AllReadySeconds")) then
				table.insert(later, entry)
			else
				if map and Overworld.Regions[entry.Region] and not map:GetAttribute("SiteReady_Spawn_" .. entry.Id) then
					warn("[World] Ground under " .. entry.Id .. " never became ready; not spawned.") -- the whole map is written and his mark never came
				end
				AI.SpawnMob(entry.Id)
				task.wait()
			end
		end
		waiting = later
		task.wait(0.25)
	end
end

local function hooks(): Characters.Hooks
	return {
		RespawnPoint = function(userId: number): CFrame?
			local s = session(userId)
			local altar = if s then World.Altars[s.ActiveAltar] else nil
			return toCFrame((altar or World.startingAltar()).Spawn)
		end,
		WakeReady = function(userId: number): boolean
			local s = session(userId)
			local altar = if s then World.Altars[s.ActiveAltar] else nil
			return PreStream.Ground == nil or PreStream.Ground(userId, toCFrame((altar or World.startingAltar()).Spawn).Position)
		end,
		Stats = function(userId: number): any
			local record = souls(userId)
			return if record then ProfileStore.DeriveStats(record) else nil
		end,
		Loadout = function(userId: number): (string?, string?)
			local record = souls(userId)
			if not record then
				return nil, nil
			end
			return record.inventory.mainhand, record.inventory.offhand
		end,
		CanEquip = function(userId: number, weapon: string): boolean
			local record = souls(userId)
			return record ~= nil and record.inventory.weapons[weapon] == true and Weapons.Weapons[weapon] ~= nil
		end,
		Skip = function(userId: number, missed: string?): (boolean, string)
			local s = sessions[userId]
			if s and s.Wake and missed == "Missed" then s.Wake.Missed = true end
			return EncounterHandoff.skip(userId)
		end,
		Rest = function(userId: number): (boolean, string)
			local s = session(userId)
			local position = entityPosition(userId)
			if not s or not position then
				return false, "Unavailable"
			end
			local altar = nearestAltar(position)
			if not altar then
				return false, "NoAltar"
			end
			return restAt(s, altar)
		end,
		Heal = function(userId: number): (boolean, string)
			local s = session(userId)
			if not s then
				return false, "Unavailable"
			end
			return drink(s)
		end,
		Interact = function(userId: number): (boolean, string)
			local s = session(userId)
			local position = entityPosition(userId)
			if not s or not position then
				return false, "Unavailable"
			end
			local part = s.Stain
			if part and (position - part.Position).Magnitude <= INTERACT_RADIUS + PROMPT_SLACK then
				return recoverStain(s)
			end
			for _, gates in { World.FogGates, World.CourtGates } do
				for _, gate in gates do
					local gatePart = gateParts[gate.Id]
					if gatePart and (position - gatePart.Position).Magnitude <= GATE_RADIUS + PROMPT_SLACK then return openGate(userId, gate) end
				end
			end
			local far = Overworld.awayAt and Overworld.awayAt(position.X, position.Y, position.Z)
			local back = far and gateParts[far.Gate.Id .. "_Return"]
			if back and (position - back.Position).Magnitude <= GATE_RADIUS + PROMPT_SLACK then return stepOut(userId, far.Gate) end
			local altar, distance = nearestAltar(position)
			if altar and distance <= altar.Radius + PROMPT_SLACK then
				return restAt(s, altar)
			end
			for _, handler in interactables do
				local ok, handled, reason = pcall(handler, userId, position)
				if ok and handled ~= nil then
					return handled, reason or "Interacted"
				end
			end
			return false, "NothingNearby"
		end,
		LevelUp = function(userId: number, attribute: string): (boolean, string)
			local s = session(userId)
			if not s then
				return false, "Unavailable"
			end
			return levelUp(s, attribute)
		end,
		Swap = function(userId: number): (boolean, string)
			local s = session(userId)
			if not s then
				return false, "Unavailable"
			end
			return swap(s)
		end,
		Travel = function(userId: number, altarId: string): (boolean, string)
			local s = session(userId)
			if not s then
				return false, "Unavailable"
			end
			return travel(s, altarId)
		end,
	}
end

-------------------------------------------------------------------------------------------------
-- Lifecycle
-------------------------------------------------------------------------------------------------

function WorldService.Start()
	assert(not running, "WorldService already started")
	running = true
	AI.SetFirstTime(function(userId: number, scene: string): boolean return WorldService.ReadFind(userId, scene) == "Read" end)
	local root = Workspace:FindFirstChild(Config.Names.Root) or Instance.new("Folder")
	if not root.Parent then
		root.Name = Config.Names.Root
		root.Parent = Workspace
	end
	local worldRoot = folder("World", root)
	worldFolder = worldRoot
	registerGroups()
	buildGreybox(worldRoot)
	local altarsFolder = folder("Altars", worldRoot)
	for id, altar in World.Altars do
		local prompt = buildAltar(altar, altarsFolder)
		table.insert(connections, prompt.Triggered:Connect(function(player: Player)
			local s = session(player.UserId)
			if s then
				local ok, reason = restAt(s, World.Altars[id])
				player:SetAttribute("AsuraResult", (if ok then "" else "!") .. reason)
			end
		end))
	end
	BossArenas.build(worldRoot)
	local gatesFolder = folder("FogGates", worldRoot)
	for _, gate in World.FogGates do
		if gate.Summons then continue end -- no wall, no mist prompt: the relic opens it
		buildGate(gate, gatesFolder)
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText, prompt.ObjectText, prompt.HoldDuration = "Traverse the Mist", World.Bosses[gate.Boss].Name, 0.35
		InputMap.applyPrompt(prompt)
		prompt.RequiresLineOfSight = false -- the summit wall sits inside the pad's blend slope; terrain would hide the prompt
		prompt.MaxActivationDistance, prompt.Parent = GATE_RADIUS, gateParts[gate.Id]
		table.insert(connections, prompt.Triggered:Connect(function(player: Player)
			local ok, reason = traverseGate(player.UserId, gate)
			player:SetAttribute("AsuraResult", (if ok then "" else "!") .. reason) -- refusals toast via InterfaceController.REASONS
		end))
	end
	for _, gate in World.CourtGates do
		-- A court's door: the server opens it for a player who has felled the gate's Requires boss (expansion M4-01).
		buildGate(gate, gatesFolder)
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText, prompt.ObjectText, prompt.HoldDuration = "Open", "The Court Gate", 0.35
		InputMap.applyPrompt(prompt)
		prompt.RequiresLineOfSight = false
		-- At chest height on the door's outer face, not the middle of a 34-stud door.
		local wall = gateParts[gate.Id]
		local handle = Instance.new("Attachment")
		handle.Name, handle.Position, handle.Parent = "CourtGateHandle", Vector3.new(0, -wall.Size.Y / 2 + 4, 1), wall
		prompt.MaxActivationDistance, prompt.Parent = GATE_RADIUS, handle
		table.insert(connections, prompt.Triggered:Connect(function(player: Player)
			local ok, reason = openGate(player.UserId, gate)
			player:SetAttribute("AsuraResult", (if ok then "" else "!") .. reason)
		end))
		if gate.Away then
			-- The same veil on the far side, 10 studs behind whoever arrives.
			prompt.ActionText, prompt.ObjectText = "Step through", World.Bosses[gate.Boss].Name
			local t = gate.Threshold
			local mark = toCFrame(t) * CFrame.new(0, 0, 10)
			local far = table.clone(gate) :: any
			far.Id = gate.Id .. "_Return"
			far.Placement = { X = mark.X, Y = t.Y - 3 + gate.Size.Y / 2, Z = mark.Z, Yaw = t.Yaw }
			buildGate(far, gatesFolder)
			local back = Instance.new("ProximityPrompt")
			back.ActionText, back.ObjectText, back.HoldDuration = "Return", "The Way Back", 0.35
			InputMap.applyPrompt(back)
			back.RequiresLineOfSight = false
			local hold = Instance.new("Attachment")
			hold.Name, hold.Position, hold.Parent = "CourtGateHandle", Vector3.new(0, -gate.Size.Y / 2 + 4, -1), gateParts[far.Id]
			back.MaxActivationDistance, back.Parent = GATE_RADIUS, hold
			table.insert(connections, back.Triggered:Connect(function(player: Player)
				local ok, reason = stepOut(player.UserId, gate)
				player:SetAttribute("AsuraResult", (if ok then "" else "!") .. reason)
			end))
		end
	end
	setLake("Dormant")
	for _, anchor in CollectionService:GetTagged(LakeRules.RelicTag) do watchRelic(anchor) end
	table.insert(connections, CollectionService:GetInstanceAddedSignal(LakeRules.RelicTag):Connect(watchRelic))
	markGeometry(worldRoot)
	local arena = root:FindFirstChild(Config.Names.Arena)
	if arena then
		markGeometry(arena)
	end
	local markedFolders: { [string]: boolean } = {}
	for _, id in World.RegionOrder do
		local name = World.Regions[id].MapFolder
		if markedFolders[name] then continue end
		markedFolders[name] = true
		local map = Workspace:FindFirstChild(name, true)
		if map then
			markGeometry(map)
		end
	end
	pcall(function()
		(Workspace.Terrain :: any).CollisionGroup = WORLD_GROUP
	end)

	Characters.SetHooks(hooks())
	table.insert(disconnectors, Characters.Subscribe(onEvent))
	table.insert(disconnectors, Characters.Subscribe(onPartyKill))
	table.insert(disconnectors, Characters.OnEntityAdded(onPlayerAdded))
	table.insert(disconnectors, Characters.OnCharacterSpawned(onCharacterSpawned))
	table.insert(disconnectors, AI.OnBossDefeated(onBossDefeated))
	table.insert(disconnectors, Characters.OnStep(function(_now: number, _dt: number)
		tickCounter += 1
		-- The players' pass comes first, so a fault in the gates cannot stop the saves.
		if tickCounter % 60 == 0 then
			sweepSessions(os.clock())
		end
		if tickCounter % GATE_INTERVAL == 0 then
			updateGates()
		end
	end))
	table.insert(connections, Players.PlayerRemoving:Connect(function(player: Player)
		lake.Summoners[player.UserId] = nil
		local s = sessions[player.UserId]
		if not s then
			return
		end
		s.Leaving = true
		destroyStain(s)
		if lift then pcall(lift.Leaving, player.UserId) end -- M2-04: a held player's gourd refill, before the save
		flush(s)
		for gateId, fight in fights do
			if fight.Participants[player.UserId] then
				fight.Participants[player.UserId] = nil
				EncounterHandoff.release(player.UserId) -- whoever has skipped a scene waits no longer for one who left the game
				if hasTelemetry then Telemetry.bossLost(player, fight.BossId, "Left") end
				if next(fight.Participants) == nil then
					endFight(gateId, false)
				end
			end
		end
		if not s.Processing and not flushPending(s) then
			sessions[player.UserId] = nil
		end
	end))

	AI.SetStaysDownCheck(holdsGuardFlag) -- M5-04: before the regions are populated, so a beaten Warden is held from the start
	-- Rig creation yields on asset loads; populate regions off the startup path. One rig a frame: once a region's ground
	-- is written, its spawns stop waiting, and building them back to back cost the server two 0.5 s steps (5e-1, t 11-12).
	task.spawn(function()
		if Overworld.GroundFirst then
			populate()
			return
		end
		for _, id in World.RegionOrder do
			for _, entry in World.spawnsIn(id) do
				if running then
					AI.SpawnMob(entry.Id)
					task.wait()
				end
			end
		end
	end)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player.UserId, "Player")
	end
	-- Expansion M2-04: the Lift. Started here, so Bootstrap is untouched; without it a knockout behaves as before.
	local liftStarted, liftProblem = pcall(function()
		local module = script.Parent:FindFirstChild("LiftService")
		if not module then
			error("LiftService is missing")
		end
		local service = require(module :: ModuleScript) :: any
		service.Start({
			InBossFight = WorldService.IsInBossFight,
			Leaving = function(userId: number): boolean
				local s = sessions[userId]
				return s == nil or s.Leaving
			end,
			InCombat = function(userId: number): boolean
				return AI.IsHunting(userId) or WorldService.IsInBossFight(userId)
			end,
		})
		table.insert(disconnectors, service.Destroy)
		lift = service
	end)
	if not liftStarted then
		warn("[WorldService] Lift startup failed: " .. tostring(liftProblem))
	end
	local bellModule = script.Parent:FindFirstChild("BellService")
	if bellModule and bellModule:IsA("ModuleScript") then
		local bellStarted, bellProblem = pcall(function()
			local service = require(bellModule)
			service.Start()
			table.insert(disconnectors, service.Destroy)
		end)
		if not bellStarted then
			warn("[WorldService] Bell startup failed: " .. tostring(bellProblem))
		end
	end
	-- Expansion M1-04: the salt-road bandits' camp and cargo list. Started here so Bootstrap stays untouched.
	local saltRoadModule = script.Parent:FindFirstChild("SaltRoadCampService")
	if saltRoadModule and saltRoadModule:IsA("ModuleScript") then
		local saltRoadStarted, saltRoadProblem = pcall(function()
			local service = require(saltRoadModule) :: any
			service.Start({
				ReadFind = WorldService.ReadFind,
				RegisterInteractable = WorldService.RegisterInteractable,
			})
			table.insert(disconnectors, service.Destroy)
		end)
		if not saltRoadStarted then
			warn("[WorldService] Salt-road camp startup failed: " .. tostring(saltRoadProblem))
		end
	end
	-- Expansion M1-05: the stair deserters' toll box and ledger at Pass Foot. Started here so Bootstrap stays untouched.
	local stairPostModule = script.Parent:FindFirstChild("StairDeserterPostService")
	if stairPostModule and stairPostModule:IsA("ModuleScript") then
		local stairPostStarted, stairPostProblem = pcall(function()
			local service = require(stairPostModule) :: any
			service.Start({
				ReadFind = WorldService.ReadFind,
				RegisterInteractable = WorldService.RegisterInteractable,
			})
			table.insert(disconnectors, service.Destroy)
		end)
		if not stairPostStarted then
			warn("[WorldService] Stair deserter post startup failed: " .. tostring(stairPostProblem))
		end
	end
	local crewModule = script.Parent:FindFirstChild("RobberCrewService")
	if crewModule and crewModule:IsA("ModuleScript") then
		local crewStarted, crewProblem = pcall(function()
			local service = require(crewModule) :: any
			service.Start({
				ReadFind = WorldService.ReadFind,
				GrantDrop = WorldService.GrantCrewDrop,
				RegisterInteractable = WorldService.RegisterInteractable,
				GetSession = WorldService.GetSession,
			})
			table.insert(disconnectors, service.Destroy)
		end)
		if not crewStarted then
			warn("[WorldService] Robber crew startup failed: " .. tostring(crewProblem))
		end
	end
end

function WorldService.Destroy()
	running = false
	lift = nil
	AI.SetStaysDownCheck(nil)
	for _, disconnect in disconnectors do
		disconnect()
	end
	table.clear(disconnectors)
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	for gateId in fights do
		endFight(gateId, false)
	end
	local gate = lakeGate()
	if gate then AI.DespawnBoss(gate.Boss) end
	setLake("Dormant")
	for prompt in relicPrompts do prompt:Destroy() end
	for _, s in sessions do
		destroyStain(s)
	end
	table.clear(sessions)
	local root = worldFolder
	if root then
		root:Destroy()
		worldFolder = nil
	end
	table.clear(altarParts)
	table.clear(gateParts)
	table.clear(relicPrompts)
end

function WorldService.Refresh(userId: number)
 local s=session(userId);if s then publish(s) end
end

-- Blacksmith: refill the gourd outside the rest ritual (no enemy respawn, no checkpoint change).
function WorldService.RefillElixirs(userId: number): (boolean, string)
	local s = session(userId)
	if not s then
		return false, "Unavailable"
	end
	if s.Elixirs >= s.MaxElixirs then
		return false, "GourdFull"
	end
	s.Elixirs = s.MaxElixirs
	s.ElixirsDirty = true
	s.Player:SetAttribute("AsuraElixirs", s.Elixirs)
	flush(s)
	Characters.Cue("GourdRefilled", userId, { charges = s.Elixirs })
	return true, "Refilled"
end

function WorldService.RegisterInteractable(handler: Interactable): () -> ()
	table.insert(interactables, handler)
	return function()
		local index = table.find(interactables, handler)
		if index then
			table.remove(interactables, index)
		end
	end
end

function WorldService.GetSession(userId: number): any
	return sessions[userId]
end

-- A find that is read rather than walked to (the grave-robber ledger, expansion M1-03): it opens only after
-- the player earned the guard's reward (`after`, a world.minibosses flag) and records the discovery once. It
-- pays nothing. Returns "Read" the first time, "Known" after, "Locked" before the flag, "NoSession" otherwise.
-- Without `after` the find needs no flag (a hidden wall opened by hits, expansion M3-01).
function WorldService.ReadFind(userId: number, id: string, after: string?): string
	local s = sessions[userId]
	if not s or s.Leaving then
		return "NoSession"
	end
	if after and not s.Minibosses[after] then
		return "Locked"
	end
	if s.Discoveries[id] then
		return "Known"
	end
	s.Discoveries[id] = true
	publishDiscoveries(s)
	enqueue(s, "Discovery", function(store: any): (boolean, string?)
		return store:RecordDiscovery(s.UserId, id)
	end)
	return "Read"
end

function WorldService.GrantCrewDrop(userId: number, drop: Crews.Drop): boolean
	local s = sessions[userId]
	if not s or s.Leaving or not s.Player.Parent then
		return false
	end
	Crews.applyDrop(s, drop)
	s.Player:SetAttribute("AsuraUnbanked", s.Unbanked)
	return true
end

-- A find whose first reading pays (the cracked bowls, expansion M5-05, decision D12): the discovery and `reward` are saved
-- together in one transaction by the tablet rule (ProfileStore.RecordDiscovery), so a find is never kept without its pay
-- or paid twice; a reading before this card was unpaid and stays so. The find joins the live set, and the banked total
-- shows, only once the save confirms it. ReadFind above stays the unpaid path. Returns "Read" when a save was queued,
-- "Known" after, "NoSession" otherwise.
function WorldService.ReadPaidFind(userId: number, id: string, reward: number): string
	local s = sessions[userId]
	if not s or s.Leaving then
		return "NoSession"
	end
	if s.Discoveries[id] then
		return "Known"
	end
	enqueue(s, "Discovery", function(store: any): (boolean, string?)
		local ok, err = store:RecordDiscovery(s.UserId, id, reward)
		if ok then
			local saved = store:Souls(s.UserId)
			local found = saved and saved.world.discoveries
			if found and found[id] and not s.Discoveries[id] then
				s.Discoveries[id] = true
				publish(s) -- the banked Essence and the discovery list together
			end
		end
		return ok, err
	end)
	return "Read"
end

function WorldService.IsInBossFight(userId: number): boolean
	local s = sessions[userId]
	return s ~= nil and s.Fight ~= nil
end

return WorldService
