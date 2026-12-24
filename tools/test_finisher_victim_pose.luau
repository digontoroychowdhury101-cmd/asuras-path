--!nonstrict
-- The victim of a killing finish (creator 15 Dec, "Kill outright") goes from its finisher pose straight into the KO
-- fall: no idle or standing track plays between (16 Dec Play: the Unrelieved Guard stood upright for about 0.5 s as
-- "DEFEATED" showed, because the victim clip is shorter than the 1.6 s execution and released the idle stance).
-- Covers an enemy with its own Death clip (the monk), a body with none (a player finished in a duel; EnemyDissolve or
-- the respawn takes it), and a survivor (a boss, or any foe under the old rule), who still stands back up as before.
-- Real modules under Lune with engine services faked, as in test_alternate_heavy_clip; says nothing about the look.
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
local VICTIM = assert(Catalog.universal("Deathblow_Victim").Custom, "the victim clip is published")
local DEATH = assert(Catalog.character(MONK, "Death").Custom, "the monk's Death clip is published")
local MONK_IDLE = assert(Catalog.character(MONK, "Idle").Custom, "the monk's Idle is published")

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
local LENGTHS = {} -- every fake clip is 1 s, shorter than the 1.6 s execution, as the published victim clip is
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
			if position >= self.Length and not self.Looped then
				self.IsPlaying = false -- a one-shot stops at its end, as the engine's does (the release this test is about)
			end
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

-- Puts the fighter into the victim state the server sets at a finish, `hp` left, and publishes it.
local function finished(s, hp: number)
	local f = s.Fighter
	f.Move = nil
	f.ActiveHP = hp
	f.State, f.StateStart, f.StateEnd = "DeathblowVictim", clock, clock + Settings.Stun.DeathblowVictim
	s.Publish()
end
-- The ids of every track playing this frame.
local function playingIds(s): { [string]: boolean }
	local ids = {}
	for id, track in s.Tracks do
		if track.IsPlaying then
			ids[id] = true
		end
	end
	return ids
end
local function list(ids): string
	local out = {}
	for id in ids do
		table.insert(out, id)
	end
	table.sort(out)
	return table.concat(out, ",")
end
-- Runs the execution's frames. Returns the first frame on which anything but the victim clip (or, after it, the fall)
-- played, with what played, or nil.
local function runExecution(s, frames: number): (number?, string?)
	for i = 1, frames do
		s.Frame()
		local ids = playingIds(s)
		for id in ids do
			if id ~= VICTIM then
				return i, list(ids)
			end
		end
		if not ids[VICTIM] then
			return i, "nothing (victim clip released)"
		end
	end
	return nil, nil
end
local EXECUTION_FRAMES = math.floor(Settings.Stun.DeathblowVictim * 60) - 1

-------------------------------------------------------------------------------------------------
-- A. An ordinary foe with its own Death clip, killed by the finish
-------------------------------------------------------------------------------------------------

do
	local s = scene(Catalog, MONK)
	check("A-00 the monk stands on its Idle before the finish", playingIds(s)[MONK_IDLE] == true, list(playingIds(s)))
	finished(s, 0)
	local at, what = runExecution(s, EXECUTION_FRAMES)
	check("A-01 through the 1.6 s execution only the victim clip plays (no idle, no release)", at == nil, at and (("frame %d: %s"):format(at, what)))
	local victim = s.Tracks[VICTIM]
	check("A-02 the victim clip is held on its last frame", victim and victim.IsPlaying and victim.Speed == 0 and victim.TimePosition >= victim.Length - 0.1,
		victim and ("speed %s at %.2f of %.2f"):format(tostring(victim.Speed), victim.TimePosition, victim.Length))
	s.Fighter.State, s.Fighter.StateStart, s.Fighter.StateEnd = "KO", clock, math.huge
	s.Publish()
	s.Frame()
	local ids = playingIds(s)
	local death = s.Tracks[DEATH]
	check("A-03 on KO the monk's own fall plays", death and death.IsPlaying, list(ids))
	check("A-04 joined where it is already kneeling, not from its standing first frame", death and death.TimePosition >= 0.5 * death.Length,
		death and death.TimePosition)
	check("A-05 and nothing else plays: no idle between the kneel and the fall", not ids[MONK_IDLE] and not ids[VICTIM], list(ids))
	s.State:Destroy()
end

-------------------------------------------------------------------------------------------------
-- A2. A foe without clips of his own (film of 24 Dec: he stood up stiff before he tipped over) falls with a lent one. The server
-- keeps his Animator running by the same lookup, so every foe a player can fell must find one.
-------------------------------------------------------------------------------------------------

do
	for id in require("../src/shared/WorldDefinitions").Mobs do
		local fall = Catalog.character(id, "Death")
		check("A2-01 " .. id .. " has a fall on Roblox", fall and fall.Custom)
	end
	check("A2-02 only the fall is lent", Catalog.character("SaltRoadBandit", "Idle") == nil and Catalog.character(nil, "Death") == nil)
	local s = scene(Catalog, "SaltRoadBandit")
	finished(s, 0)
	local at, what = runExecution(s, EXECUTION_FRAMES)
	check("A2-03 through the execution only the victim clip plays", at == nil, at and (("frame %d: %s"):format(at, what)))
	s.Fighter.State, s.Fighter.StateStart, s.Fighter.StateEnd = "KO", clock, math.huge
	s.Publish()
	s.Frame()
	local fall = Catalog.character("SaltRoadBandit", "Death").Custom
	local track = s.Tracks[fall]
	check("A2-04 then he falls from his knees, and nothing else plays", list(playingIds(s)) == fall and track.TimePosition >= 0.5 * track.Length, list(playingIds(s)))
	s.State:Destroy()
end

-------------------------------------------------------------------------------------------------
-- B. A body with no Death clip (a player finished in a duel), killed by the finish
-------------------------------------------------------------------------------------------------

do
	local s = scene(Catalog, nil)
	finished(s, 0)
	local at, what = runExecution(s, EXECUTION_FRAMES)
	check("B-01 through the execution only the victim clip plays", at == nil, at and (("frame %d: %s"):format(at, what)))
	s.Fighter.State, s.Fighter.StateStart, s.Fighter.StateEnd = "KO", clock, math.huge
	s.Publish()
	for _ = 1, 30 do
		s.Frame()
	end
	local ids = playingIds(s)
	check("B-02 on KO the kneel is still held for the fold, and no idle plays", ids[VICTIM] and list(ids) == VICTIM, list(ids))
	s.Fighter.State, s.Fighter.StateStart, s.Fighter.StateEnd = "Idle", clock, math.huge
	s.Fighter.ActiveHP = s.Fighter.MaxHP
	s.Publish()
	for _ = 1, 10 do
		s.Frame()
	end
	check("B-03 a body that rises on the same model lets the kneel go", not playingIds(s)[VICTIM], list(playingIds(s)))
	s.State:Destroy()
end

-------------------------------------------------------------------------------------------------
-- C. A survivor (a boss, or any foe the finish leaves alive) stands back up as before
-------------------------------------------------------------------------------------------------

do
	local s = scene(Catalog, MONK)
	finished(s, 40)
	for _ = 1, EXECUTION_FRAMES do
		s.Frame()
	end
	local ids = playingIds(s)
	check("C-01 the survivor's victim clip plays out and is not held", not ids[VICTIM], list(ids))
	check("C-02 its stance stays underneath, so it stands back up at the clip's end as now", ids[MONK_IDLE] == true, list(ids))
	s.State:Destroy()
end

-------------------------------------------------------------------------------------------------
-- D. The fall is still loading when KO lands (16 Dec Play: the guard stood upright about 0.3 s)
-------------------------------------------------------------------------------------------------

do
	local s = scene(Catalog, MONK)
	finished(s, 0)
	runExecution(s, EXECUTION_FRAMES)
	local death = s.Tracks[DEATH]
	death.Length = 0 -- an AnimationTrack reports no length until its asset has loaded
	s.Fighter.State, s.Fighter.StateStart, s.Fighter.StateEnd = "KO", clock, math.huge
	s.Publish()
	for _ = 1, 5 do
		s.Frame()
	end
	local ids = playingIds(s)
	check("D-01 while the fall loads the kneel stays held: no bare rig, no idle", ids[VICTIM] and list(ids) == VICTIM, list(ids))
	death.Length = 1
	s.Frame()
	check("D-02 once loaded the fall joins where it kneels", death.IsPlaying and death.TimePosition >= 0.5 * death.Length, death.TimePosition)
	check("D-03 and nothing else plays", list(playingIds(s)) == DEATH, list(playingIds(s)))
	s.State:Destroy()
end

-------------------------------------------------------------------------------------------------
-- E. KO lands before the victim clip's last frame was held
-------------------------------------------------------------------------------------------------

do
	local s = scene(Catalog, MONK)
	finished(s, 0)
	runExecution(s, 30) -- half a second in: the clip is still kneeling, not yet held
	check("E-00 the victim clip is not yet held", not s.Tracks[VICTIM] or s.Tracks[VICTIM].Speed ~= 0)
	s.Fighter.State, s.Fighter.StateStart, s.Fighter.StateEnd = "KO", clock, math.huge
	s.Publish()
	s.Frame()
	local death = s.Tracks[DEATH]
	check("E-01 the fall still joins where it kneels, not from its standing first frame", death and death.IsPlaying and death.TimePosition >= 0.5 * death.Length,
		death and death.TimePosition)
	s.State:Destroy()
end

print(("test_finisher_victim_pose: %d passed, %d failed"):format(passed, failed))
if failed > 0 then
	error("test_finisher_victim_pose failed")
end
