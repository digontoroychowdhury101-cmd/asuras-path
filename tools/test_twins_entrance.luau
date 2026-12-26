--!nonstrict
-- Expansion M4-05 (the Twin Sentinels: entrance, oath and the pair's clue; audit ranks 5 to 7). Offline, through the real
-- modules where the game has them:
--   1. the entrance: the Intro shot frames both fighters, Zhao plays Intro then IntroReady, the Ox strikes maul on shield
--      from the close of his oath clip, and Shen's entrance is untouched (EncounterHandoffController, TwinsPresentation,
--      BossAnimations.present, BossCinematics, all loaded from source with stubbed engine services);
--   2. the exact full title;
--   3. iron and lightning moves sound different, tied to the server's cues (TwinsPresentation's scheduler);
--   4. the shared animation registry: every published clip of Zhao, the Ox, Shen and Wu is bound, and Zhao's exporter rebuilds
--      it from every ledger through tools/animation/registry_guard.py;
--   5. the clue: one carved line on the court's empty guard plinth, drawn from NarrativeCatalog, no reward;
--   6. the codex names the pair only after the first clear, through the real ProfileStore on an in-memory DataStore;
--   7. the sovereign, reward and ending keys stay as they were.
-- Run from the project root: lune run tools/test_twins_entrance.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local Vector3, CFrame, Instance = roblox.Vector3, roblox.CFrame, roblox.Instance

local passed, failed = 0, 0
local function check(name: string, condition: any, detail: any?)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name .. (if detail ~= nil then "  (" .. tostring(detail) .. ")" else "")) end
end
local function src(path: string): string return fs.readFile(path) end
local function has(path: string, text: string): boolean return string.find(src(path), text, 1, true) ~= nil end
local function exists(path: string): boolean return fs.isFile(path) end

-- The source with `env` as its globals (the boss_effects_scene pattern, inlined: lune_compat cannot nest helpers).
local function load(path: string, env: { [string]: any }): any
	local base = { Vector3 = Vector3, CFrame = CFrame, Instance = roblox.Instance, Enum = roblox.Enum, Color3 = roblox.Color3,
		Vector2 = roblox.Vector2, UDim2 = roblox.UDim2,
		math = math, table = table, string = string, type = type, typeof = typeof, tostring = tostring, tonumber = tonumber, pairs = pairs,
		ipairs = ipairs, next = next, pcall = pcall, error = error, assert = assert, select = select, setmetatable = setmetatable,
		getmetatable = getmetatable, rawget = rawget, print = print, warn = function() end, require = function(m) return m end }
	for k, v in env do base[k] = v end
	return luau.load(fs.readFile(path), { debugName = path, environment = base })()
end

local World = require("../src/shared/WorldDefinitions")
local Overworld = require("../src/shared/Overworld")
local BossBodies = require("../src/shared/BossBodies")
local Narrative = require("../src/shared/NarrativeCatalog")
local Attacks = require("../src/shared/BossAttackCatalog")
local AnimRules = require("../src/shared/BossAnimationRules")
local HandoffRules = require("../src/shared/BossHandoff")
local InputMap = require("../src/shared/InputMap")
local Assets = require("../src/shared/PresentationAssets")
local Ending = load("src/shared/EndingRules.luau", {})
local Arsenal = require("../src/shared/ArsenalCatalog")
local Armor = require("../src/shared/ArmorRules")
local Store = require("../src/server/ProfileStore")
local Profiles = require("../src/shared/ProfileSchema")

local DATA = "src/shared/TwinsPresentationData.luau"
local TWINS = "src/client/Controllers/TwinsPresentation.luau"
check("the Twins' presentation data module exists", exists(DATA))
check("the Twins' client presentation module exists", exists(TWINS))
if not (exists(DATA) and exists(TWINS)) then
	print(string.format("twins entrance: %d passed, %d failed", passed, failed))
	error("twins entrance regression failed")
end
local Data = require("../src/shared/TwinsPresentationData")
local boss = World.Bosses.TwinSentinels

-- A tiny world the client modules read: entities by id, each a model with attributes and a root.
local function entity(id: number, look: string, encounter: string?, at: any?)
	local attrs = { AsuraLookKey = look, AsuraEncounter = encounter, AsuraBossPhase = 1 }
	local model = { Name = look, Attrs = attrs }
	function model:GetAttribute(n) return self.Attrs[n] end
	function model:SetAttribute(n, v) self.Attrs[n] = v end
	local root = { Parent = model, CFrame = at or CFrame.new(), Position = (at or CFrame.new()).Position }
	function root:IsDescendantOf() return true end
	return { Id = id, Model = model, Root = root, Snapshot = { State = "Idle" } }
end
local entities = {}
local localEncounter = "TwinSentinels"
local clock, server = 0, 1000
local delayed = {}
local function runDue()
	table.sort(delayed, function(a, b) return a.At < b.At end)
	while delayed[1] and delayed[1].At <= server + 1e-9 do
		local item = table.remove(delayed, 1)
		local ok, problem = coroutine.resume(item.Thread)
		if not ok then error(problem, 0) end
	end
end
local function advance(seconds: number)
	local steps = math.max(1, math.floor(seconds / 0.05 + 0.5))
	for _ = 1, steps do
		clock += seconds / steps
		server += seconds / steps
		runDue()
	end
end
local fakeTask = {
	delay = function(t, fn)
		local thread = coroutine.create(fn)
		table.insert(delayed, { At = server + (t or 0), Thread = thread })
		return thread
	end,
	cancel = function(thread)
		for i, item in delayed do if item.Thread == thread then table.remove(delayed, i); return end end
	end,
}
local played, presented = {}, {}
local AudioStub = {}
function AudioStub.play(key, parent, volume, looped, pitch)
	table.insert(played, { Key = key, Parent = parent, Volume = volume, Pitch = pitch, At = server })
	return { RollOffMaxDistance = 0 }
end
function AudioStub.id(key) return Assets.Audio[key] or "" end
local AnimStub = {}
function AnimStub.present(model, action, from, priority)
	table.insert(presented, { Look = model.Attrs.AsuraLookKey, Action = action, From = from, Priority = priority, At = clock })
	if model.Attrs.NoClip then return nil end
	return { Length = if action == "Intro" then 2.4 elseif action == "IntroReady" then 0.6 else 2, TimePosition = from }
end
-- The light itself is TwinOath's (test_twin_oath); here only when it starts and ends.
local oaths = {}
local let = {}
local OathStub = { LetsGo = 2, letGo = function(id) table.insert(let, { Id = id, At = server }) end, preload = function() end, clear = function(o) if o then o.Ended = true end end,
	fallen = function(cue) local m = cue.Data.members; return m and (if m[1] == cue.Source then m[2] else m[1]) end,
	begin = function(cue) local o = { Source = cue.Source }; table.insert(oaths, o); return o end }
local state = { LocalId = 7 }
function state:Get(id) return entities[id] end
local own = { Snapshot = { State = "Idle" } }
function state:Own() return own end
local cueListener
function state:OnCue(f) cueListener = f; return function() end end

local Twins = load(TWINS, {
	game = { GetService = function(_, n)
		if n == "Players" then return { LocalPlayer = { GetAttribute = function(_, a) return if a == "AsuraEncounter" then localEncounter else nil end } } end
		return { WaitForChild = function() return { Shared = { WaitForChild = function(_, m) return m end } } end }
	end },
	script = { Parent = { WaitForChild = function(_, n) return n end } },
	require = function(m)
		if m == "TwinsPresentationData" then return Data elseif m == "SpatialAudio" then return AudioStub elseif m == "BossAnimations" then return AnimStub elseif m == "TwinOath" then return OathStub
		end
		return m
	end,
	os = { clock = function() return clock end, time = os.time },
	workspace = { GetServerTimeNow = function() return server end },
	task = fakeTask,
})

-- 1. The entrance -----------------------------------------------------------------------------------------------------
do
	-- The clips it asks for exist where the game binds them, at the lengths the plan assumes.
	local states = src("tools/animation/general_zhao/states.py")
	check("Zhao's Intro is a 2.4 s clip, the length of the Intro shot", string.find(states, 'clip("Intro", 2.4,', 1, true) ~= nil and HandoffRules.Shots.Intro == 2.4)
	check("Zhao's IntroReady (0.6 s) fits in the camera's return and the readable lead",
		string.find(states, 'clip("IntroReady", 0.6,', 1, true) ~= nil and 0.6 <= HandoffRules.Blend + HandoffRules.Lead)
	local bull = src("tools/animation/opening_cast/bull_clips.py")
	local transform = string.match(bull, "def transform%(%):(.-)\ndef ")
	check("the Ox's oath clip (2.0 s) beats maul on shield at 1.72 s", transform ~= nil and string.find(transform, 'Clip(KEY + "Transform", 2.0,', 1, true) ~= nil
		and string.find(transform, 'K(1.72, "whip"', 1, true) ~= nil and string.find(transform, "beats maul on shield", 1, true) ~= nil)
	local z, o = Data.Entrance.GeneralZhao, Data.Entrance.IronBull
	check("Zhao's entrance: Intro from its start at Action4, then IntroReady", z and z.Action == "Intro" and z.Start == 0 and z.From == 0
		and z.Priority == "Action4" and z.Then == "IntroReady")
	check("the Ox's entrance: his oath clip from 1.1 s, after he has risen, at Action4", o and o.Action == "Transform" and math.abs(o.From - 1.1) < 1e-9
		and o.Priority == "Action4" and o.Contact == 1.72)
	local beat = o.Start + (o.Contact - o.From)
	check("the shield strike lands at 1.4 s, as Zhao's head lifts and inside the shot", math.abs(beat - 1.4) < 1e-6 and beat < HandoffRules.Shots.Intro
		and math.abs(Data.beat(o) - beat) < 1e-9, beat)
	check("the strike clip ends inside the shot", o.Start + (2.0 - o.From) <= HandoffRules.Shots.Intro + 1e-9)
	check("only the Twins have an entrance plan", Data.Entrance.GrandmasterShen == nil and Data.Boss == "TwinSentinels")
	check("the cue's clips resolve to the looks' own slots, not a stand-in", AnimRules.resolve("GeneralZhao", 1, "Intro", nil, "R15",
		function(n) return if n == "AsuraBossAnimation_GeneralZhao_P1_Intro" then "rbxassetid://96106117705608" else nil end).Key == "GeneralZhao_P1_Intro")
	-- BossAnimations.present: only the look's own authored clip, never the Strike or stock stand-in.
	local anim = src("src/client/Controllers/BossAnimations.luau")
	check("BossAnimations.present plays only the look's own authored clip", string.find(anim, "function Animations.present(", 1, true) ~= nil
		and string.find(anim, 'resolved.Key == look .. "_P" .. phase .. "_" .. action', 1, true) ~= nil)
end

-- The handoff controller with the real TwinsPresentation, as the game wires them.
local camera = { BossShotState = nil, Log = {} }
function camera:BossShot(id, d) self.BossShotState = { Target = id, D = d }; table.insert(self.Log, "shot " .. tostring(id)) end
function camera:EndBossShot() self.BossShotState = nil end
local input = { OnCommand = nil, MenuOpen = false }
function input:SetMenu(open) self.MenuOpen = open end
function input:Label() return "E" end
local sent = {}
local pill = Instance.new("TextButton")
local Controller = load("src/client/Controllers/EncounterHandoffController.luau", {
	game = { GetService = function(_, n)
		if n == "Players" then return { LocalPlayer = { GetAttribute = function(_, a) return if a == "AsuraEncounter" then localEncounter else nil end } } end
		return { WaitForChild = function() return { Shared = { InputMap = InputMap } } end }
	end },
	NumberSequence = { new = function(v) return v end }, NumberSequenceKeypoint = { new = function(...) return { ... } end },
	script = { Parent = { WaitForChild = function(_, n) return n end } },
	require = function(m)
		if m == "SkarnScene" or m == "AnselmScene" then return { warm = function() end } end -- his scene has its own suite
		if m == "UiKit" then return { button = function() return pill end, shade = function(layer) local f = Instance.new("Frame"); f.Parent = layer; return f end } elseif m == "TwinsPresentation" then return Twins end
		return m
	end,
})
local handoff = Controller.new(state, camera, input, { Gui = (function() local g = Instance.new("ScreenGui"); g.DisplayOrder = 10; return g end)() }, function(a) table.insert(sent, a) end)
local court = Overworld.Courts.TwinSentinels
local zhaoAt = CFrame.new(court.Spawn.X, court.Spawn.Y, court.Spawn.Z) * CFrame.Angles(0, math.rad(court.Spawn.Yaw), 0)
local function spawnTwins()
	entities[-9] = entity(-9, "GeneralZhao", "TwinSentinels", zhaoAt)
	entities[-10] = entity(-10, "IronBull", "TwinSentinels", zhaoAt * CFrame.new(16, 0, 0))
end
local function intro(members, bossId)
	cueListener({ Kind = "BossIntro", Source = members[1], Time = server, Data = { boss = bossId or "TwinSentinels", title = boss.Title, phase = 1,
		members = members, participants = { 7 }, shot = HandoffRules.Shots.Intro } })
end
local function find(list, look, action)
	for _, p in list do if p.Look == look and p.Action == action then return p end end
	return nil
end
local function count(list, key)
	local n = 0
	for _, p in list do if p.Key == key then n += 1 end end
	return n
end

do
	spawnTwins()
	table.clear(presented); table.clear(played)
	intro({ -9, -10 })
	local shot = camera.BossShotState
	check("the Twins' entry shot frames both fighters, Zhao first", shot and shot.Target == -9 and shot.With and shot.With[1] == -9 and shot.With[2] == -10
		and #shot.With == 2 and shot.D == 2.4)
	check("the HUD steps aside for the shot; the Skip pill stays on its own layer (O-04)", handoff.Ui.Gui.Enabled == false
		and handoff.Layer.Enabled ~= false and handoff.Layer.DisplayOrder > handoff.Ui.Gui.DisplayOrder)
	handoff:Update()
	local zi = find(presented, "GeneralZhao", "Intro")
	check("Zhao's Intro plays from the shot's first frame at Action4", zi and zi.From == 0 and zi.Priority == "Action4" and zi.At == 0)
	check("the Ox holds still until his cue", find(presented, "IronBull", "Transform") == nil)
	for _ = 1, 16 do advance(0.05); handoff:Update() end -- to 0.8 s
	local ot = find(presented, "IronBull", "Transform")
	check("the Ox's shield strike starts 0.78 s in, from 1.1 s into his oath clip", ot and math.abs(ot.At - 0.78) <= 0.051 and math.abs(ot.From - (1.1 + ot.At - 0.78)) < 1e-6
		and ot.Priority == "Action4", ot and string.format("at %.2f from %.3f", ot.At, ot.From))
	check("Zhao's Intro is asked for once", #(function() local l = {} for _, p in presented do if p.Action == "Intro" then table.insert(l, p) end end return l end)() == 1)
	local start = server - clock
	for _ = 1, 14 do advance(0.05); handoff:Update() end -- to 1.5 s
	local clang
	for _, p in played do if p.Key == Data.Entrance.IronBull.Sound.Key then clang = p end end
	check("the shield strike sounds as the maul meets the shield (1.4 s), from the Ox", clang and math.abs((clang.At - start) - 1.4) <= 0.051
		and clang.Parent == entities[-10].Root, clang and string.format("%.3f", clang.At - start))
	check("the clang is an owned iron sound", Assets.Audio[Data.Entrance.IronBull.Sound.Key] ~= nil and Data.Entrance.IronBull.Sound.Key == "AnvilHammer")
	check("nothing steps into guard while the shot holds", find(presented, "GeneralZhao", "IntroReady") == nil)
	-- The shot ends on its own: control returns, Zhao steps into guard.
	advance(1.0)
	camera.BossShotState = nil
	handoff:Update()
	local ready = find(presented, "GeneralZhao", "IntroReady")
	check("when the shot ends, Zhao plays IntroReady from its start", ready and ready.From == 0 and ready.Priority == "Action")
	check("input reopens with the shot", not input.MenuOpen and #sent == 0)
	check("the HUD comes back with the shot's end", handoff.Ui.Gui.Enabled == true)
	check("the Ox has no IntroReady to ask for", find(presented, "IronBull", "IntroReady") == nil)
	handoff:Update(); advance(0.5); handoff:Update()
	check("the entrance runs once", #presented == 3, #presented)
end

-- A skip before the Ox's beat: Zhao goes straight to guard, the Ox's strike and its clang never start.
do
	table.clear(presented); table.clear(played)
	intro({ -9, -10 })
	handoff:Update()
	advance(0.3); handoff:Update()
	input.OnCommand("Light")
	check("a skip sends the Skip intent and ends the shot", sent[#sent] == "Skip" and camera.BossShotState == nil and not input.MenuOpen)
	check("a skip brings the HUD back", handoff.Ui.Gui.Enabled == true)
	check("a skip puts Zhao into guard at once", find(presented, "GeneralZhao", "IntroReady") ~= nil)
	for _ = 1, 30 do advance(0.05); handoff:Update() end
	check("after a skip the Ox does not start his strike late", find(presented, "IronBull", "Transform") == nil)
	check("after a skip no clang plays", count(played, "AnvilHammer") == 0)
end

-- A skip after the Ox's strike has begun: his clip plays on to its end, so its clang still lands, once.
do
	table.clear(presented); table.clear(played)
	intro({ -9, -10 })
	handoff:Update()
	for _ = 1, 20 do advance(0.05); handoff:Update() end -- 1.0 s: the strike is under way
	input.OnCommand("Light")
	for _ = 1, 20 do advance(0.05); handoff:Update() end
	check("a skip mid-strike keeps the strike's clang", find(presented, "IronBull", "Transform") ~= nil and count(played, "AnvilHammer") == 1)
	check("and still puts Zhao into guard once", #(function() local l = {} for _, p in presented do if p.Action == "IntroReady" then table.insert(l, p) end end return l end)() == 1)
end

-- The Twins not yet streamed in when the cue lands: the clips start when they appear, at the right point.
do
	entities[-9], entities[-10] = nil, nil
	table.clear(presented); table.clear(played)
	intro({ -9, -10 })
	handoff:Update()
	check("with neither fighter in the client's world yet, nothing plays", #presented == 0)
	advance(0.5)
	spawnTwins()
	handoff:Update()
	local zi = find(presented, "GeneralZhao", "Intro")
	check("Zhao's Intro starts when he appears, at the shot's time", zi and math.abs(zi.From - 0.5) < 1e-6, zi and zi.From)
	cueListener({ Kind = "BossReset", Source = -9, Time = server, Data = {} })
	for _ = 1, 30 do advance(0.05); handoff:Update() end
	check("a reset ends the entrance: no strike, no clang, no guard step", find(presented, "IronBull", "Transform") == nil and count(played, "AnvilHammer") == 0
		and find(presented, "GeneralZhao", "IntroReady") == nil)
	check("a reset brings the HUD back and reopens input", handoff.Ui.Gui.Enabled == true and not input.MenuOpen)
end

-- Death mid-shot: no guard step for a fallen player's view; the Ox's pending clang is dropped.
do
	table.clear(presented); table.clear(played)
	intro({ -9, -10 })
	handoff:Update()
	for _ = 1, 17 do advance(0.05); handoff:Update() end
	own.Snapshot.State = "KO"; handoff:Update(); own.Snapshot.State = "Idle"
	for _ = 1, 20 do advance(0.05); handoff:Update() end
	check("death mid-shot ends the entrance without a guard step or the clang", find(presented, "GeneralZhao", "IntroReady") == nil and count(played, "AnvilHammer") == 0)
	check("death mid-shot brings the HUD back", handoff.Ui.Gui.Enabled == true and not input.MenuOpen)
end

-- Leaving the encounter mid-shot: the HUD and input come back at once (O-04).
do
	table.clear(presented); table.clear(played)
	intro({ -9, -10 })
	handoff:Update()
	check("the HUD is hidden while the shot runs", handoff.Ui.Gui.Enabled == false and input.MenuOpen)
	cueListener({ Kind = "BossParticipantLeft", Source = state.LocalId, Time = server, Data = {} })
	check("leaving the encounter brings the HUD back and reopens input", handoff.Ui.Gui.Enabled == true and not input.MenuOpen)
end

-- Shen's entrance is exactly as it was: one boss framed alone, no entrance clips, no sounds.
do
	table.clear(presented); table.clear(played)
	entities[-20] = entity(-20, "GrandmasterShen", "GrandmasterShen")
	localEncounter = "GrandmasterShen"
	camera.BossShotState = nil
	cueListener({ Kind = "BossIntro", Source = -20, Time = server, Data = { boss = "GrandmasterShen", members = { -20 }, participants = { 7 }, shot = 2.4 } })
	handoff:Update()
	check("Shen's entry shot frames him alone, as before", camera.BossShotState and camera.BossShotState.Target == -20 and camera.BossShotState.With == nil)
	for _ = 1, 30 do advance(0.1); handoff:Update() end
	camera.BossShotState = nil; handoff:Update()
	check("Shen's entrance asks for no clip and plays no sound", #presented == 0 and #played == 0)
	cueListener({ Kind = "Telegraph", Source = -20, Time = server, Data = { move = "FlowingJian", kind = "PerilousThrust", impact = server + 1, ox = 0, oz = 0 } })
	advance(1.5)
	check("Shen's moves get no Twins sound", #played == 0)
	localEncounter = "TwinSentinels"
	-- A one-member intro for the Twins' id (no partner listed) is framed alone and plays nothing.
	camera.BossShotState = nil
	intro({ -9 })
	handoff:Update()
	check("a lone member is framed as before", camera.BossShotState and camera.BossShotState.With == nil and #presented == 0)
	camera.BossShotState = nil; handoff:Update()
end
check("Shen's camera path is unchanged in source", has("src/client/Controllers/BossCinematics.luau",
	"local view = target + entity.Root.CFrame.LookVector * (span * 1.4 + 6) + entity.Root.CFrame.RightVector * (span * 0.55 + 3.5) + Vector3.new(0, span * 0.2 + 3.5, 0)"))
check("ShenPresentation and the lake controller are not touched by the Twins' code", not has("src/client/Controllers/TwinsPresentation.luau", "ShenPresentation")
	and not has("src/client/Controllers/ShenPresentation.luau", "TwinsPresentation"))

-- What a boss shot asks of the world: no stone anywhere unless a check puts some there.
local stone: ((from: Vector3, way: Vector3) -> number?)? = nil
local SHOT_STAGE = { GetService = function() return { IsCollisionGroupRegistered = function() return true end,
	Raycast = function(_, from, way) local at = stone and stone(from, way); return if at then { Distance = at } else nil end } end }
-- The camera: both fighters on screen at a readable distance, held while they stream in.
do
	local Cinematics = load("src/client/Controllers/BossCinematics.luau", {
		game = SHOT_STAGE, RaycastParams = { new = function() return {} end }, Enum = { RaycastFilterType = { Exclude = "Exclude" } },
		script = { Parent = { WorldStateController = { DeathblowLands = 0.46 }, PlaybackScale = { request = function() end, clear = function() end } } },
		os = { clock = function() return clock end },
	})
	check("BossCinematics frames a pair", type(Cinematics.pairFrame) == "function")
	local spanZhao, spanOx = 8.5, 11.5 -- the scaled sculpts' heights (scale 1.2 and 1.7; the shot's span is the taller one)
	local zp, op = zhaoAt.Position, (zhaoAt * CFrame.new(16, 0, 0)).Position
	local view, target = Cinematics.pairFrame(zhaoAt, { zp, op }, math.max(spanZhao, spanOx))
	local cam = CFrame.lookAt(view, target)
	local worst = 0
	local inside = true
	for _, body in { { zp, spanZhao }, { op, spanOx } } do
		for _, point in { body[1] + Vector3.new(0, body[2] * 0.75, 0), body[1] - Vector3.new(0, 3, 0) } do
			local q = cam:PointToObjectSpace(point)
			local ahead = -q.Z
			local h, v = math.deg(math.atan(math.abs(q.X) / ahead)), math.deg(math.atan(math.abs(q.Y) / ahead))
			worst = math.max(worst, h)
			inside = inside and ahead > 0 and h < 38 and v < 26 -- FOV 56 tall; a 16:9 frame is about 43 a side
		end
	end
	check("both fighters, heads and feet, fall inside the frame", inside, string.format("widest %.1f degrees", worst))
	local dz, dox = (view - zp).Magnitude, (view - op).Magnitude
	check("the camera stands in front of them, close enough to read Zhao's face", (view - target):Dot(zhaoAt.LookVector) > 0 and dz <= 40 and dox <= 44,
		string.format("Zhao %.1f, the Ox %.1f studs", dz, dox))
	-- O-04 (Studio stills, 10 Dec): Zhao stood about 60 px tall. He must fill at least a third of the frame's height,
	-- at the test's spacing and at the court's wider one (25 studs apart, weapons lifting the span to 16).
	local function zhaoShare(ox: Vector3, span: number): number
		local v, t = Cinematics.pairFrame(zhaoAt, { zp, ox }, span)
		local c = CFrame.lookAt(v, t)
		local function el(p: Vector3) local o = c:PointToObjectSpace(p); return math.deg(math.atan2(o.Y, -o.Z)) end
		return (el(zp + Vector3.new(0, spanZhao, 0)) - el(zp)) / 56
	end
	local near, wide = zhaoShare(op, spanOx), zhaoShare((zhaoAt * CFrame.new(25, 0, 0)).Position, 16)
	check("Zhao fills at least a third of the frame's height", near >= 1 / 3 and wide >= 1 / 3, string.format("%.2f, %.2f", near, wide))
	-- The oath's own frame: the one who swears large, both whole, their feet above the words (which begin at 0.72 of the height), on any screen.
	do
		local worstSide, lowest, smallest, top = 0, 0, 1, 0
		for _, screen in { 4 / 3, 16 / 9, 2.16, 2.38 } do
			for _, pair in { { 8.4, 11.9 }, { 11.9, 8.4 } } do
				for _, apart in { 3, 7, 12, 25, 60 } do
					for _, t in { 0, 1 } do
						local a = zp + Vector3.new(0, pair[1] * 3 / 7 - 3, 0) -- the ground is 3 under zp
						local b = a + Vector3.new(apart, 0, 0)
						local v, look = Cinematics.oathFrame({ a, b }, pair, Vector3.zAxis, screen, t)
						local c = CFrame.lookAt(v, look)
						local function at(p: Vector3) local o = c:PointToObjectSpace(p); return o.X / -o.Z / (math.tan(math.rad(28)) * screen), 0.5 - o.Y / -o.Z / math.tan(math.rad(28)) / 2 end
						local floor = zp.Y - 3
						for i, p in { a, b } do
							for _, side in { -pair[i] / 2, pair[i] / 2 } do worstSide = math.max(worstSide, math.abs((at(Vector3.new(p.X + side, floor + 1, p.Z))))) end
							local _, foot = at(Vector3.new(p.X, floor, p.Z))
							lowest = math.max(lowest, foot)
						end
						local _, head = at(Vector3.new(a.X, floor + pair[1], a.Z))
						local _, blade = at(Vector3.new(a.X, floor + pair[1] * 1.35, a.Z))
						local _, foot = at(Vector3.new(a.X, floor, a.Z))
						top = math.max(top, -(if pair[1] < 10 then blade else head)) -- the glaive is Voss's
						if apart <= 7 then smallest = math.min(smallest, foot - head) end
					end
				end
			end
		end
		check("the oath's frame holds both, lying or standing, on any screen", worstSide < 1, worstSide)
		check("their feet stand above the words", lowest < 0.72, lowest)
		check("he fills two fifths of the picture's height and more on a wide screen", smallest > 0.3, smallest)
		check("a blade held upright stays in it", top <= 0, top)
	end
	-- Every boss beside every other, at arm's length and further, whichever way the two face: neither may stand behind the
	-- other's back (24 Dec: the Bulwark hid the light that crosses to Voss). Bodies are their hit capsules, seen through step().
	do
		local PLAIN = { Capsules = { { A = { 0, 0, 0 }, B = { 0, 1.6, 0 }, Radius = 1.1 }, { A = { -0.5, -2.4, 0 }, B = { 0.5, -0.6, 0 }, Radius = 0.6 },
			{ A = { -1.6, -0.4, -0.6 }, B = { -1.3, 0.9, 0 }, Radius = 0.5 }, { A = { 1.6, -0.4, -0.6 }, B = { 1.3, 0.9, 0 }, Radius = 0.5 } } }
		local cast = {}
		for id, boss in World.Bosses do
			for _, one in { boss, boss.Partner or boss } do
				if one == boss or one ~= cast[#cast].Boss then
					table.insert(cast, { Id = id, Boss = one, Scale = one.Scale or boss.Scale or 1, Shape = (BossBodies.Shapes :: any)[one.Archetype] or PLAIN })
				end
			end
		end
		for name, shape in BossBodies.Shapes do table.insert(cast, { Id = name, Scale = 3, Shape = shape }) end
		local function near(p: Vector3, q: Vector3, a: Vector3, b: Vector3): number -- the least distance between two lines, by steps
			local least = math.huge
			for i = 0, 12 do
				local at = p:Lerp(q, i / 12)
				local ab = b - a
				local t = if ab.Magnitude > 1e-6 then math.clamp((at - a):Dot(ab) / ab:Dot(ab), 0, 1) else 0
				least = math.min(least, (at - (a + ab * t)).Magnitude)
			end
			return least
		end
		local function stand(one, x, yaw)
			local at = CFrame.new(x, 3 * one.Scale, 0) * CFrame.Angles(0, yaw, 0)
			local parts, wide, tall = {}, 0, 0
			for _, c in one.Shape.Capsules do
				local a, b = Vector3.new(table.unpack(c.A)) * one.Scale, Vector3.new(table.unpack(c.B)) * one.Scale
				table.insert(parts, { A = at * a, B = at * b, Radius = c.Radius * one.Scale })
				for _, p in { a, b } do
					wide = math.max(wide, math.sqrt(p.X * p.X + p.Z * p.Z) + c.Radius * one.Scale)
					tall = math.max(tall, p.Y + c.Radius * one.Scale)
				end
			end
			return { At = at, Parts = parts, Wide = wide, Tall = tall + 3 * one.Scale }
		end
		local function hidden(lens: Vector3, body, behind): number
			local n = 0
			for _, part in body.Parts do
				local middle, blocked = part.A:Lerp(part.B, 0.5), false
				for _, other in behind.Parts do
					-- only up to the body itself: what lies past it hides nothing
					blocked = blocked or near(lens:Lerp(middle, 0.35), middle, other.A, other.B) < other.Radius
				end
				n += if blocked then 1 else 0
			end
			return n / #body.Parts
		end
		local worst, worstAt, total, count, flips = 0, "", 0, 0, 0
		for _, first in cast do
			for _, second in cast do
				for _, gap in { 1, 12 } do
					for turn = 0, 7 do
						local a = stand(first, 0, turn * math.pi / 4)
						local b = stand(second, a.Wide + 0, (turn * 3 + 1) * math.pi / 4)
						b = stand(second, a.Wide + b.Wide + gap, (turn * 3 + 1) * math.pi / 4)
						local world = {}
						for id, body in { [-1] = a, [-2] = b } do
							local e = entity(id, "X", "TwinSentinels", body.At)
							e.Model.GetExtentsSize = function() return Vector3.new(body.Wide * 2, body.Tall, body.Wide * 2) end
							world[id] = e
						end
						local st = { Entities = {}, Get = function(_, id) return world[id] end, Own = function() return own end }
						local cam = { CFrame = CFrame.new(0, 60, 40), Focus = CFrame.new(), FieldOfView = 70 }
						clock = 200
						local shot = Cinematics.begin(cam, st, -1, 2.4, false)
						shot.With = { -1, -2 }
						clock = 201
						Cinematics.step(shot, st, cam)
						local lens = cam.CFrame.Position
						-- the one who swears turns on the spot as he does: the lens may not change sides under him
						world[-1].Root.CFrame *= CFrame.Angles(0, 2.5, 0)
						Cinematics.step(shot, st, cam)
						if (cam.CFrame.Position - lens).Magnitude > 1 then flips += 1 end
						for _, pair in { { a, b }, { b, a } } do
							local share = hidden(lens, pair[1], pair[2])
							total += share; count += 1
							if share > worst then worst, worstAt = share, string.format("%s and %s, %d apart, turn %d", first.Id, second.Id, gap, turn) end
						end
					end
				end
			end
		end
		check(string.format("%d bodies, every two of them side by side: neither hides the other", #cast), worst <= 0.34 and total / count < 0.03,
			string.format("worst %.2f (%s), mean %.3f of %d", worst, worstAt, total / count, count))
		check("and the lens never changes sides while they turn", flips == 0, flips)
		-- One pair, `apart` studs along x, the lead looking `look` degrees round from +z's opposite, the player watching from `eye`.
		local function shoot(apart: number, look: number, eye: Vector3): (Vector3, { Vector3 })
			local world = { [-1] = entity(-1, "GeneralZhao", "TwinSentinels", CFrame.new(0, 3.6, 0) * CFrame.Angles(0, math.rad(look), 0)),
				[-2] = entity(-2, "IronBull", "TwinSentinels", CFrame.new(apart, 5.1, 0)) }
			world[-1].Model.GetExtentsSize = function() return Vector3.new(4, spanZhao, 3) end
			world[-2].Model.GetExtentsSize = function() return Vector3.new(6, spanOx, 5) end
			local st = { Entities = {}, Get = function(_, id) return world[id] end, Own = function() return own end }
			local cam = { CFrame = CFrame.new(eye), Focus = CFrame.new(), FieldOfView = 70 }
			clock = 300
			local shot = Cinematics.begin(cam, st, -1, 2.4, false)
			shot.With = { -1, -2 }
			clock = 301
			Cinematics.step(shot, st, cam)
			return cam.CFrame.Position, { world[-1].Root.Position, world[-2].Root.Position }, cam.CFrame
		end
		-- He looks along the line at his fallen brother: the side is the player's own, whichever way he leans.
		local mine = true
		for _, z in { 20, -20 } do
			for _, look in { -90.5, -90, -89.5 } do
				mine = mine and shoot(16, look, Vector3.new(24, 8, z)).Z * z > 0
			end
		end
		check("a lead looking along the line is filmed from the player's side", mine)
		check("one who faces a side is filmed from there, wherever the player is", shoot(16, 0, Vector3.new(8, 8, 20)).Z < 0 and shoot(16, 180, Vector3.new(8, 8, -20)).Z > 0)
		-- Stone 8 studs behind them on the side he faces, then on both.
		stone = function(from, way) return if way.Z < 0 then (from.Z + 8) / -way.Z * way.Magnitude else nil end
		check("a wall on his side sends the lens to the other", shoot(30, 0, Vector3.new(8, 8, -6)).Z > 0)
		stone = function(from, way) return 8 / math.abs(way.Z) * way.Magnitude end
		local boxed = shoot(30, 0, Vector3.new(8, 8, -6))
		check("walls on both sides bring it nearer, never into the stone", math.abs(boxed.Z) < 8 and math.abs(boxed.Z) > 1, boxed.Z)
		stone = nil
		for _, apart in { 16, 30, 60 } do
			local _, at, lens = shoot(apart, 0, Vector3.new(8, 8, -20))
			local widest, tallest = 0, 0
			for _, p in { at[1] - Vector3.new(0, 3, 0), at[1] + Vector3.new(0, spanZhao * 0.75, 0), at[2] - Vector3.new(0, 3, 0), at[2] + Vector3.new(0, spanOx * 0.75, 0) } do
				local q = lens:PointToObjectSpace(p)
				widest, tallest = math.max(widest, math.deg(math.atan2(math.abs(q.X), -q.Z))), math.max(tallest, math.deg(math.atan2(math.abs(q.Y), -q.Z)))
			end
			check(string.format("%d apart, both are whole in the picture", apart), widest < 43 and tallest < 28, widest .. " " .. tallest)
		end
	end
	-- The oath's shot: the player who felled him stands in front, and is not in the picture; afterwards he is there again.
	do
		local function part() return { LocalTransparencyModifier = 0, IsA = function(_, c) return c == "BasePart" end } end
		local world, hat, behind = { [-1] = entity(-1, "GeneralZhao", "TwinSentinels", CFrame.new(0, 3.6, 0)), [-2] = entity(-2, "IronBull", "TwinSentinels", CFrame.new(8, 3.6, 0)),
			[7] = entity(7, "", "", CFrame.new(4, 3, -6)), [8] = entity(8, "", "", CFrame.new(4, 3, 9)) }, part(), part()
		for id, scale in { [-1] = 1.2, [-2] = 1.7 } do
			world[id].Model.GetExtentsSize = function() return Vector3.new(20, 25, 20) end -- his glaive on the ground, the light in the air
			world[id].Model.GetScale = function() return scale end
		end
		world[7].Model.GetDescendants = function() return { hat } end
		world[8].Model.GetDescendants = function() return { behind } end
		local st = { Entities = world, Get = function(_, id) return world[id] end, Own = function() return own end }
		local cam = { CFrame = CFrame.new(4, 9, -14), Focus = CFrame.new(), FieldOfView = 70, ViewportSize = roblox.Vector2.new(1904, 800) }
		clock = 400
		local shot = Cinematics.begin(cam, st, -1, 4.45, false)
		shot.With, shot.Oath = { -1, -2 }, true
		clock = 401
		check("the oath's shot is up", Cinematics.step(shot, st, cam))
		check("it stands near and low, though a glaive on the ground swells his box", cam.CFrame.Position.Z < -10 and cam.CFrame.Position.Z > -21 and cam.CFrame.Position.Y < 6, cam.CFrame.Position)
		check("whoever stands before the brothers is not in the picture, whoever stands behind them is", hat.LocalTransparencyModifier == 1 and behind.LocalTransparencyModifier == 0)
		Cinematics.restore(shot)
		check("and is back when it ends", hat.LocalTransparencyModifier == 0)
	end
	-- step(): held at the starting view until the pair is in the client's world, then eased onto the pair.
	local live = {}
	local view0 = CFrame.new(0, 300, 0)
	local cstate = { Entities = {}, Get = function(_, id) return live[id] end, Own = function() return own end }
	local camObj = { CFrame = view0, Focus = view0, FieldOfView = 70 }
	clock = 100
	local shot = Cinematics.begin(camObj, cstate, -9, 2.4, false)
	shot.With = { -9, -10 }
	check("the pair shot holds while neither fighter has streamed in", Cinematics.step(shot, cstate, camObj) and (camObj.CFrame.Position - view0.Position).Magnitude < 1e-6)
	live[-9], live[-10] = entity(-9, "GeneralZhao", "TwinSentinels", zhaoAt), entity(-10, "IronBull", "TwinSentinels", zhaoAt * CFrame.new(16, 0, 0))
	live[-9].Model.GetExtentsSize = function() return Vector3.new(4, spanZhao, 3) end
	live[-10].Model.GetExtentsSize = function() return Vector3.new(6, spanOx, 5) end
	clock = 101
	check("then it frames both", Cinematics.step(shot, cstate, camObj))
	local expect = CFrame.lookAt(Cinematics.pairFrame(zhaoAt, { zp, op }, spanOx))
	check("eased fully onto the pair framing", (camObj.CFrame.Position - expect.Position).Magnitude < 1e-3 and camObj.FieldOfView == 56)
	live[-9] = nil
	check("one fighter streaming out keeps the shot on the other", Cinematics.step(shot, cstate, camObj))
	clock = 103
	check("the pair shot ends on time", not Cinematics.step(shot, cstate, camObj))
	shot = Cinematics.begin(camObj, cstate, -9, 2.4, false)
	shot.With = { -9, -10 }
	own.Snapshot.State = "KO"
	check("the player's death ends a pair shot", not Cinematics.step(shot, cstate, camObj))
	own.Snapshot.State = "Idle"
	local single = Cinematics.begin(camObj, cstate, -10, 2.4, false)
	check("a single shot without its target still ends at once, as before", not Cinematics.step({ Target = -9, Start = clock, Duration = 2.4, From = view0, Finish = false, Span = 6 }, cstate, camObj)
		and single.With == nil)
end

-- 2. The exact full title ----------------------------------------------------------------------------------------------
do
	check("the fight's full title", boss.Title == "The Twin Sentinels: Marshal Voss and the Horned Bulwark")
	check("the two fighters' names", boss.Name == "Marshal Voss" and boss.Partner and boss.Partner.Name == "The Horned Bulwark")
	check("the entry cue carries the full title", has("src/server/Services/AIService.luau", 'Characters.Cue("BossIntro", id, { boss = boss.Id, title = boss.Title,'))
	check("the HUD's honorary line is the full title", has("src/client/Controllers/InterfaceController.luau", 'BossHud.decorate(self.BossFrame, if boss then boss.Title else ""'))
	check("over the two rows, the title's head names the pair", string.match(boss.Title, "^([^:]+)") == "The Twin Sentinels"
		and has("src/client/Controllers/InterfaceController.luau", 'string.match(boss.Title, "^([^:]+)")'))
	check("the title's tail names both fighters", string.match(boss.Title, ":%s*(.+)$") == "Marshal Voss and the Horned Bulwark")
	check("the codex's pair name is the title's head", has("src/client/Controllers/CodexView.luau", 'string.match(boss.Title or "", "^([^:]+)")'))
	check("Iron Oath and the forge name the pair the same way", Arsenal.SoulNames.TwinSentinels == "the Twin Sentinels"
		and Armor.Sets.IronOath.Requirement == "Lay the Twin Sentinels to rest")
end

-- 3. Iron and lightning sound different, tied to the cues -------------------------------------------------------------
do
	local elements = {}
	for _, list in { Attacks.Zhao, Attacks.Bull } do
		for _, move in list do
			local element = Data.Element[move.Id]
			check(move.Id .. " has a sound element", element == "Lightning" or element == "Iron", element)
			if move.Element then check(move.Id .. "'s sound element matches the catalogue", element == move.Element) end
			elements[move.Id] = element
		end
	end
	check("Zhao's moves are lightning, the Ox's iron", elements.LightningSpear == "Lightning" and elements.ThunderQuickstep == "Lightning"
		and elements.IronCharge == "Iron" and elements.ColossalHammer == "Iron")
	local keys = { Lightning = {}, Iron = {} }
	for element, set in Data.Sfx do
		for _, phase in { "Windup", "Impact" } do
			check(element .. " has " .. phase .. " layers", set[phase] and #set[phase] > 0)
			for _, layer in set[phase] or {} do
				keys[element][layer.Key] = true
				check(element .. " " .. phase .. " " .. layer.Key .. " is an owned project sound", type(Assets.Audio[layer.Key]) == "string"
					and string.match(Assets.Audio[layer.Key], "^rbxassetid://%d+$") ~= nil)
				check(element .. " " .. layer.Key .. " is anchored to the cue or the impact", layer.Anchor == "Cue" or layer.Anchor == "Impact")
				check(element .. " " .. layer.Key .. " volume and pitch are sane", layer.Volume > 0 and layer.Volume <= 1 and layer.Pitch >= 0.5 and layer.Pitch <= 1.5
					and layer.Rolloff >= 60)
			end
		end
	end
	local shared = {}
	for key in keys.Lightning do if keys.Iron[key] then table.insert(shared, key) end end
	check("no sound is both iron and lightning", #shared == 0, table.concat(shared, ", "))
	check("the shield clang is iron", keys.Iron[Data.Entrance.IronBull.Sound.Key] == true)

	local function telegraph(source, move, impactIn, first)
		local d = { move = move, kind = "PerilousThrust", impact = server + impactIn }
		d.ox, d.oz, d.pulse = 0, 0, if first then 1 else 2 -- as the server sends them: every beat names its place and its number
		cueListener({ Kind = "Telegraph", Source = source, Time = server, Data = d })
	end
	local function keysFrom(list)
		local s = {}
		for _, p in list do s[p.Key] = (s[p.Key] or 0) + 1 end
		return s
	end
	-- Lightning Spear: the riser before the first thrust, a crack on each of the three beats.
	spawnTwins()
	table.clear(played)
	local t0 = server
	telegraph(-9, "LightningSpear", 0.8, true)
	advance(0.75)
	telegraph(-9, "LightningSpear", 0.75, false)
	advance(0.7)
	telegraph(-9, "LightningSpear", 0.75, false)
	advance(1.2)
	local spear = keysFrom(played)
	local lightningImpact = Data.Sfx.Lightning.Impact[1].Key
	check("Lightning Spear: one windup riser, one crack per beat", spear[Data.Sfx.Lightning.Windup[1].Key] == 1 and spear[lightningImpact] == 3, (function()
		local l = {} for k, n in spear do table.insert(l, k .. "=" .. n) end return table.concat(l, " ") end)())
	local cracks = {}
	for _, p in played do if p.Key == lightningImpact then table.insert(cracks, p.At - t0) end end
	check("the cracks land on the server's impacts", #cracks == 3 and math.abs(cracks[1] - 0.8) <= 0.051 and math.abs(cracks[2] - 1.5) <= 0.051
		and math.abs(cracks[3] - 2.2) <= 0.051, string.format("%.2f %.2f %.2f", cracks[1] or -1, cracks[2] or -1, cracks[3] or -1))
	check("every Zhao sound plays from Zhao", (function() for _, p in played do if p.Parent ~= entities[-9].Root then return false end end return true end)())
	for key in spear do check("Lightning Spear plays no iron sound: " .. key, not keys.Iron[key]) end
	-- Iron Charge from the Ox: iron only, from the Ox.
	table.clear(played)
	telegraph(-10, "IronCharge", 1.5, true)
	advance(2)
	local charge = keysFrom(played)
	local ironOnly = next(charge) ~= nil
	for key in charge do ironOnly = ironOnly and keys.Iron[key] == true end
	check("Iron Charge plays iron sounds only, windup and impact", ironOnly and charge[Data.Sfx.Iron.Windup[1].Key] == 1 and charge[Data.Sfx.Iron.Impact[1].Key] == 1)
	check("the Ox's sounds play from the Ox", played[1] and played[1].Parent == entities[-10].Root)
	-- The oath: Zhao swinging the Ox's hammer sounds iron; the sound follows the move.
	table.clear(played)
	telegraph(-9, "ColossalHammer", 1.8, true)
	advance(2.2)
	local oathIron = next(keysFrom(played)) ~= nil
	for key in keysFrom(played) do oathIron = oathIron and keys.Iron[key] == true end
	check("under the oath, Zhao's borrowed hammer sounds iron", oathIron)
	-- Thunder Quickstep from the Ox under the oath: lightning.
	table.clear(played)
	telegraph(-10, "ThunderQuickstep", 1.0, true)
	advance(1.4)
	local oathLightning = next(keysFrom(played)) ~= nil
	for key in keysFrom(played) do oathLightning = oathLightning and keys.Lightning[key] == true end
	check("under the oath, the Ox's borrowed quickstep sounds lightning", oathLightning)
	-- Cut short: a staggered Twin makes no impact sound; a reset drops what is pending.
	table.clear(played)
	telegraph(-10, "IronCharge", 1.5, true)
	advance(0.5)
	entities[-10].Snapshot.State = "StanceBroken"
	advance(1.5)
	entities[-10].Snapshot.State = "Idle"
	check("a staggered Twin's cancelled strike makes no impact sound", count(played, Data.Sfx.Iron.Impact[1].Key) == 0 and count(played, Data.Sfx.Iron.Windup[1].Key) == 1)
	table.clear(played)
	telegraph(-9, "LightningSpear", 0.8, true)
	cueListener({ Kind = "BossReset", Source = -9, Time = server, Data = {} })
	advance(1.5)
	check("a reset drops every pending Twins sound", #played == 0)
	table.clear(played)
	telegraph(-10, "ColossalHammer", 1.8, true)
	cueListener({ Kind = "BossHazardCancel", Source = -10, Time = server, Data = { move = "ColossalHammer" } })
	advance(2.2)
	check("a cancelled hazard drops its pending sounds", count(played, Data.Sfx.Iron.Impact[1].Key) == 0)
	-- Not ours: another fight's cues, or an outsider watching, play nothing; ordinary melee is left to GameFeel.
	table.clear(played)
	localEncounter = nil
	telegraph(-9, "LightningSpear", 0.8, true)
	advance(1)
	check("a player outside the fight hears no Twins cue sound", #played == 0)
	localEncounter = "TwinSentinels"
	table.clear(played)
	cueListener({ Kind = "BossSwing", Source = -9, Time = server, Data = { move = "Guandao_L1", impact = server + 0.2 } })
	advance(0.5)
	check("ordinary melee keeps its existing sounds (nothing added)", #played == 0)
	check("the Twins' sounds are played through the shared voice pool", has(TWINS, "Audio.play(") and not has(TWINS, "Instance.new(\"Sound\")"))
end

-- 3b. The oath: the shot frames both brothers, the light starts once and ends with the fight ---------------------------
do
	local function swear(source) cueListener({ Kind = "BossEnrage", Source = source, Time = server, Data = { boss = "TwinSentinels", members = { -9, -10 },
		participants = { 7 }, shot = HandoffRules.Shots.Enrage, duration = 2 } }) end
	spawnTwins()
	table.clear(oaths); table.clear(played)
	swear(-10)
	local shot = camera.BossShotState
	check("the oath's shot frames the one who swears, then the fallen", shot and shot.Target == -10 and shot.With and shot.With[1] == -10 and shot.With[2] == -9)
	check("the light starts once, on the survivor", #oaths == 1 and oaths[1].Source == -10 and not oaths[1].Ended)
	advance(1.7)
	check("no clang before maul meets shield", count(played, Data.Entrance.IronBull.Sound.Key) == 0)
	advance(0.1)
	check("the Bulwark's oath is heard on his shield", count(played, Data.Entrance.IronBull.Sound.Key) == 1)
	camera.BossShotState = nil; handoff:Update()
	check("the light outlives the shot", not oaths[1].Ended)
	cueListener({ Kind = "BossReset", Source = -10, Time = server, Data = {} })
	check("a reset ends it", oaths[1].Ended)
	table.clear(played)
	swear(-9)
	advance(2)
	check("Voss's oath has no shield to strike", #oaths == 2 and count(played, Data.Entrance.IronBull.Sound.Key) == 0)
	handoff:Skip()
	check("skipping the shot keeps what he carries", not oaths[2].Ended)
	entities[-10].Root.Position = zhaoAt.Position + Vector3.new(90, 0, 0)
	swear(-9)
	check("brothers far apart: the shot stays on the one who swears", camera.BossShotState.With == nil and oaths[2].Ended and #oaths == 3)
	entities[-10].Root.Position = zhaoAt.Position + Vector3.new(20, 0, 0)
	swear(-9)
	check("near each other it frames both, wherever they stand (BossCinematics keeps clear of the walls)", camera.BossShotState.With ~= nil and #oaths == 4)
	localEncounter = nil
	swear(-9)
	check("a player who is not in the fight sees no light", #oaths == 4)
	localEncounter = "TwinSentinels"
	swear(-9)
	cueListener({ Kind = "BossDefeated", Source = -9, Time = server, Data = { boss = "TwinSentinels" } })
	check("the end of the fight ends it", oaths[5].Ended)
	spawnTwins()
end

-- 3b2. The oath as one scene (AsuraTwinOath on): the shot frames both brothers, the light starts once and ends with the fight ---------------------------
do
	local TURN = HandoffRules.Look
	local near = true -- what BossDuo sends when the brothers are near enough for one frame
	local words = Instance.new("TextLabel")
	handoff.Ui.Banner, handoff.Ui.BannerSub, handoff.Ui.BannerUntil = words, Instance.new("TextLabel"), 1e9
	local function swear(source) cueListener({ Kind = "BossEnrage", Source = source, Time = server, Data = { boss = "TwinSentinels", members = { -9, -10 },
		participants = { 7 }, shot = HandoffRules.Shots.Oath, duration = 2, oath = HandoffRules.Look, near = near } }) end
	spawnTwins()
	table.clear(oaths); table.clear(played)
	swear(-10)
	local shot = camera.BossShotState
	check("the oath's shot frames the one who swears, then the fallen", shot and shot.Target == -10 and shot.With and shot.With[1] == -10 and shot.With[2] == -9)
	check("the oath is written over its scene, not on the hidden HUD", words.Parent == handoff.Layer and handoff.Ui.Gui.Enabled == false)
	check("no light while he turns to his brother and looks at him", #oaths == 0)
	advance(TURN + 0.05)
	check("the light starts once, on the survivor", #oaths == 1 and oaths[1].Source == -10 and not oaths[1].Ended)
	advance(1.6)
	check("no clang before maul meets shield", count(played, Data.Entrance.IronBull.Sound.Key) == 0)
	advance(0.1)
	check("the Bulwark's oath is heard on his shield", count(played, Data.Entrance.IronBull.Sound.Key) == 1)
	camera.BossShotState = nil; handoff:Update()
	check("the light outlives the shot", not oaths[1].Ended)
	check("and the words go back to the HUD", words.Parent == handoff.Ui.Gui and handoff.Ui.BannerUntil == 1e9)
	cueListener({ Kind = "BossReset", Source = -10, Time = server, Data = {} })
	check("a reset ends it", oaths[1].Ended)
	table.clear(played)
	swear(-9)
	advance(TURN + 2)
	check("Voss's oath has no shield to strike", #oaths == 2 and count(played, Data.Entrance.IronBull.Sound.Key) == 0)
	handoff:Skip()
	check("skipping the shot keeps what he carries", not oaths[2].Ended)
	near = nil
	swear(-9)
	advance(TURN + 0.05)
	check("brothers far apart: the shot stays on the one who swears, on the same clock", camera.BossShotState.With == nil and oaths[2].Ended and #oaths == 3)
	near = true
	swear(-9)
	advance(TURN + 0.05)
	check("near each other it frames both, wherever they stand (BossCinematics keeps clear of the walls)", camera.BossShotState.With ~= nil and #oaths == 4)
	localEncounter = nil
	swear(-9)
	advance(2)
	check("a player who is not in the fight sees no light", #oaths == 4)
	localEncounter = "TwinSentinels"
	swear(-9)
	cueListener({ Kind = "BossReset", Source = -9, Time = server, Data = {} })
	advance(2)
	check("a reset while he turns: no light comes after it", #oaths == 4)
	swear(-9)
	advance(TURN + 0.05)
	cueListener({ Kind = "BossDefeated", Source = -9, Time = server, Data = { boss = "TwinSentinels" } })
	check("the end of the fight ends it", oaths[5].Ended)
	handoff.Ui.Banner, handoff.Ui.BannerSub, handoff.Ui.BannerUntil = nil, nil, nil
	spawnTwins()
end

-- 3c. The scene switched on: the line, the words and the scene start and end together, whoever falls first, watched to its end or skipped --------
do
	local UI = src("src/client/Controllers/InterfaceController.luau")
	local function part(from: string, to: string): string return string.sub(UI, string.find(UI, from, 1, true), (string.find(UI, to, 1, true) :: number) - 1) end
	local Cues = require("../src/shared/BossVoiceCues")
	local heard, clips = {}, {}
	local Voice = { play = function(key, root) local s = { Key = key, Root = root, At = server }; table.insert(heard, s); return s end,
		stop = function(s) s.Stopped = server end }
	local Ui = luau.load("local Controller = {}\n" .. part("function Controller.ShowBanner(", "function Controller.Telegraph(")
		.. part("function Controller.BossVoice(", "-- The scene's roar, its skip or its end") .. "\nreturn Controller", { debugName = "InterfaceController", environment = {
		Visibility = { of = function() return { Notices = true } end }, IVORY = roblox.Color3.new(1, 1, 1), UDim2 = roblox.UDim2, BossVoiceCues = Cues, Audio = Voice,
		BossAnimations = { play = function(_, name) table.insert(clips, { Name = name, At = server }) end,
			present = function(model, name) -- only Voss has a stance with his blade upright
				if model ~= entities[-9].Model then return nil end
				table.insert(clips, { Name = name, At = server }); return true
			end }, MUTED = roblox.Color3.new(0.5, 0.5, 0.5), task = fakeTask, os = { clock = function() return clock end },
		type = type, tostring = tostring, tonumber = tonumber, table = table, math = math, string = string } })()
	local ui = handoff.Ui
	for name, f in Ui do ui[name] = f end
	ui.State, ui.BossMembers, ui.Banner, ui.BannerSub = state, { -9, -10 }, Instance.new("TextLabel"), Instance.new("TextLabel")
	local voice, swear = string.find(UI, "self:BossVoice(cue, data)", 1, true), string.find(UI, "self:Swear(sourceEntity.Model, data.oath, act)", 1, true)
	check("the voice is begun before the gesture, as here", voice and swear and voice < swear)
	check("the words stand until 0.4 s before the scene's end", has("src/client/Controllers/InterfaceController.luau", "math.max(2.4, if data.scene then 0 else (tonumber(data.shot) or 0) - 0.4))"))
	local shot, look = HandoffRules.Shots.Oath, HandoffRules.Look
	check("the whole scene is five seconds at most", shot + HandoffRules.Blend <= 5)
	-- First and last word in each recording, seconds (measured in the uploaded takes).
	local WORDS = { Voice_Voss_Oath = { 0, 1.25 }, Voice_Bulwark_Oath = { 1.1, 3.15 }, Voice_Voss_Fall = { 0.1, 2 }, Bulwark_FurnaceOut = { 0, 0 } }
	local HIT = { [-9] = 1.66, [-10] = 1.72 } -- TwinOath.Hit
	local function scene(source: number, cut: number?, off: boolean?)
		spawnTwins()
		for _, e in entities do e.Model.Parent = true end
		table.clear(heard); table.clear(clips); table.clear(played); table.clear(oaths); table.clear(let)
		local acted: number? = nil
		local began = server
		local data = { boss = "TwinSentinels", members = { -9, -10 }, participants = { 7 }, shot = if off then HandoffRules.Shots.Enrage else shot, duration = 2, oath = if off then nil else look, near = if off then nil else true }
		local cue = { Kind = "BossEnrage", Source = source, Time = server, Data = data }
		cueListener(cue)
		ui:BossVoice(cue, data)
		if data.oath then ui:Swear(entities[source].Model, data.oath, function() acted = server end) else acted = server end
		ui:ShowBanner("OATH OF THE FALLEN", "What the first lays down, the second takes up.", math.max(2.4, data.shot - 0.4))
		if data.oath then ui:OathWords() end
		local lit: number? = nil
		while server - began < (cut or data.shot) - 1e-6 do
			advance(0.05)
			if #oaths > 0 and not lit then lit = server end
		end
		return began, function() return acted end, function() return lit end
	end
	local function shown(): boolean return ui.Banner.TextTransparency < 1 and ui.BannerSub.TextTransparency < 1 end
	for source, who in { [-9] = "Voss", [-10] = "the Bulwark" } do
		local began, acted, lit = scene(source)
		local last, line = heard[1], heard[2]
		local a, b = WORDS[last.Key], line and WORDS[line.Key]
		check(who .. " swears: his brother speaks first, then he does, and nobody else", #heard == 2 and a and b and last.Root == entities[-19 - source].Root and line.Root == entities[source].Root)
		local first, final = line.At - began + b[1], line.At - began + b[2]
		check(who .. " swears: not over his brother's last word", first >= last.At - began + a[2] - 0.051, string.format("%.2f", first))
		check(who .. " swears: the gesture and the light begin after he has looked at him", math.abs(acted() - began - look) < 0.051 and math.abs(lit() - began - look) < 0.051 and look >= HandoffRules.Turn + 0.4)
		check(who .. " swears: the light goes into him on his last words", look + HIT[source] > (first + final) / 2 and look + HIT[source] < final)
		check(who .. " swears: the words stand for the whole line", shown() and ui.Banner.Parent == handoff.Layer and ui.BannerUntil - (clock - shot) >= final - 1e-6)
		check(who .. " swears: the line ends inside the scene", final <= shot)
		check(who .. " swears: only a fallen Voss lets go of his glaive, after his last word", if source == -10 then #let == 1 and let[1].Id == -9 and let[1].At >= last.At + a[2] - 0.051 else #let == 0)
		check(who .. " swears: they are large, at the foot of the picture, on their shade", ui.BannerSub.TextSize >= 26 and ui.BannerSub.Position.Y.Scale > 0.72 and handoff.Shade.Visible)
		camera.BossShotState = nil; handoff:Update()
		check(who .. " swears: afterwards the banner is as it was", ui.BannerSub.TextSize == 16 and not handoff.Shade.Visible)
		check(who .. " swears: the words end with the scene, before the life bars are back", not shown() and ui.BannerUntil == 0 and ui.Gui.Enabled and not input.MenuOpen)
		check(who .. " swears: nothing of it is cut", line.Stopped == nil and clips[1].Name == (if source == -9 then "IdleNeutral" else "Idle") and #clips == 1 and ui.Oath == nil)
		for _, cut in { 0.5, 1.7, 2.6 } do
			local label = string.format("%s swears, skipped at %.1f s: ", who, cut)
			began, acted = scene(source, cut)
			local before, clangs = #heard, count(played, Data.Entrance.IronBull.Sound.Key)
			handoff:Skip()
			local at = server
			check(label .. "scene and words end at once", camera.BossShotState == nil and not shown() and ui.Gui.Enabled and not input.MenuOpen)
			local still = 0
			for _, s in heard do if s.Stopped ~= at then still += 1 end end
			check(label .. "so does every line that was being spoken", still == 0 and before >= 1)
			check(label .. "and his gesture", clips[#clips].Name == "Idle" and clips[#clips].At == at and #clips == 2)
			check(label .. "the light still goes to him", #oaths == 1 and not oaths[1].Ended)
			local did = acted()
			advance(6)
			check(label .. "nothing of it comes afterwards", #heard == before and acted() == did and count(played, Data.Entrance.IronBull.Sound.Key) == clangs and #oaths == 1)
			check(label .. "a fallen Voss still lets go", #let == if source == -10 then 1 else 0)
		end
	end
	for source, who in { [-9] = "Voss", [-10] = "the Bulwark" } do -- switched off (the cue has no `oath`): the moment players have today
		local began, acted, lit = scene(source, 0.05, true)
		check("switched off, " .. who .. " swears: gesture and light at once, words on the HUD, 2.4 s", acted() == began and lit() ~= nil and ui.Banner.Parent ~= handoff.Layer and math.abs(ui.BannerUntil - (clock - 0.05) - 2.4) < 1e-6 and ui.Oath == nil)
		for _ = 1, 45 do advance(0.05) end -- to the end of today's shot
		check("switched off, " .. who .. " swears: his line comes after two seconds, his brother's at once", #heard == 2 and heard[1].At - began < 0.051 and math.abs(heard[2].At - began - 2) < 0.051 and heard[2].Root == entities[source].Root)
		handoff:Skip()
		camera.BossShotState = nil; handoff:Update()
		advance(6)
		check("switched off, " .. who .. " swears: nothing is cut, nobody lets go of anything", #heard == 2 and heard[1].Stopped == nil and heard[2].Stopped == nil and #clips == 0 and #let == 0 and #oaths == 1 and not oaths[1].Ended)
	end
	ui:ShowBanner("THE NEXT PLACE", "", 3)
	ui:EndOath(true)
	check("the end of another scene leaves another notice alone", ui.Banner.TextTransparency == 0)
	ui.Banner, ui.BannerSub, ui.BannerUntil, ui.EndOath = nil, nil, nil, nil
	cueListener({ Kind = "BossReset", Source = -10, Time = server, Data = {} })
	spawnTwins()
end

-- 4. The shared animation registry -------------------------------------------------------------------------------------
do
	local folder = src("assets/animations/general_zhao/AsuraBossAnimations.model.json")
	local bound, dupes = {}, 0
	for name, id in string.gmatch(folder, '"name":%s*"([%w_]+)",%s*"className":%s*"Animation",%s*"properties":%s*{%s*"AnimationId":%s*"(rbxassetid://%d+)"') do
		if bound[name] then dupes += 1 end
		bound[name] = id
	end
	local function ledger(path: string, field: string)
		local list, n = {}, 0
		for name, id in string.gmatch(src(path), '"([%w_]+)":%s*{%s*"' .. field .. '":%s*"(rbxassetid://%d+)"') do list[name] = id; n += 1 end
		return list, n
	end
	local zhao, nz = ledger("assets/animations/general_zhao/published.json", "asset_id")
	local ox, no = ledger("assets/animations/opening_cast/bull/published.json", "id")
	local shen, ns = ledger("assets/animations/opening_cast/shen/published.json", "id")
	local wu, nw = ledger("assets/animations/sovereign_wu/published.json", "id")
	local titan, nt = ledger("assets/animations/slumbering_titan/published.json", "id")
	local wyrm, nwy = ledger("assets/animations/azure_wyrm/published.json", "id")
	local baize, nb = ledger("assets/animations/venerable_baize/published.json", "id")
	check("Skarn's ledger holds his 26 clips (flight, attacks, reactions)", nwy == 26, nwy)
	check("Baize's ledger holds his 30 clips (15 per phase)", nb == 30, nb)
	check("the ledgers hold 61 Zhao, 50 Ox, 72 Shen, 27 Wu and 21 Titan clips", nz == 61 and no == 50 and ns == 72 and nw == 27 and nt == 21,
		string.format("%d %d %d %d %d", nz, no, ns, nw, nt))
	local total = 0
	for _ in bound do total += 1 end
	check("the shared folder binds 287 clips, no duplicates", total == 287 and dupes == 0, total)
	for label, list in { Zhao = zhao, Ox = ox, Shen = shen, Wu = wu, Titan = titan, Skarn = wyrm, Baize = baize } do
		local missing, wrong = 0, 0
		for name, id in list do
			if not bound[name] then missing += 1 elseif bound[name] ~= id then wrong += 1 end
		end
		check(label .. "'s published clips are all bound with their own ids", missing == 0 and wrong == 0, string.format("missing %d, wrong %d", missing, wrong))
	end
	local unknown = 0
	for name in bound do if not (zhao[name] or ox[name] or shen[name] or wu[name] or titan[name] or wyrm[name] or baize[name]) then unknown += 1 end end
	check("the folder binds nothing outside the seven ledgers", unknown == 0, unknown)
	check("the entrance clips are bound", bound.GeneralZhao_P1_Intro and bound.GeneralZhao_P1_IntroReady and bound.IronBull_P1_Transform)
	-- The guard and Zhao's exporter.
	check("the registry guard exists", exists("tools/animation/registry_guard.py"))
	local guard = if exists("tools/animation/registry_guard.py") then src("tools/animation/registry_guard.py") else ""
	for _, ledgerPath in { "assets/animations/general_zhao/published.json", "assets/animations/opening_cast/bull/published.json",
		"assets/animations/opening_cast/shen/published.json", "assets/animations/sovereign_wu/published.json",
		"assets/animations/slumbering_titan/published.json", "assets/animations/azure_wyrm/published.json",
		"assets/animations/venerable_baize/published.json" } do
		check("the guard reads " .. ledgerPath, string.find(guard, ledgerPath, 1, true) ~= nil)
	end
	check("the guard rebuilds the folder from every ledger and refuses a short one", string.find(guard, "def build(", 1, true) ~= nil
		and string.find(guard, "def problems(", 1, true) ~= nil and string.find(guard, "--self-test", 1, true) ~= nil)
	local export = src("tools/animation/general_zhao/export.py")
	local bindings = string.match(export, "def write_bindings%(published%):(.-)\n\n\n")
	check("Zhao's exporter writes the folder through the guard", bindings ~= nil and string.find(bindings, "registry_guard.build(", 1, true) ~= nil
		and string.find(bindings, "registry_guard.problems(", 1, true) ~= nil)
	check("Zhao's exporter no longer writes the folder from his ledger alone", bindings ~= nil and not string.find(bindings, "for n, r in sorted(published.items())", 1, true))
	check("the other looks' registration scripts still keep each other's entries", has("tools/animation/opening_cast/register_bull.py", 'not c["name"].startswith("IronBull_")')
		and has("tools/animation/opening_cast/register_shen.py", 'not c["name"].startswith("GrandmasterShen_")'))
end

-- 5. The clue: one carved line by the court ---------------------------------------------------------------------------
do
	local carving = Narrative.Carvings and Narrative.Carvings.TwinOath
	check("the oath's carving is in the narrative catalogue", carving ~= nil and carving.Court == "TwinSentinels")
	local text = carving and carving.Text or ""
	check("the carving is short: two sentences, under 120 characters", #text > 20 and #text <= 120 and select(2, string.gsub(text, "[%.!?]", "")) <= 2, #text)
	check("the carving names no one and gives nothing away by number", not string.find(text, "%d") and not string.find(text, "Voss", 1, true)
		and not string.find(text, "Bulwark", 1, true))
	local lower = string.lower(text)
	for _, word in { "testament", "journey", "unlock", "delve", "tapestry", "realm", "embark", "forever", "destiny", "—" } do
		check("the carving avoids '" .. word .. "'", not string.find(lower, word, 1, true))
	end
	check("the carving pays nothing: it is not an inscription", Narrative.Lore.TwinOath == nil and not table.find(Narrative.LoreOrder, "TwinOath"))
	local pieces = Overworld.courtDressing("TwinSentinels")
	local tablet
	for _, p in pieces do if p.Carving == "TwinOath" then tablet = p end end
	check("one carved tablet stands in the court's dressing", tablet ~= nil and tablet.Name == "OathTablet")
	if tablet then
		local gate = court.Gate
		local plinth
		for _, p in pieces do
			if p.Name == "GuardPlinth" and p.At.X < gate.Placement.X then plinth = p end
		end
		check("the tablet is set into the west guard plinth's face toward the way", plinth ~= nil
			and math.abs(tablet.At.X - plinth.At.X) < 1e-6 and math.abs((tablet.At.Z - tablet.Size[3] / 2) - (plinth.At.Z + plinth.Size[3] / 2)) < 0.05
			and tablet.At.Y - tablet.Size[2] / 2 >= plinth.At.Y - plinth.Size[2] / 2 and tablet.At.Y + tablet.Size[2] / 2 <= plinth.At.Y + plinth.Size[2] / 2)
		check("the tablet is decorative: no collision, so no lane or check changes", tablet.Solid == false)
		check("the tablet is read from the forecourt, near the door", (Vector3.new(tablet.At.X, 0, tablet.At.Z) - Vector3.new(gate.Outside.X, 0, gate.Outside.Z)).Magnitude < 40
			and tablet.At.Z > gate.Placement.Z)
	end
	check("BossArenas carves the tablet's text from the catalogue", has("src/server/Services/BossArenas.luau", "Narrative.Carvings[piece.Carving]")
		and has("src/server/Services/BossArenas.luau", "SurfaceGui"))
	local dressing = Overworld.courtDressing("TwinSentinels")
	check("the dressing stays deterministic with the tablet", #dressing == #Overworld.courtDressing("TwinSentinels"))
end

-- 6. The codex names the pair after the first clear -------------------------------------------------------------------
do
	-- CodexView reads its shared modules from ReplicatedStorage; hand it the real ones.
	local Codex = load("src/client/Controllers/CodexView.luau", {
		game = { GetService = function() return { AsurasPath = { Shared = { NarrativeCatalog = Narrative, WorldDefinitions = World, InputMap = InputMap,
			EndingRules = Ending } } } end },
	})
	local data = {}
	local db = { UpdateAsync = function(_, key, fn)
		local updated = fn(Store.Copy(data[key])); if updated then data[key] = Store.Copy(updated) end; return Store.Copy(updated)
	end }
	local now = 5000
	local store = Store.new(db, Profiles, { owner = "m4-05", now = function() return now end, wait = function() end, attempts = 1, leaseSeconds = 180 })
	local function view(id)
		local souls = store:Souls(id)
		return { inventory = { LoreEntries = {} }, bosses = souls.world.bosses, story = souls.world.story, unpaidBosses = souls.world.unpaidBosses }
	end
	local function twins(sum) for _, e in sum.Souls do if e.Id == "TwinSentinels" then return e end end return nil end
	assert(store:Load(55))
	assert(store:RecordBossDefeat(55, "GrandmasterShen", World.Bosses.GrandmasterShen.Essence))
	local before = twins(Codex.summary(view(55)))
	check("before the clear the codex keeps the pair unbound and unnamed", before and not before.Known and before.Title == "Unbound sovereign"
		and not string.find(before.Hint, "Voss", 1, true) and not string.find(before.Hint, "Bulwark", 1, true), before and before.Hint)
	-- A wipe after Zhao falls: his kill credit (mastery and ore, WorldService's commit) moves no sovereign flag.
	assert(store:Transaction(55, function(p)
		p.inventory.Materials.SpiritIronOre = (p.inventory.Materials.SpiritIronOre or 0) + 1
		local weapon = next(p.inventory.Weapons) -- mastery is kept only for an owned weapon
		if weapon then p.weaponMastery[weapon] = (p.weaponMastery[weapon] or 0) + 250 end
	end))
	local wiped = twins(Codex.summary(view(55)))
	check("Zhao's kill credit alone reveals nothing", wiped and not wiped.Known and wiped.Title == "Unbound sovereign")
	local rested = Codex.summary(view(55)).Rested
	assert(store:RecordBossDefeat(55, "TwinSentinels", boss.Essence))
	local after = Codex.summary(view(55))
	local entry = twins(after)
	check("after the first clear the pair is at rest under its pair name", entry and entry.Known and entry.Title == "The Twin Sentinels")
	check("and the codex names both fighters", entry and entry.Hint == "Marshal Voss and the Horned Bulwark, at rest", entry and entry.Hint)
	check("the clear counts one sovereign", after.Rested == rested + 1)
	assert(store:RecordBossDefeat(55, "TwinSentinels", boss.Essence))
	check("a replayed clear changes nothing in the codex", Codex.summary(view(55)).Rested == after.Rested and twins(Codex.summary(view(55))).Hint == entry.Hint)
	for _, e in after.Souls do
		if e.Known and e.Id ~= "TwinSentinels" then check(e.Id .. " keeps its plain 'at rest'", e.Hint == "at rest") end
	end
	-- An old Ash Pagoda flag is not the pair's clear (M4-04): the codex stays quiet.
	local legacyView = { inventory = { LoreEntries = {} }, bosses = { AshPagodaGeneral = true } }
	local legacy = twins(Codex.summary(legacyView))
	check("an old Ash Pagoda flag does not reveal the pair", legacy and not legacy.Known and legacy.Title == "Unbound sovereign")
	check("the existing codex suite's pair title still holds", has("tools/test_arsenal_codex.luau", 'full.Souls[5].Title == "The Twin Sentinels"'))
end

-- 6b. R-05 (creator O-D15): the pair is revealed only by an EARNED clear. A defeat under a tenth of the damage is an owed
-- mark (world.unpaidBosses) until a later credited victory clears it. Old profiles with the clear and no mark still see it.
do
	local Codex = load("src/client/Controllers/CodexView.luau", {
		game = { GetService = function() return { AsurasPath = { Shared = { NarrativeCatalog = Narrative, WorldDefinitions = World, InputMap = InputMap,
			EndingRules = Ending } } } end },
	})
	local data = {}
	local db = { UpdateAsync = function(_, key, fn)
		local updated = fn(Store.Copy(data[key])); if updated then data[key] = Store.Copy(updated) end; return Store.Copy(updated)
	end }
	local store = Store.new(db, Profiles, { owner = "r-05", now = function() return 7000 end, wait = function() end, attempts = 1, leaseSeconds = 180 })
	local essence = World.Bosses.TwinSentinels.Essence
	local function view(id)
		local souls = store:Souls(id)
		return { inventory = { LoreEntries = {} }, bosses = souls.world.bosses, story = souls.world.story, unpaidBosses = souls.world.unpaidBosses }
	end
	local function twins(sum) for _, e in sum.Souls do if e.Id == "TwinSentinels" then return e end end return nil end
	local function known(sum, id) for _, e in sum.Souls do if e.Id == id then return e.Known end end return nil end

	assert(store:Load(56))
	assert(store:RecordBossDefeat(56, "GrandmasterShen", World.Bosses.GrandmasterShen.Essence))
	local none = twins(Codex.summary(view(56)))
	check("R-05: no clear keeps the pair hidden", none and not none.Known and none.Title == "Unbound sovereign")

	assert(store:RecordBossDefeat(56, "TwinSentinels", essence, false))
	local owedSouls = store:Souls(56)
	check("R-05: an uncredited defeat is a clear with an owed mark", owedSouls.world.bosses.TwinSentinels == true and owedSouls.world.unpaidBosses.TwinSentinels == true)
	local owed = twins(Codex.summary(view(56)))
	check("R-05: a clear with an owed mark keeps the pair hidden", owed and not owed.Known and owed.Title == "Unbound sovereign", owed and owed.Title)
	check("R-05: the owed pair names nothing", owed and not string.find(owed.Hint, "Voss", 1, true) and not string.find(owed.Hint, "Bulwark", 1, true), owed and owed.Hint)
	check("R-05: an owed pair does not count as rested", Codex.summary(view(56)).Rested == 1, Codex.summary(view(56)).Rested)

	assert(store:RecordBossDefeat(56, "VenerableBaize", World.Bosses.VenerableBaize.Essence, false))
	check("R-05: an owed Baize is still at rest in the codex", known(Codex.summary(view(56)), "VenerableBaize") == true)
	check("R-05: an owed Baize does not reveal or hide the pair", twins(Codex.summary(view(56))).Known == false)

	assert(store:RecordBossDefeat(56, "TwinSentinels", essence))
	local paid = store:Souls(56)
	check("R-05: a later credited victory clears the owed mark", paid.world.unpaidBosses.TwinSentinels == nil)
	local earned = twins(Codex.summary(view(56)))
	check("R-05: a clear with no mark shows the pair", earned and earned.Known and earned.Title == "The Twin Sentinels", earned and earned.Title)
	check("R-05: and names both fighters", earned and earned.Hint == "Marshal Voss and the Horned Bulwark, at rest", earned and earned.Hint)

	assert(store:Load(57))
	assert(store:RecordBossDefeat(57, "TwinSentinels", essence))
	local fresh = twins(Codex.summary(view(57)))
	check("R-05: a credited first clear with no mark shows the pair", fresh and fresh.Known)

	local legacy = twins(Codex.summary({ inventory = { LoreEntries = {} }, bosses = { TwinSentinels = true }, story = {} }))
	check("R-05: an old profile with the clear and no unpaidBosses field shows the pair", legacy and legacy.Known and legacy.Title == "The Twin Sentinels")
	local empty = twins(Codex.summary({ inventory = { LoreEntries = {} }, bosses = { TwinSentinels = true }, story = {}, unpaidBosses = {} }))
	check("R-05: an empty unpaidBosses shows the pair", empty and empty.Known)
	local otherMark = twins(Codex.summary({ inventory = { LoreEntries = {} }, bosses = { TwinSentinels = true, VenerableBaize = true }, story = {}, unpaidBosses = { VenerableBaize = true } }))
	check("R-05: another sovereign's owed mark does not hide the pair", otherMark and otherMark.Known)
	local shenOwed = Codex.summary({ inventory = { LoreEntries = {} }, bosses = { GrandmasterShen = true, TwinSentinels = true }, story = {}, unpaidBosses = { GrandmasterShen = true } })
	check("R-05: an owed Shen is still at rest in the codex", known(shenOwed, "GrandmasterShen") == true)
	check("R-05: the server ships the owed marks to the codex", has("src/server/Services/DialogueActions.luau", "unpaidBosses"))
end

-- 7. Sovereign, reward and ending keys stay as they were ---------------------------------------------------------------
do
	check("six sovereigns, in order", table.concat(Narrative.Sovereigns, ",") == "GrandmasterShen,VenerableBaize,SlumberingTitan,SovereignWu,TwinSentinels,AzureWyrm")
	check("the ending counts the same six", table.concat(Ending.Sovereigns, ",") == table.concat(Narrative.Sovereigns, ","))
	check("the ending's flags", Ending.Flags.Released == "Released" and Ending.Flags.Crossed == "Crossed" and Ending.Flags.Remained == "Remained")
	check("nine inscriptions, in order", table.concat(Narrative.LoreOrder, ",") == "Pillars,Feast,Bell,Emissary,Bamboo,Founder,Wraith,Pagoda,Dawn")
	local qi = { Pillars = 100, Feast = 125, Bell = 125, Emissary = 150, Bamboo = 150, Founder = 125, Wraith = 175, Pagoda = 200, Dawn = 250 }
	local loreCount = 0
	for id, l in Narrative.Lore do
		loreCount += 1
		check("inscription " .. id .. " pays what it paid", qi[id] == l.Qi, l.Qi)
	end
	check("no new inscription", loreCount == 9)
	local trades = {}
	for id in Narrative.Trades do table.insert(trades, id) end
	table.sort(trades)
	check("the Hermit's trades", table.concat(trades, ",") == "AbyssalVoidGem,CelestialLightningGem,CrimsonFireGem,DragoniteCore,LastBreathTalisman,SpiritIronOre,StarfallShard")
	check("ids: TwinSentinels, GeneralZhao, IronBull and the legacy alias", World.Bosses.TwinSentinels ~= nil and Data.Entrance.GeneralZhao and Data.Entrance.IronBull
		and Arsenal.LegacyBosses.AshPagodaGeneral == "TwinSentinels" and boss.Partner.Weapon == "IronBullMaul")
	check("the pair's two gifts", Arsenal.Recipes.HeavenPiercingGuandao.Boss == "TwinSentinels" and Arsenal.Recipes.Thunderfall.Boss == "TwinSentinels")
	check("the pair's forge line", Arsenal.Prices.TwinSentinels == "Voss and the Bulwark paid with being two")
	check("forge order", table.concat(Arsenal.TokenOrder, ",") == "GrandmasterShen,DemonicChimera,VenerableBaize,SlumberingTitan,SovereignWu,TwinSentinels,AzureWyrm")
	check("Iron Oath: the pair's flag, 3,600 Essence and two Starfall Shards", Armor.Sets.IronOath.Boss == "TwinSentinels" and Armor.Sets.IronOath.Price == 3600
		and Armor.Sets.IronOath.Material == "StarfallShard" and Armor.Sets.IronOath.Need == 2)
	check("the clear pays 4,000 Essence", boss.Essence == 4000)
	check("save schema version 4", has("src/shared/ProfileSchema.luau", "local CURRENT_SCHEMA_VERSION = 4"))
	-- The first clear's payout through the real store.
	local data = {}
	local db = { UpdateAsync = function(_, key, fn)
		local updated = fn(Store.Copy(data[key])); if updated then data[key] = Store.Copy(updated) end; return Store.Copy(updated)
	end }
	local store = Store.new(db, Profiles, { owner = "m4-05-keys", now = function() return 7000 end, wait = function() end, attempts = 1, leaseSeconds = 180 })
	assert(store:Load(66))
	local essence = store:Souls(66).essence
	assert(store:RecordBossDefeat(66, "TwinSentinels", boss.Essence))
	local souls = store:Souls(66)
	local got = store:Get(66)
	check("the first clear: the pair's flag, its remembrance and 4,000 Essence", souls.world.bosses.TwinSentinels == true and souls.essence == essence + 4000
		and souls.inventory.remembrances.TwinSentinels ~= nil)
	check("the first clear's materials", got.inventory.Materials.SpiritIronOre ~= nil and got.inventory.Materials.StarfallShard ~= nil)
end

-- R-02 (O-D12, expansion M4-02): one finish shot covers both Twins when they fell together, and frames the last to fall when
-- they fell apart, as before. The server names the partner on the last body (AsuraFinishPair, set by BossDuo); BossCinematics
-- pairs the shot with it, resolving it on each frame until it arrives. The shot never changes a transparency or a brightness.
do
	local now = 300
	local slowed, released = {}, {}
	local Cinematics = load("src/client/Controllers/BossCinematics.luau", {
		game = SHOT_STAGE, RaycastParams = { new = function() return {} end }, Enum = { RaycastFilterType = { Exclude = "Exclude" } },
		script = { Parent = { WorldStateController = { DeathblowLands = 0.46 }, PlaybackScale = {
			request = function(model, key, scale) table.insert(slowed, { Model = model, Key = key, Scale = scale }) end,
			clear = function(key) table.insert(released, key) end } } },
		os = { clock = function() return now end },
	})
	local function fighter(id: number, look: string, at: any, span: number)
		local e = entity(id, look, "TwinSentinels", at)
		e.Model.GetExtentsSize = function() return Vector3.new(4, span, 3) end
		return e
	end
	local live = {}
	local player = { Model = { Name = "Player", GetAttribute = function() return nil end }, Root = { Position = Vector3.new(0, 0, 40) },
		Snapshot = { State = "Idle" } }
	local cstate = { Entities = {}, Get = function(_, id) return live[id] end, Own = function() return player end }
	local function camera(): any return { CFrame = CFrame.new(0, 300, 0), Focus = CFrame.new(), FieldOfView = 70 } end
	local function wasSlowed(model: any, key: string): boolean
		for _, r in slowed do if r.Model == model and r.Key == key and r.Scale == 0.25 then return true end end
		return false
	end
	-- Heads and feet of each body inside the 56-degree frame (the bound the entrance check above uses).
	local function inFrame(cam: any, bodies: { any }): boolean
		for _, body in bodies do
			for _, point in { body.Position + Vector3.new(0, body.Span * 0.75, 0), body.Position - Vector3.new(0, 3, 0) } do
				local q = cam.CFrame:PointToObjectSpace(point)
				local ahead = -q.Z
				if ahead <= 0 then return false end
				if math.deg(math.atan(math.abs(q.X) / ahead)) >= 38 or math.deg(math.atan(math.abs(q.Y) / ahead)) >= 26 then return false end
			end
		end
		return true
	end

	-- Together: Zhao and the Ox fell at once; the server names the partner on the last body (the Ox), and the shot pairs them.
	live[-21], live[-22] = fighter(-21, "GeneralZhao", CFrame.new(-4, 0, 0), 8), fighter(-22, "IronBull", CFrame.new(5, 0, 3), 8)
	live[-22].Model:SetAttribute("AsuraFinishPair", -21)
	local cam = camera()
	now = 300
	local shot = Cinematics.begin(cam, cstate, -22, 1.3, true)
	check("R-02 together: the finish pairs the last to fall with its partner", shot.With ~= nil and shot.With[1] == -22 and shot.With[2] == -21)
	now = 300.4
	Cinematics.step(shot, cstate, cam)
	check("the finisher's blade goes in at full speed: nothing is slowed before 0.46 s", #slowed == 0)
	now = 300.5
	Cinematics.step(shot, cstate, cam)
	check("R-02 together: the partner's clips slow with the shot", wasSlowed(live[-21].Model, "Finish") and wasSlowed(live[-22].Model, "Finish"))
	-- One after the other: the first is down when the shot begins, the blade still on its way to the second.
	local seen = #slowed
	live[-22].Snapshot, live[-21].Snapshot, live[-21].UpdatedAt = { State = "KO" }, { State = "DeathblowVictim", StateElapsed = 0.2 }, 300.5
	local second = Cinematics.begin(cam, cstate, -22, 1.3, true)
	now = 300.6
	Cinematics.step(second, cstate, cam)
	check("the second Twin's finisher reaches him at full speed", #slowed == seen)
	now = 300.77
	Cinematics.step(second, cstate, cam)
	check("and slows once the blade is in", #slowed > seen)
	live[-22].Snapshot, live[-21].Snapshot = nil, nil
	now = 301
	check("R-02 together: the pair shot is running at mid-shot", Cinematics.step(shot, cstate, cam))
	check("R-02 together: the frame is centred on the midpoint of both Twins", math.abs(cam.Focus.Position.X - 0.5) < 1e-3
		and math.abs(cam.Focus.Position.Z - 1.5) < 1e-3, string.format("focus %.2f, %.2f", cam.Focus.Position.X, cam.Focus.Position.Z))
	check("R-02 together: both Twins, heads and feet, are inside the one frame", inFrame(cam, {
		{ Position = Vector3.new(-4, 0, 0), Span = 8 }, { Position = Vector3.new(5, 0, 3), Span = 8 } }))
	check("R-02 together: the pair frame is the 56-degree shot", cam.FieldOfView == 56)
	local before = cam.CFrame
	now = 301.4
	check("R-02 together: the shot ends on time", not Cinematics.step(shot, cstate, cam))
	check("R-02 together: the camera is handed back untouched", (cam.CFrame.Position - before.Position).Magnitude < 1e-9)
	check("R-02 together: the finish slow motion is released", released[#released] == "Finish")

	-- A shot that begins as the blade goes in (a mastered weapon's finish) or after the fall slows at once; one that begins with the
	-- finisher waits for the blade, by his state's own age.
	for _, row in { { "DeathblowVictim", 0.5, true }, { "DeathblowVictim", 0.1, false }, { "KO", 0.02, true } } do
		slowed = {}
		live[-25] = fighter(-25, "IronBull", CFrame.new(5, 0, 3), 8)
		live[-25].Snapshot = { State = row[1], StateElapsed = row[2] }
		now = 300
		local s = Cinematics.begin(camera(), cstate, -25, 1.1, true)
		now = 300.02
		Cinematics.step(s, cstate, camera())
		check("a finishing shot on a body " .. row[2] .. " s into " .. row[1] .. (if row[3] then " slows at once" else " waits for the blade"), wasSlowed(live[-25].Model, "Finish") == row[3])
	end
	slowed, released = {}, {}

	-- Apart: no pair is named; the shot frames the last to fall alone, slows only its own clips, as before.
	slowed, released = {}, {}
	live[-31], live[-32] = fighter(-31, "GeneralZhao", CFrame.new(-4, 0, 0), 8), fighter(-32, "IronBull", CFrame.new(5, 0, 3), 8)
	cam = camera()
	now = 300
	shot = Cinematics.begin(cam, cstate, -32, 1.3, true)
	now = 300.5
	check("R-02 apart: the finish stays on the last to fall", Cinematics.step(shot, cstate, cam) and shot.With == nil)
	check("R-02 apart: the shot frames the last to fall", math.abs(cam.Focus.Position.X - 5) < 1e-3 and math.abs(cam.Focus.Position.Z - 3) < 1e-3)
	check("R-02 apart: the shot is at the finish's 46-degree view", cam.FieldOfView == 46)
	check("R-02 apart: the partner's clips are not slowed", not wasSlowed(live[-31].Model, "Finish"))
	now = 301.4
	check("R-02 apart: the shot ends and releases the slow motion", not Cinematics.step(shot, cstate, cam) and released[#released] == "Finish")

	-- The pair's name arrives a frame after the cue: the shot picks the partner up.
	live[-41], live[-42] = fighter(-41, "GeneralZhao", CFrame.new(-4, 0, 0), 8), fighter(-42, "IronBull", CFrame.new(5, 0, 3), 8)
	cam = camera()
	now = 300
	local late = Cinematics.begin(cam, cstate, -41, 1.3, true)
	check("R-02 late name: no pair until the server's name is in the world", late.With == nil)
	live[-41].Model:SetAttribute("AsuraFinishPair", -42)
	now = 300.2
	check("R-02 late name: the next frame pairs the shot", Cinematics.step(late, cstate, cam) and late.With ~= nil and late.With[2] == -42)

	-- The player's own death ends a pair shot at once, as it ends a single one.
	local dying = Cinematics.begin(cam, cstate, -41, 1.3, true)
	player.Snapshot.State = "KO"
	now = 300.1
	check("R-02 together: the player's death ends the pair shot", not Cinematics.step(dying, cstate, cam))
	player.Snapshot.State = "Idle"
end
-- R-02 follow-up: the cue can name the partner at once (begin's trailing partner), and a name that arrives late by attribute
-- eases the camera into the pair framing instead of snapping.
do
	local now = 300
	local slowed = {}
	local Cinematics = load("src/client/Controllers/BossCinematics.luau", {
		game = SHOT_STAGE, RaycastParams = { new = function() return {} end }, Enum = { RaycastFilterType = { Exclude = "Exclude" } },
		script = { Parent = { WorldStateController = { DeathblowLands = 0.46 }, PlaybackScale = {
			request = function(model, key, scale) table.insert(slowed, { Model = model, Key = key, Scale = scale }) end,
			clear = function() end } } },
		os = { clock = function() return now end },
	})
	local function fighter(id: number, look: string, at: any)
		local e = entity(id, look, "TwinSentinels", at)
		e.Model.GetExtentsSize = function() return Vector3.new(4, 8, 3) end
		return e
	end
	local live = {}
	local player = { Model = { Name = "Player", GetAttribute = function() return nil end }, Root = { Position = Vector3.new(0, 0, 40) },
		Snapshot = { State = "Idle" } }
	local cstate = { Entities = {}, Get = function(_, id) return live[id] end, Own = function() return player end }
	local function camera(): any return { CFrame = CFrame.new(0, 300, 0), Focus = CFrame.new(), FieldOfView = 70 } end

	-- Named by the cue: no attribute anywhere, and the pair is framed from the very first step.
	live[-51], live[-52] = fighter(-51, "GeneralZhao", CFrame.new(-4, 0, 0)), fighter(-52, "IronBull", CFrame.new(5, 0, 3))
	local cam = camera()
	now = 300
	local shot = Cinematics.begin(cam, cstate, -52, 1.3, true, -51)
	check("R-02 cue partner: the shot is a pair at begin", shot.With ~= nil and shot.With[1] == -52 and shot.With[2] == -51)
	now = 300.05
	check("R-02 cue partner: first step runs the pair shot", Cinematics.step(shot, cstate, cam))
	check("R-02 cue partner: the first step already frames both (midpoint focus, 56 degrees)",
		math.abs(cam.Focus.Position.X - 0.5) < 1e-3 and math.abs(cam.Focus.Position.Z - 1.5) < 1e-3 and cam.FieldOfView == 56)
	check("R-02 cue partner: no ease is needed", shot.Ease == nil)
	now = 300.5 -- the blade is in at 0.46; nothing slows before it
	Cinematics.step(shot, cstate, cam)
	local wasSlowed = false
	for _, r in slowed do if r.Model == live[-51].Model and r.Scale == 0.25 then wasSlowed = true end end
	check("R-02 cue partner: the partner's clips slow with the shot", wasSlowed)
	check("R-02 cue partner: an absent or self partner leaves the shot single",
		Cinematics.begin(cam, cstate, -52, 1.3, true, nil).With == nil and Cinematics.begin(cam, cstate, -52, 1.3, true, -52).With == nil)

	-- Named late by the attribute: the camera glides from the single framing, in position and lens, over at least 1/3 s.
	live[-61], live[-62] = fighter(-61, "GeneralZhao", CFrame.new(-4, 0, 0)), fighter(-62, "IronBull", CFrame.new(5, 0, 3))
	cam = camera()
	now = 300
	local late = Cinematics.begin(cam, cstate, -62, 2.0, true)
	now = 300.7
	Cinematics.step(late, cstate, cam)
	check("R-02 late name: the shot is single and at the finish lens first", late.With == nil and cam.FieldOfView == 46)
	local lastPos, lastFov = cam.CFrame.Position, cam.FieldOfView
	live[-62].Model:SetAttribute("AsuraFinishPair", -61)
	now = 300.75
	Cinematics.step(late, cstate, cam)
	check("R-02 late name: the step that learns the name does not move the camera or the lens",
		(cam.CFrame.Position - lastPos).Magnitude < 1e-6 and cam.FieldOfView == lastFov and late.With ~= nil)
	local steps, jumps, fovs, t = {}, {}, {}, 300.75
	local from = cam.CFrame.Position
	while t < 301.3 do
		t += 0.1
		now = t
		local before, beforeFov = cam.CFrame.Position, cam.FieldOfView
		Cinematics.step(late, cstate, cam)
		table.insert(jumps, (cam.CFrame.Position - before).Magnitude)
		table.insert(fovs, math.abs(cam.FieldOfView - beforeFov))
		table.insert(steps, cam.FieldOfView)
	end
	local total = (cam.CFrame.Position - from).Magnitude
	local worst, worstFov = 0, 0
	for i = 1, #jumps do worst, worstFov = math.max(worst, jumps[i]), math.max(worstFov, fovs[i]) end
	check("R-02 late name: no single 0.1 s step covers more than a third of the way in", total > 1 and worst <= total * 0.34 + 1e-6,
		string.format("worst %.2f of %.2f", worst, total))
	check("R-02 late name: the lens eases too, never a jump past a third of the 10-degree change", worstFov <= 10 * 0.34 + 1e-6)
	check("R-02 late name: the ease lands on the 56-degree pair framing", cam.FieldOfView == 56
		and math.abs(cam.Focus.Position.X - 0.5) < 1e-3)
	check("R-02 late name: it takes at least a third of a second", late.Ease ~= nil and steps[1] > 46 and steps[2] > steps[1] and steps[3] < 56)
end
do
	local text = string.gsub(src("src/client/Controllers/BossCinematics.luau"), "LocalTransparencyModifier", "") -- the oath's shot alone hides who stands in it
	check("R-02 nothing flashes: BossCinematics changes no transparency, brightness or tween", not string.find(text, "Transparency", 1, true)
		and not string.find(text, "Brightness", 1, true) and not string.find(text, "TweenService", 1, true))
	check("R-02 the server and client agree on the pair attribute", has("src/server/Services/BossDuo.luau", '"AsuraFinishPair"')
		and has("src/client/Controllers/BossCinematics.luau", '"AsuraFinishPair"'))
end

print(string.format("twins entrance: %d passed, %d failed", passed, failed))
if failed > 0 then error("twins entrance regression failed") end
