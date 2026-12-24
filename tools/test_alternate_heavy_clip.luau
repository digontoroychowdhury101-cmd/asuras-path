--!nonstrict
-- Alternate heavies on the client (FighterAnimations MOVES). A fighter given an alternate heavy through
-- CombatRules Stats.HeavyMove (the monk's Hanging Palm, in WeaponSchema's Unarmed Alternates) plays its own clip for
-- that move, named by the suffix of the move's Animation, when its character set has one (AnimationCatalog
-- HangingPalm). Without that clip it plays its weapon's Heavy, never nothing. Real modules run under Lune with engine
-- services faked, as in test_jian_heavy_presentation, so this says nothing about how the clip looks in Studio.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox") :: any
local Combat = require("../src/simulation/CombatRules")
local Prediction = require("../src/simulation/LocalPrediction")
local Timing = require("../src/simulation/AnimationTiming")
local Foot = require("../src/simulation/FootStep")
local Strike = require("../src/simulation/StrikeGeometry")
local Weapons = require("../src/simulation/WeaponSchema")
local Settings = require("../src/shared/CombatSettings")
local Trajectories = require("../src/shared/StrikeTrajectories")
local Catalog = require("../src/shared/AnimationCatalog")

local V3, CF = roblox.Vector3, roblox.CFrame
local passed, failed = 0, 0
local function check(name: string, ok: any, detail: any?)
	if ok then
		passed += 1
	else
		failed += 1
		print("FAIL  " .. name .. (if detail ~= nil then "  (" .. tostring(detail) .. ")" else ""))
	end
end

local MONK = "CorruptWanderingMonk"
local PALM = "Unarmed_HangingPalm"
local palmMove = Weapons.Weapons.Unarmed.Moves[PALM]
local monkHeavy = assert(Catalog.character(MONK, "Heavy"), "the monk has a Heavy slot")
local monkHeavyId = assert(monkHeavy.Custom, "the monk's Heavy is authored")
local PALM_ID = "rbxassetid://4242" -- stands in for the uploaded clip

-- The monk's set with a HangingPalm slot, as AnimationCatalog builds one once its id is published.
local ownPalm = table.clone(monkHeavy)
ownPalm.Name, ownPalm.Custom = MONK .. ".HangingPalm", PALM_ID
local withPalm = setmetatable({
	character = function(definition, key)
		if definition == MONK and key == "HangingPalm" then
			return ownPalm
		end
		return Catalog.character(definition, key)
	end,
}, { __index = Catalog })

-- The monk's set as it was before the clip was published: no HangingPalm slot, so section C keeps its meaning
-- whatever the live catalog holds.
local withoutPalm = setmetatable({
	character = function(definition, key)
		if definition == MONK and key == "HangingPalm" then
			return nil
		end
		return Catalog.character(definition, key)
	end,
}, { __index = Catalog })

-------------------------------------------------------------------------------------------------
-- Harness: one server clock and engine services faked as in test_jian_heavy_presentation
-------------------------------------------------------------------------------------------------

local clock = 100
local quiet = { Connect = function() return { Disconnect = function() end, Connected = true } end }
local function finder(t)
	return setmetatable(t, { __index = { WaitForChild = function(self, n) return rawget(self, n) end } })
end
local player = {
	UserId = 1, Name = "Owner", CharacterAdded = quiet,
	GetAttribute = function() return nil end, GetAttributeChangedSignal = function() return quiet end,
}
local Workspace: any = {
	Children = {}, GetServerTimeNow = function() return clock end, WaitForChild = function() return nil end, GetAttribute = function() return nil end,
	Blockcast = function() return nil end,
	Raycast = function(_, origin, direction)
		if 0 > origin.Y or 0 < origin.Y + direction.Y then
			return nil
		end
		return { Position = V3.new(origin.X, 0, origin.Z) }
	end,
}
local Preference = {
	reduced = function() return false end, reducedMotion = function() return false end, reducedFlashes = function() return false end,
	flash = function(value) return value end, motion = function(value) return value end,
}
roblox.implementMethod("Workspace", "GetServerTimeNow", function() return clock end)

-- Engine services around one catalog: FighterAnimations reads its clips through whichever it is given.
local function environment(catalog: any, script: any?)
	local shared = finder({
		Simulation = finder({ CombatRules = Combat, LocalPrediction = Prediction, AnimationTiming = Timing, FootStep = Foot, WeaponSchema = Weapons,
			MoveSchema = require("../src/simulation/MoveSchema"), StrikeGeometry = Strike }),
		Shared = finder({ AnimationCatalog = catalog, WorldDefinitions = { Mobs = {} }, BossBodies = require("../src/shared/BossBodies"), StrikeTrajectories = Trajectories, CombatSettings = Settings,
			EffectsPreference = Preference, QuestRules = { Guard = "Fo01_A" } }),
	})
	local services = {
		Players = { LocalPlayer = player, PlayerAdded = quiet, GetPlayers = function() return {} end, GetPlayerFromCharacter = function() return nil end },
		Workspace = Workspace,
		CollectionService = { GetTagged = function() return {} end, GetInstanceAddedSignal = function() return quiet end },
		ReplicatedStorage = finder({ AsurasPath = shared }),
		RunService = { IsStudio = function() return false end },
		ContentProvider = { PreloadAsync = function() end },
	}
	return {
		game = { GetService = function(_, n) return assert(services[n], n) end },
		os = { clock = function() return clock end },
		task = { spawn = function() end, delay = function() end, defer = function() end, cancel = function() end },
		Vector3 = V3, Vector2 = roblox.Vector2, CFrame = CF, Enum = roblox.Enum, Color3 = roblox.Color3,
		Instance = { new = function(kind)
			if kind == "Animation" then return { AnimationId = "", Destroy = function() end } end
			return roblox.Instance.new(kind)
		end },
		RaycastParams = roblox.RaycastParams, Random = roblox.Random,
		require = function(m) return m end, warn = function(...) print("warn:", ...) end, script = script, workspace = Workspace,
	}
end
local function load(path: string, catalog: any, script: any?)
	return luau.load(fs.readFile(path), { debugName = path, environment = environment(catalog, script) })()
end

-- A fake AnimationTrack that advances by its speed.
local LENGTHS = { [PALM_ID] = palmMove.Timing.TotalSeconds, [monkHeavyId] = 1.2 }
local function newTrack(id: string)
	local t = { Animation = { AnimationId = id }, IsPlaying = false, Length = LENGTHS[id] or 1, Speed = 1, Looped = false, Played = 0 }
	local position = 0
	function t:Play(_, _, speed)
		self.IsPlaying = true
		self.Played += 1
		position = 0
		self.Speed = speed or 1
	end
	function t:Stop() self.IsPlaying = false end
	function t:Destroy() end
	function t:AdjustSpeed(speed) self.Speed = speed end
	function t:Advance(dt)
		if self.IsPlaying then
			position = math.min(position + self.Speed * dt, self.Length)
			if self.Length > 0 and position >= self.Length and not self.Looped then self.IsPlaying = false end
		end
	end
	return setmetatable(t, {
		__index = function(_, key) if key == "TimePosition" then return position end return nil end,
		__newindex = function(self, key, value)
			if key == "TimePosition" then
				position = value
			else
				rawset(self, key, value)
			end
		end,
	})
end

-- One Unarmed fighter of `definition`, published from a real Combat fighter to the real WorldStateController and
-- FighterAnimations, which read their clips through `catalog`.
local sampleTick = 0
local function scene(catalog: any, definition: string?, heavyMove: string?)
	local World = load("src/client/Controllers/WorldStateController.luau", catalog)
	local PlaybackScale = load("src/client/Controllers/PlaybackScale.luau", catalog)
	local ActorPose = load("src/client/Controllers/ActorPose.luau", catalog)
	local Fighter = load("src/client/Controllers/FighterAnimations.luau", catalog, { Parent = { PlaybackScale = PlaybackScale, ActorPose = ActorPose } })
	local state = World.new(finder({ StateSnapshots = { OnClientEvent = quiet } }))
	local fighter = Combat.new(1, "Unarmed", clock)
	if heavyMove then
		Combat.applyStats(fighter, { HeavyMove = heavyMove })
	end
	local root = roblox.Instance.new("Part")
	root.Size = V3.new(2, 2, 1)
	root.CFrame = CF.new(0, 3, 0)
	root.AssemblyLinearVelocity = V3.zero
	local model = roblox.Instance.new("Model")
	model.Parent = roblox.Instance.new("Folder")
	root.Parent = model
	if definition then
		model:SetAttribute("AsuraDefinition", definition)
	end
	local tracks = {}
	local animator = {
		LoadAnimation = function(_, animation)
			local track = newTrack(animation.AnimationId)
			tracks[animation.AnimationId] = track
			return track
		end,
		AnimationPlayed = quiet, GetPlayingAnimationTracks = function() return {} end,
	}
	local humanoid = { RigType = roblox.Enum.HumanoidRigType.R15, FindFirstChildOfClass = function() return animator end, GetState = function() return roblox.Enum.HumanoidStateType.Running end }
	local entity = { Id = 1, Model = model, Root = root, Humanoid = humanoid, Boss = false, Snapshot = nil, UpdatedAt = clock, Age = 0, Connections = {} }
	state.Entities[1] = entity
	local function publish()
		sampleTick += 2
		entity.Snapshot = Combat.unpackString(Combat.packString(fighter, clock, nil, sampleTick, clock))
		entity.UpdatedAt, entity.Age = clock, 0
	end
	publish()
	state:Step(1 / 60)
	local animations = Fighter.new(state)
	local function frame()
		state:Step(1 / 60)
		animations:Update(1 / 60)
		for _, track in tracks do
			track:Advance(1 / 60)
		end
		clock += 1 / 60
	end
	frame()
	return { State = state, Fighter = fighter, Entity = entity, Publish = publish, Frame = frame, Tracks = tracks }
end
local function swing(s, frames: number)
	assert(Combat.tryAttack(s.Fighter, "Heavy", clock))
	s.Publish()
	for _ = 1, frames do
		s.Frame()
	end
end
local function playing(s, id: string): boolean
	local track = s.Tracks[id]
	return track ~= nil and track.IsPlaying and track.Played > 0
end

-------------------------------------------------------------------------------------------------
-- A. The move and its clip key
-------------------------------------------------------------------------------------------------

check("A-01 the Hanging Palm is an Unarmed alternate heavy", palmMove ~= nil and palmMove.Kind == "Heavy"
	and palmMove.Id ~= Weapons.Weapons.Unarmed.Heavy.Id)
check("A-02 its Animation names the clip key HangingPalm", palmMove and string.match(palmMove.Animation or "", "%.(%w+)$") == "HangingPalm",
	palmMove and palmMove.Animation)
local published = Catalog.character(MONK, "HangingPalm")
if published then
	check("A-03 the monk's published HangingPalm slot plays in the Heavy's layer", published.Name == MONK .. ".HangingPalm"
		and published.Priority == monkHeavy.Priority and not published.Looped and published.Custom ~= nil)
else
	check("A-03 until its clip is published the monk has no HangingPalm slot, and a Heavy to fall back on", monkHeavy.Custom ~= nil)
end

-------------------------------------------------------------------------------------------------
-- B. The monk with its own clip plays it
-------------------------------------------------------------------------------------------------

do
	local s = scene(withPalm, MONK, PALM)
	swing(s, 20)
	check("B-01 the snapshot carries the alternate's move id", s.Entity.Snapshot.Move == PALM, s.Entity.Snapshot.Move)
	check("B-02 the monk's own Hanging Palm clip plays", playing(s, PALM_ID))
	check("B-03 and its Heavy does not", not playing(s, monkHeavyId))
	local palm = s.Tracks[PALM_ID]
	-- The clip is as long as the move (contact at Startup, TIMING_CONTRACT 7), so it runs on the server's clock.
	check("B-04 at 1x on the server's clock", palm and math.abs(palm.TimePosition - 20 / 60) <= 2 / 60 + 1e-6, palm and palm.TimePosition)
	s.State:Destroy()
end

-------------------------------------------------------------------------------------------------
-- C. Without the clip: the weapon's Heavy, never nothing
-------------------------------------------------------------------------------------------------

do
	local s = scene(withoutPalm, MONK, PALM)
	swing(s, 20)
	check("C-01 the monk without a Hanging Palm clip plays its own Heavy", playing(s, monkHeavyId))
	check("C-02 and loads no other attack clip", s.Tracks[PALM_ID] == nil)
	s.State:Destroy()

	-- A fighter with no character set has no own clip; the alternate takes the weapon's Heavy slot as the
	-- weapon's own heavy does, so both plays use the same tracks.
	local stock = scene(withPalm, nil, PALM)
	swing(stock, 20)
	local plain = scene(withPalm, nil, nil)
	swing(plain, 20)
	local function ids(t)
		local list = {}
		for id, track in t do
			if track.Played > 0 then
				table.insert(list, id)
			end
		end
		table.sort(list)
		return table.concat(list, ",")
	end
	check("C-03 a fighter without a set plays the alternate on its weapon's Heavy slot", ids(stock.Tracks) == ids(plain.Tracks),
		ids(stock.Tracks) .. " vs " .. ids(plain.Tracks))
	check("C-03 and never the monk's clip", stock.Tracks[PALM_ID] == nil)
	stock.State:Destroy()
	plain.State:Destroy()
end

-------------------------------------------------------------------------------------------------
-- D. Nothing changes for the weapon's own heavy
-------------------------------------------------------------------------------------------------

do
	local s = scene(withPalm, MONK, nil)
	swing(s, 20)
	check("D-01 an ordinary heavy still sends the weapon's own move id", s.Entity.Snapshot.Move == Weapons.Weapons.Unarmed.Heavy.Id, s.Entity.Snapshot.Move)
	check("D-02 and the monk plays its Heavy, not the Hanging Palm", playing(s, monkHeavyId) and s.Tracks[PALM_ID] == nil)
	s.State:Destroy()
end

-------------------------------------------------------------------------------------------------
-- E. The monk's tells: his stance and his warned blows show on his body, and only once their clips exist
-------------------------------------------------------------------------------------------------

do
	local TELLS = { "LongHand", "RaisedElbow", "Listening", "Reach", "OpenBack", "OpenOver", "LightLead", "RunningLead", "WeaponArtLead" }
	local ids, own = {}, {}
	for index, key in TELLS do
		local slot = assert(Catalog.character(MONK, key), key .. " has a slot")
		ids[key], own[key] = "rbxassetid://77" .. index, table.clone(slot)
		own[key].Custom = ids[key]
		LENGTHS[ids[key]] = 0.3
	end
	local withTells = setmetatable({ character = function(definition, key)
		return if definition == MONK and own[key] then own[key] else Catalog.character(definition, key)
	end }, { __index = Catalog })
	local guard = Catalog.character(MONK, "Guard").Custom
	local function stand(catalog, steps)
		local s = scene(catalog, MONK, nil)
		for _, step in steps do
			local f = s.Fighter
			f.State, f.StateStart, f.StateEnd = step[1], clock, clock + (step[3] or 1)
			f.ActionSeq = (f.ActionSeq or 0) + 1
			s.Entity.Model:SetAttribute("AsuraFoeTactics", true)
			s.Entity.Model:SetAttribute("AsuraFoeStance", step[2])
			s.Publish()
			for _ = 1, 6 do
				s.Frame()
			end
		end
		return s
	end
	local s = stand(withTells, { { "Blocking", "Guard" } })
	check("E-01 a shut guard is his guard", playing(s, guard) and not playing(s, ids.Listening))
	s = stand(withTells, { { "Blocking", "Guard" }, { "Blocking", "Listening" } })
	check("E-02 the listening hand replaces the guard", playing(s, ids.Listening) and not s.Tracks[guard].IsPlaying)
	s = stand(withTells, { { "Blocking", "Listening" }, { "Idle", nil } })
	check("E-03 and lets go in neutral", not s.Tracks[ids.Listening].IsPlaying)
	s = stand(withTells, { { "Blocking", "Listening" }, { "Idle", "Listening" } })
	check("E-03b but not while the server says it is still out", playing(s, ids.Listening))
	s = stand(withTells, { { "Blocking", "Reach" } })
	s.State:Sent(1, "WeaponArt")
	check("a press is known before any answer (it ends a slip on wet ground)", s.State.Pressed == clock)
	for _ = 1, 60 do s.Frame() end
	check("E-03c the reaching hand stays out past its clip's end, for as long as the server says so", playing(s, ids.Reach))
	LENGTHS[ids.Reach] = 0 -- met while the clip is still loading
	s = stand(withTells, { { "Blocking", "Reach" } })
	do local reach = s.Tracks[ids.Reach]
		reach.Length, reach.IsPlaying = 0.3, true -- and now it is here
		for _ = 1, 12 do s.Frame() end
		check("E-03e a hand whose clip was still loading goes out once it is there", reach.TimePosition > 0.15, reach.TimePosition)
	end
	LENGTHS[ids.Reach] = 0.3
	s = stand(withTells, { { "Blocking", "Reach" } })
	s.Tracks[ids.Reach].IsPlaying = false -- one long frame ran past its end
	for _ = 1, 30 do s.Frame() end
	check("E-03f nor does it drop when a long frame let the clip run out", playing(s, ids.Reach) and s.Tracks[ids.Reach].TimePosition > 0.25, s.Tracks[ids.Reach].TimePosition)
	s = stand(withTells, { { "Blocking", "Reach" }, { "Blocking", "Guard" } })
	check("E-03d and lets go when it does not", not playing(s, ids.Reach) and playing(s, guard))
	s = stand(withTells, { { "Blocking", "Guard" }, { "Blockstun", "Open", 0.5 } })
	check("E-04 a heavy through his guard throws him back", playing(s, ids.OpenBack) and not playing(s, ids.OpenOver))
	check("E-05 stretched over the opening", math.abs(s.Tracks[ids.OpenBack].Speed - 0.6) < 0.1, s.Tracks[ids.OpenBack].Speed)
	s = stand(withTells, { { "Blocking", "Reach" }, { "Blockstun", "Open", 0.7 } })
	check("E-06 a baited reach falls forward", playing(s, ids.OpenOver) and not playing(s, ids.OpenBack))
	s = stand(withTells, { { "Recovery", nil }, { "Blockstun", "Open", 0.9 } })
	check("E-07 so does a dodged blow", playing(s, ids.OpenOver))
	s = stand(withTells, { { "Blocking", "Guard" }, { "Blockstun", "Guard", 0.3 } })
	check("E-08 an ordinary block is not an opening", not playing(s, ids.OpenBack) and not playing(s, ids.OpenOver))

	local function warned(catalog, move, before, frames, old)
		local w = scene(catalog, MONK, nil)
		w.Entity.Model:SetAttribute("AsuraFoeTactics", not old or nil)
		local startup = Weapons.Weapons.Unarmed.Moves[move].Timing.StartupSeconds
		w.Entity.Model:SetAttribute("AsuraTelegraph", ("Heavy|%s|%.3f"):format(move, clock + before + startup))
		for _ = 1, frames do
			w.Frame()
		end
		return w
	end
	s = warned(withTells, "Unarmed_L1", 0.3, 9)
	check("E-09 a warned palm steps in first", playing(s, ids.LightLead) and math.abs(s.Tracks[ids.LightLead].TimePosition - 0.15) < 0.05,
		s.Tracks[ids.LightLead].TimePosition)
	s = warned(withTells, "Unarmed_L1", 0.3, 9, true)
	check("E-21 the old Monk never steps in", s.Tracks[ids.LightLead] == nil or s.Tracks[ids.LightLead].Played == 0)
	s = warned(withTells, "Unarmed_L1", 0.3, 24)
	check("E-10 and holds its last pose until the blow begins", s.Tracks[ids.LightLead].IsPlaying)
	assert(Combat.tryAttack(s.Fighter, "Light", clock))
	s.Publish()
	s.Frame()
	check("E-11 the blow takes over", not s.Tracks[ids.LightLead].IsPlaying)
	s = warned(withTells, "Unarmed_L1", 0.3, 9)
	s.Entity.Model:SetAttribute("AsuraTelegraph", nil)
	s.Frame()
	check("E-12 a dropped warning drops the step", not s.Tracks[ids.LightLead].IsPlaying)

	s = warned(withTells, "Unarmed_Running", 0.3, 9)
	check("E-15 the running knee has its own step in", playing(s, ids.RunningLead))
	s = warned(withTells, "Unarmed_L1", 0.3, 24)
	for _ = 1, 40 do
		s.Frame()
	end
	check("E-16 a blow that never comes does not freeze him", not s.Tracks[ids.LightLead].IsPlaying)
	s = warned(withTells, "Unarmed_L1", -3, 6)
	check("E-17 nor does an old warning met on arrival", s.Tracks[ids.LightLead] == nil or s.Tracks[ids.LightLead].Played == 0)
	s = warned(withTells, "Unarmed_L1", 0.3, 0)
	s.Entity.Model:SetAttribute("AsuraTelegraph", "Light|Unarmed_L1|1.2.3")
	check("E-18 a broken warning is ignored", pcall(s.Frame))

	s = stand(withTells, { { "Blocking", "Guard" }, { "Blockstun", "Open", 0.18 } })
	s.Fighter.StateEnd = s.Fighter.StateStart + 0.5 -- the block was sent first, the opening a tick later
	s.Publish()
	for _ = 1, 3 do
		s.Frame()
	end
	check("E-19 an opening that lengthens keeps its clip to the end", playing(s, ids.OpenBack) and s.Tracks[ids.OpenBack].Speed < 1, s.Tracks[ids.OpenBack].Speed)
	s = stand(withTells, { { "Blocking", "Guard" }, { "Blockstun", "Guard", 1 } })
	for _, stance in { "Reach", "Open" } do
		s.Entity.Model:SetAttribute("AsuraFoeStance", stance)
		s.Frame()
	end
	check("E-20 baited out of a block he still falls forward", playing(s, ids.OpenOver) and not playing(s, ids.OpenBack))

	local function palm(catalog, tactics)
		local w = scene(catalog, MONK, PALM)
		w.Entity.Model:SetAttribute("AsuraFoeTactics", tactics)
		swing(w, 3)
		return w
	end
	local live = Catalog.character(MONK, "HangingPalm").Custom
	check("E-22 the new Monk raises the long hand", playing(palm(withTells, true), ids.LongHand))
	check("E-23 the old one keeps his own", playing(palm(withTells, nil), live))
	check("E-24 as does the new one until the long hand is uploaded", Catalog.character(MONK, "LongHand").Custom ~= nil or playing(palm(Catalog, true), live))

	local before = stand(Catalog, { { "Blocking", "Listening" } })
	local published = Catalog.character(MONK, "Listening").Custom
	check("E-13 without a clip he keeps his guard", if published then playing(before, published) else playing(before, guard))
	before = stand(Catalog, { { "Blocking", "Guard" }, { "Blockstun", "Open", 0.5 } })
	check("E-14 and his block recoil", Catalog.character(MONK, "OpenBack").Custom ~= nil or playing(before, Catalog.character(MONK, "GuardImpact").Custom))
end

-------------------------------------------------------------------------------------------------
-- F. A body with a set of its own (AsuraClipSet): the new Monk wears his, wounded and at the last stand too
-------------------------------------------------------------------------------------------------

do
	local NEW = "CorruptWanderingMonk_V1"
	local ids, own = {}, {}
	local count = 0
	for key, slot in Catalog.Characters[NEW] do
		count += 1
		ids[key], own[key] = "rbxassetid://88" .. count, table.clone(slot)
		own[key].Custom = ids[key]
		LENGTHS[ids[key]] = 0.8
	end
	check("F-01 his set has the 31 moves", count == 31, count)
	local dressed = setmetatable({ character = function(set, key)
		return if set == NEW then own[key] else Catalog.character(set, key)
	end }, { __index = Catalog })
	local function monk(set, hurt, steps, speed)
		local s = scene(dressed, MONK, nil)
		s.Entity.Model:SetAttribute("AsuraClipSet", set)
		s.Entity.Model:SetAttribute("AsuraFoeTactics", true)
		s.Entity.Model:SetAttribute("AsuraFoeHurt", hurt)
		for _, step in steps do
			local f = s.Fighter
			f.State, f.StateStart, f.StateEnd = step[1], clock, clock + 1
			f.ActionSeq = (f.ActionSeq or 0) + 1
			s.Entity.Model:SetAttribute("AsuraFoeStance", step[2])
			s.Publish()
			for _ = 1, 30 do
				s.Entity.Root.CFrame *= CF.new(0, 0, -(speed or 0) / 60)
				s.Frame()
			end
		end
		return s
	end
	local old = Catalog.Characters[MONK]
	local s = monk(NEW, nil, { { "Idle" } })
	check("F-02 the new body stands in its own stance", playing(s, ids.Idle) and not playing(s, old.Idle.Custom))
	s = monk(nil, nil, { { "Idle" } })
	check("F-03 today's Monk in his", playing(s, old.Idle.Custom) and not playing(s, ids.Idle))
	s = monk("NoSuchSet", nil, { { "Idle" } })
	check("F-04 a set nobody has leaves him his own", playing(s, old.Idle.Custom))
	s = monk(nil, true, { { "Idle" } })
	check("F-05 wounded, today's Monk shows nothing new", playing(s, old.Idle.Custom))
	s = monk(NEW, true, { { "Idle" } })
	check("F-06 the new one stands wounded", playing(s, ids.HurtStance) and not playing(s, ids.Idle))
	s = monk(NEW, true, { { "Blocking", "Guard" } })
	check("F-07 and that is his guard too", playing(s, ids.HurtStance) and not playing(s, ids.Guard))
	s = monk(NEW, true, { { "Blocking", "Guard" }, { "Blocking", "Listening" } })
	check("F-08 the listening hand wins over it, and over the wounded stance", playing(s, ids.Listening) and not s.Tracks[ids.HurtStance].IsPlaying)
	s = monk(NEW, nil, { { "Idle" } }, 6)
	check("F-09 whole, he walks", playing(s, ids.Walk) and not playing(s, ids.HurtWalk))
	s = monk(NEW, true, { { "Idle" } }, 6)
	check("F-10 wounded, he limps", playing(s, ids.HurtWalk) and not playing(s, ids.Walk))
	s = monk(NEW, true, { { "Blocking", "Guard" } }, 6)
	check("F-11 behind his guard as well", playing(s, ids.HurtWalk) and not playing(s, ids.Guard))
	s = monk(NEW, true, { { "Idle", "Last" } })
	check("F-12 the last stand wins over the wounded stance", playing(s, ids.Last) and playing(s, ids.Idle) and not playing(s, ids.HurtStance))
	s = monk(NEW, true, { { "Idle", "Last" } }, 6)
	check("F-16 still walking in, his ordinary walk carries it", playing(s, ids.Last) and playing(s, ids.Walk) and not playing(s, ids.HurtWalk))
	s = monk(NEW, true, { { "Idle", "Last" }, { "Idle" } })
	check("F-13 and lets go when it is over, back to the wound", not s.Tracks[ids.Last].IsPlaying and playing(s, ids.HurtStance))
	s = monk(NEW, true, { { "Idle", "Last" } })
	swing(s, 3)
	check("F-14 a blow wins over both", playing(s, ids.Heavy) and not playing(s, ids.Last))
	s = monk(NEW, nil, { { "DeathblowVictim" } })
	check("F-15 executed, he kneels in his own way", playing(s, ids.Deathblow_Victim))
end

print(("test_alternate_heavy_clip: %d passed, %d failed"):format(passed, failed))
if failed > 0 then
	error("test_alternate_heavy_clip failed")
end
