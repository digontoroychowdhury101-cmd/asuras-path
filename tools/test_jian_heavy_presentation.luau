--!nonstrict
-- The Jian heavy's authored presentation (Falling Star Thrust), offline. The release cue fires once per occurrence as
-- the clip's own clock crosses 300 ms, and a skipped or stale cue is dropped (FighterAnimations). Only Jian_Heavy
-- contacts and whiffs carry presentation metadata, captured before deferral and packed beside the point
-- (CharacterService); one contact decodes to one shared record (WorldStateController). A tagged outcome is presented
-- once with embers and sound, never a light, flash, ring, stock stop or camera kick (GameFeelController, CombatVfx),
-- and the thrust's trace is unlit muted brass (WeaponTrails). Real modules under Lune with engine services faked: this
-- says nothing about rendered playback, audio onset, luminance or feel in Studio.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox") :: any
local Combat = require("../src/simulation/CombatRules")
local Tempo = require("../src/simulation/Tempo")
local Prediction = require("../src/simulation/LocalPrediction")
local Timing = require("../src/simulation/AnimationTiming")
local Foot = require("../src/simulation/FootStep")
local Strike = require("../src/simulation/StrikeGeometry")
local Weapons = require("../src/simulation/WeaponSchema")
local Settings = require("../src/shared/CombatSettings")
local Trajectories = require("../src/shared/StrikeTrajectories")
local Catalog = require("../src/shared/AnimationCatalog")
local Assets = require("../src/shared/PresentationAssets")
local Easing = require("../src/shared/EffectEasing")
local Contact = require("../src/shared/ContactCues")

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
local function between(text: string, from: string, to: string): string
	local a = assert(string.find(text, from, 1, true), from)
	return string.sub(text, a, (assert(string.find(text, to, a, true), to)) - 1)
end
local function near(a: number?, b: number, tolerance: number?): boolean
	return a ~= nil and math.abs(a - b) <= (tolerance or 1e-6)
end
local service = fs.readFile("src/server/CharacterService.luau")
local heavy = Trajectories.forMove("Jian_Heavy")
local heavyId = Catalog.weapon("Jian", "Heavy").Custom

-------------------------------------------------------------------------------------------------
-- Harness: one server clock and engine services faked as in test_stage3_motion
-------------------------------------------------------------------------------------------------

local clock = 100
local wall = 500 -- os.clock as GameFeel sees it, so a check can pass a same-key sound throttle without moving server time
local quiet = { Connect = function() return { Disconnect = function() end, Connected = true } end }
local function finder(t)
	return setmetatable(t, { __index = { WaitForChild = function(self, n) return rawget(self, n) end } })
end
local player = {
	UserId = 1, Name = "Owner", CharacterAdded = quiet,
	GetAttribute = function() return nil end, GetAttributeChangedSignal = function() return quiet end,
}
local Workspace: any = {
	Children = {}, GetServerTimeNow = function() return clock end, WaitForChild = function() return nil end, Attributes = {},
	GetAttribute = function(self, name) return self.Attributes[name] end,
	Blockcast = function() return nil end,
	Raycast = function(_, origin, direction)
		if 0 > origin.Y or 0 < origin.Y + direction.Y then
			return nil
		end
		return { Position = V3.new(origin.X, 0, origin.Z) }
	end,
}
local comfort = { Reduced = false, Motion = false, Flashes = false }
local Preference = {
	reduced = function() return comfort.Reduced end,
	reducedMotion = function() return comfort.Motion end,
	reducedFlashes = function() return comfort.Flashes end,
	flash = function(value) return if comfort.Flashes then value * 0.35 else value end,
	motion = function(value) return if comfort.Motion then value * 0.25 else value end,
}
-- A mutable copy, so a check can take the ember texture away.
local textures = table.clone(Assets.Textures)
local assets = { Audio = Assets.Audio, Textures = textures, Limits = Assets.Limits }
local shared = finder({
	Simulation = finder({ CombatRules = Combat, LocalPrediction = Prediction, AnimationTiming = Timing, FootStep = Foot, WeaponSchema = Weapons,
		MoveSchema = require("../src/simulation/MoveSchema"), StrikeGeometry = Strike }),
	Shared = finder({ AnimationCatalog = Catalog, WorldDefinitions = { Mobs = {} }, BossBodies = require("../src/shared/BossBodies"), StrikeTrajectories = Trajectories, CombatSettings = Settings,
		EffectsPreference = Preference, PresentationAssets = assets, EffectEasing = Easing, QuestRules = { Guard = "Fo01_A" },
		CombatCueNames = require("../src/shared/CombatCueNames") }),
})
local lifetimes, finishes = {}, {}
local services = {
	Players = { LocalPlayer = player, PlayerAdded = quiet, GetPlayers = function() return {} end, GetPlayerFromCharacter = function() return nil end },
	Workspace = Workspace,
	CollectionService = { GetTagged = function() return {} end, GetInstanceAddedSignal = function() return quiet end },
	ReplicatedStorage = finder({ AsurasPath = shared }),
	RunService = { IsStudio = function() return false end },
	ContentProvider = { PreloadAsync = function() end },
	Lighting = roblox.Instance.new("Folder"),
	SoundService = roblox.Instance.new("SoundService"),
	TweenService = { Create = function() return { Play = function() end, Cancel = function() end } end },
	Debris = { AddItem = function(_, item, seconds)
		lifetimes[item] = seconds
		finishes[item] = (finishes[item] or 0) + 1
	end },
}
roblox.implementMethod("Workspace", "GetServerTimeNow", function() return clock end)
roblox.implementMethod("ParticleEmitter", "Emit", function(self, count)
	rawset(self, "Emitted", (rawget(self, "Emitted") or 0) + count)
end)
local world = roblox.Instance.new("Workspace") -- what GameFeel and CombatVfx parent their folder to
local function environment(script: any?, space: any?, timer: (() -> number)?)
	return {
		game = { GetService = function(_, n) return assert(services[n], n) end },
		os = { clock = timer or function() return clock end },
		task = { spawn = function() end, delay = function() end, defer = function() end, cancel = function() end },
		Vector3 = V3, Vector2 = roblox.Vector2, CFrame = CF, Enum = roblox.Enum, Color3 = roblox.Color3,
		Instance = { new = function(kind)
			if kind == "Animation" then return { AnimationId = "", Destroy = function() end } end
			return roblox.Instance.new(kind)
		end },
		ColorSequence = roblox.ColorSequence, NumberSequence = roblox.NumberSequence, NumberSequenceKeypoint = roblox.NumberSequenceKeypoint,
		NumberRange = roblox.NumberRange, UDim2 = roblox.UDim2, Random = roblox.Random, RaycastParams = roblox.RaycastParams,
		TweenInfo = { new = function(...) return { ... } end },
		require = function(m) return m end, warn = function(...) print("warn:", ...) end, script = script, workspace = space or Workspace,
	}
end
local function load(path: string, script: any?, space: any?, timer: (() -> number)?)
	return luau.load(fs.readFile(path), { debugName = path, environment = environment(script, space, timer) })()
end
local PlaybackScale = load("src/client/Controllers/PlaybackScale.luau")
local ActorPose = load("src/client/Controllers/ActorPose.luau")
local World = load("src/client/Controllers/WorldStateController.luau")
local Fighter = load("src/client/Controllers/FighterAnimations.luau", { Parent = { PlaybackScale = PlaybackScale, ActorPose = ActorPose } })
local net = finder({ StateSnapshots = { OnClientEvent = quiet } })

-- A fake AnimationTrack (as test_stage3_motion): it advances by its speed and counts seeks.
local function clipLength(id: string): number
	for key, name in { Light1 = "Jian_L1", Heavy = "Jian_Heavy" } do
		local slot = Catalog.weapon("Jian", key :: any)
		if slot and slot.Custom == id then
			return Trajectories.forMove(name).ClipLength
		end
	end
	if id == Catalog.universal("Deflect").Custom then
		return 0.317
	end
	return 1
end
local DEFLECT = assert(Catalog.universal("Deflect").Custom, "the parry clip is published")
local function newTrack(id: string)
	local t = { Animation = { AnimationId = id }, IsPlaying = false, Length = clipLength(id), Speed = 1, Looped = false, Seeks = 0 }
	local position = 0
	function t:Play(_, _, speed)
		self.IsPlaying = true
		position = 0
		self.Speed = speed or 1
	end
	function t:Stop() self.IsPlaying = false end
	function t:Destroy() end
	function t:AdjustSpeed(speed) self.Speed = speed end
	function t:Advance(dt)
		if self.IsPlaying then
			position += self.Speed * dt
			if position >= self.Length then
				if self.Looped then
					position %= self.Length
				else
					position = self.Length
					self.IsPlaying = false
				end
			end
		end
	end
	return setmetatable(t, {
		__index = function(_, key) if key == "TimePosition" then return position end return nil end,
		__newindex = function(self, key, value)
			if key == "TimePosition" then
				rawset(self, "Seeks", rawget(self, "Seeks") + 1)
				position = value
			else
				rawset(self, key, value)
			end
		end,
	})
end

-- The owner's scene: the real WorldStateController and FighterAnimations, one Jian fighter published from a real
-- Combat fighter, and a recorder on the release cue.
local sampleTick = 0
local function scene()
	local state = World.new(net)
	local root = roblox.Instance.new("Part")
	root.Size = V3.new(2, 2, 1)
	root.CFrame = CF.new(0, 3, 0)
	root.AssemblyLinearVelocity = V3.zero
	local fighter = Combat.new(1, "Jian", clock)
	local model = roblox.Instance.new("Model")
	model.Parent = roblox.Instance.new("Folder")
	root.Parent = model
	local tracks = {}
	local animator = {
		LoadAnimation = function(_, animation)
			local track = newTrack(animation.AnimationId)
			tracks[animation.AnimationId] = track
			return track
		end,
		AnimationPlayed = quiet, GetPlayingAnimationTracks = function() return {} end,
	}
	local humanoid = { RigType = roblox.Enum.HumanoidRigType.R15, FindFirstChildOfClass = function() return animator end, MoveDirection = V3.zero, GetState = function() return roblox.Enum.HumanoidStateType.Running end }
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
	local releases = {}
	animations.OnRelease = function(m, move, key, at)
		local track = tracks[heavyId]
		table.insert(releases, { Model = m, Move = move, Key = key, At = at, Clip = track and track.TimePosition, Clock = clock })
	end
	-- One client frame in Bootstrap's order: state, then playback; the engine advances the tracks after.
	local function frame()
		state:Step(1 / 60)
		animations:Update(1 / 60)
		for _, track in tracks do
			track:Advance(1 / 60)
		end
		clock += 1 / 60
	end
	frame()
	return { State = state, Fighter = fighter, Publish = publish, Frame = frame, Tracks = tracks, Releases = releases, Model = model, Entity = entity, Animations = animations }
end
local function frames(s, count: number)
	for _ = 1, count do
		s.Frame()
	end
end

-------------------------------------------------------------------------------------------------
-- R. The release cue: once per occurrence, from the clip's own clock
-------------------------------------------------------------------------------------------------

do
	local function run(watch, key: string, clips: { number }): { number }
		local fired = {}
		for _, clip in clips do
			if Fighter.releaseStep(watch, key, clip, 0.3, heavy.ClipActiveEnd) then
				table.insert(fired, clip)
			end
		end
		return fired
	end
	local watch = { Fired = false }
	local fired = run(watch, "Jian_Heavy#1", { 0, 0.1, 0.2, 0.29, 0.31, 0.33, 0.35, 0.5, 0.68 })
	check("R-01 the beat's crossing fires once", #fired == 1 and fired[1] == 0.31, #fired)
	check("R-01 a clip held by hitstop does not fire again", #run(watch, "Jian_Heavy#1", { 0.31, 0.31, 0.32 }) == 0)
	check("R-02 landing exactly on the beat fires", #run({ Fired = false }, "k", { 0.2833, 0.3 }) == 1)
	check("R-03 the next occurrence fires again", #run(watch, "Jian_Heavy#2", { 0, 0.15, 0.3167 }) == 1)
	check("R-04 a clip first seen past the beat never fires", #run({ Fired = false }, "k", { 0.32, 0.34, 0.36 }) == 0)
	local seated = { Fired = false }
	run(seated, "k", { 0.1 })
	seated.At = nil -- what drive() does when it seats the clip
	check("R-05 a seat across the beat drops the cue", #run(seated, "k", { 0.35, 0.36 }) == 0)
	local late = { Fired = false }
	check("R-06 a frame that lands past the active window drops the cue", #run(late, "k", { 0.29, 0.4 }) == 0)
	check("R-06 and it stays dropped when the clip is pulled back", #run(late, "k", { 0.25, 0.31 }) == 0)
	local back = { Fired = false }
	run(back, "k", { 0.29, 0.31 })
	check("R-07 a backward correction after the release does not repeat it", #run(back, "k", { 0.25, 0.31 }) == 0)
end

do
	-- The owner's heavy from its first frame, on the real playback owner.
	local s = scene()
	local start = clock
	assert(Combat.tryAttack(s.Fighter, "Heavy", clock))
	s.Publish()
	frames(s, 50)
	local r = s.Releases[1]
	check("R-10 a heavy releases once", #s.Releases == 1, #s.Releases)
	check("R-10 on the frame its clip crosses 300 ms", r and r.Clip >= 0.3 - 1e-6 and r.Clip < 0.3 + 1 / 60 + 1e-6, r and r.Clip)
	check("R-10 naming the model, the move, its occurrence and the attacker's position", r and r.Model == s.Model and r.Move == "Jian_Heavy"
		and string.find(r.Key, "Jian_Heavy#", 1, true) == 1 and typeof(r.At) == "Vector3")
	-- AnimationCatalog's 0.85 is the stock stand-in's speed; the authored clip plays at its own, so its clock is the server's.
	check("R-11 the authored clip runs at 1x: 300 ms of clip is 300 ms after the move's start", r and math.abs((r.Clock - start) - r.Clip) < 1 / 60 + 1e-6,
		r and (r.Clock - start) - r.Clip)
	check("R-11 the slot's 0.85 applies only to the stock stand-in", Catalog.weapon("Jian", "Heavy").FallbackSpeed == 0.85
		and Catalog.speed(Catalog.weapon("Jian", "Heavy"), "R15") == 1)
	s.Fighter.State = "Idle"
	s.Publish()
	s.Frame()
	assert(Combat.tryAttack(s.Fighter, "Heavy", clock))
	s.Publish()
	frames(s, 30)
	check("R-12 the next heavy is a new occurrence with its own release", #s.Releases == 2 and s.Releases[2].Key ~= s.Releases[1].Key, #s.Releases)
	s.State:Destroy()

	-- A feint inside its window comes before the beat.
	s = scene()
	assert(Combat.tryAttack(s.Fighter, "Heavy", clock))
	s.Publish()
	frames(s, 8)
	check("R-13 setup: the feint is accepted", (Combat.tryFeint(s.Fighter, clock, {})))
	s.Publish()
	frames(s, 40)
	check("R-13 a feint before the beat has no release", #s.Releases == 0, #s.Releases)
	s.State:Destroy()

	-- A new observer seeing the swing 340 ms in is seated past the beat: its cue is stale.
	s = scene()
	check("R-14 setup: the late heavy starts", (Combat.tryAttack(s.Fighter, "Heavy", clock - 0.34)))
	s.Publish()
	frames(s, 30)
	check("R-14 a swing first seen past the beat is seated there", (s.Tracks[heavyId] and s.Tracks[heavyId].Seeks or 0) >= 1)
	check("R-14 and drops its release", #s.Releases == 0, #s.Releases)
	s.State:Destroy()

	-- Seen 250 ms in, it keeps a shortened windup at the bounded rate and still releases.
	s = scene()
	check("R-15 setup: the heavy starts", (Combat.tryAttack(s.Fighter, "Heavy", clock - 0.25)))
	s.Publish()
	frames(s, 30)
	check("R-15 a swing first seen before the beat releases once", #s.Releases == 1, #s.Releases)
	s.State:Destroy()

	s = scene()
	assert(Combat.tryAttack(s.Fighter, "Light", clock))
	s.Publish()
	frames(s, 40)
	check("R-16 a light swing has no release", #s.Releases == 0, #s.Releases)
	s.State:Destroy()
	check("R-17 one release route: no animation marker", not string.find(fs.readFile("src/client/Controllers/FighterAnimations.luau"), "GetMarkerReachedSignal", 1, true))
end

-------------------------------------------------------------------------------------------------
-- M. Presentation metadata: scoped to Jian_Heavy, captured at contact, beside the point
-------------------------------------------------------------------------------------------------

local geo = { Vector3 = V3, CFrame = CF, math = math, table = table, type = type, setmetatable = setmetatable, ipairs = ipairs, pairs = pairs,
	next = next, assert = assert, error = error, tostring = tostring, string = string, os = os }
local Lag = luau.load(fs.readFile("src/server/LagCompensation.luau"), { debugName = "LagCompensation", environment = geo })()
local contactChunk = "local Combat, Lag, TICK, FACING_DOT, entities, frameEvents, eventPoints, Strike, Trajectories, Contact = ...\n"
	.. "local function alive() return true end\nlocal function hostile() return true end\n"
	.. "local function facingDot() return 1 end\nlocal function awardXp() end\n"
	.. between(service, "local function flatUnit(", "\nlocal function facingDot(") .. "\n"
	.. between(service, "local function weaponSegment(", "\n-------") .. "\n"
	.. between(service, "local function facingAt(", "\n-- Enemy deaths are authored")
	.. "\nreturn resolveContacts, resolveContact, annotateWhiffs, eventPresentation"
local T = 100
local function duel(kind: string, distance: number, defer: boolean?)
	local entities, frameEvents, points = {}, {}, {}
	local resolveContacts, resolveContact, annotateWhiffs, tags = luau.load(contactChunk, { debugName = "Contacts", environment = geo })(
		Combat, Lag, Tempo.TickSeconds, 0.15, entities, frameEvents, points, Strike, Trajectories, Contact)
	local a, b = Combat.new(1, "Jian", T), Combat.new(-1, "Jian", T)
	local aRoot = CF.lookAt(V3.new(0, 3.2, 0), V3.new(0, 3.2, -10))
	local bRoot = CF.lookAt(V3.new(0, 3.39, -distance), V3.new(0, 3.39, 0))
	local history = Lag.newHistory()
	for i = -30, 0 do
		Lag.record(history, T + i * Tempo.TickSeconds, bRoot, V3.zero)
	end
	local model = { GetAttribute = function() return nil end }
	local ea = { Id = 1, Fighter = a, Root = { CFrame = aRoot, Position = aRoot.Position }, Model = model, Omni = { YawFor = -1 }, History = Lag.newHistory() }
	local eb = { Id = -1, Fighter = b, Root = { CFrame = bRoot, Position = bRoot.Position }, Model = model, Omni = { YawFor = -1 }, History = history }
	entities[1], entities[-1] = ea, eb
	assert(Combat.tryAttack(a, kind, T))
	local out = { Events = frameEvents, Points = points, Tags = tags, Start = a.MoveStart, Held = nil, Before = 0 }
	local found, t = {}, T
	for _ = 1, 50 do
		t += Tempo.TickSeconds
		Lag.record(history, t, bRoot, V3.zero)
		if a.State == "Active" then
			resolveContacts(ea, t, if defer then found else nil)
		end
		if defer and #found > 0 then
			out.Held, out.Before = found[1], #frameEvents
			a.MoveStart += 1 -- the attacker has moved on by the time the defender's grace runs out
			resolveContact(found[1], t + 0.1)
			break
		end
		local from = #frameEvents + 1
		Combat.step(a, t, Tempo.TickSeconds, frameEvents)
		Combat.step(b, t, Tempo.TickSeconds, frameEvents)
		annotateWhiffs(from)
	end
	return out
end
local function first(events, kind: string)
	for _, event in events do
		if event.Kind == kind then
			return event
		end
	end
	return nil
end

do
	local hit = duel("Heavy", 5)
	local event = first(hit.Events, "Hit")
	local tag = event and hit.Tags[event]
	check("M-01 a Jian heavy hit lands", event ~= nil)
	check("M-01 and names who swung which move from when, at whom", tag ~= nil and tag.a == 1 and tag.d == -1 and tag.mv == "Jian_Heavy" and tag.st == hit.Start)
	check("M-01 with its contact time", tag ~= nil and type(tag.c) == "number" and tag.c > hit.Start and tag.c <= hit.Start + 0.4)
	check("M-02 beside its point", event ~= nil and hit.Points[event] ~= nil)
	local same, count = true, 0
	for _, value in hit.Tags do
		count += 1
		same = same and value == tag
	end
	check("M-02 every event of the contact shares the one capture", count >= 1 and same, count)

	local light = duel("Light", 5)
	check("M-03 a light hit lands with no presentation", first(light.Events, "Hit") ~= nil and next(light.Tags) == nil)

	local whiff = duel("Heavy", 30)
	local missed = first(whiff.Events, "Whiff")
	local whiffTag = missed and whiff.Tags[missed]
	check("M-04 a Jian heavy whiff is tagged so it shares the one release sound", whiffTag ~= nil and whiffTag.a == 1 and whiffTag.d == 0
		and whiffTag.mv == "Jian_Heavy" and whiffTag.st == whiff.Start and whiffTag.c == nil)
	local lightWhiff = duel("Light", 30)
	check("M-04 a light whiff is not", first(lightWhiff.Events, "Whiff") ~= nil and next(lightWhiff.Tags) == nil)

	local held = duel("Heavy", 5, true)
	check("M-05 a held contact keeps its capture", held.Held ~= nil and held.Held.Presentation ~= nil and held.Held.Presentation.st == held.Start)
	local late = nil
	for index = held.Before + 1, #held.Events do
		late = late or held.Tags[held.Events[index]]
	end
	check("M-05 resolved after the attacker moved on, it still names the swing it came from", late ~= nil and late.st == held.Start and late.a == 1 and late.d == -1)
end

-------------------------------------------------------------------------------------------------
-- F. Packing: the capture rides beside the point, every existing field kept
-------------------------------------------------------------------------------------------------

local flushed
do
	local chunk = "local frameEvents, eventPoints, eventPresentation, eventListeners, eventRemote, Combat, PROTOCOL_TAG = ...\n"
		.. between(service, "local function flushEvents(", "\nlocal function stepFighter(") .. "\nreturn flushEvents"
	local frameEvents, points, tags = {}, {}, {}
	local remote = { FireAllClients = function(_, payload) flushed = payload end }
	local flush = luau.load(chunk, { debugName = "Flush", environment = {} })(frameEvents, points, tags, {}, remote, Combat, "Asura1")
	local capture = { a = 1, d = 2, mv = "Jian_Heavy", st = 99.5, c = 99.85 }
	local bleed = { Kind = "BleedProc", Source = 1, Target = 2, Value = 3.333, Region = "Torso" }
	local hit = { Kind = "Hit", Source = 1, Target = 2, Value = 20, Region = "Torso" }
	local block = { Kind = "Block", Source = 3, Target = 2, Value = 1 }
	local at = V3.new(1, 2, 3)
	for _, event in { bleed, hit, block } do
		table.insert(frameEvents, event)
	end
	points[bleed], points[hit], points[block] = at, at, V3.new(4, 5, 6)
	tags[bleed], tags[hit] = capture, capture
	flush(100)
	local items = flushed and flushed.e
	check("F-01 the batch keeps every existing field", items and #items == 3 and flushed.v == "Asura1" and flushed.t == 100 and items[2].k == Combat.EventCodes.Hit
		and items[2].s == 1 and items[2].t == 2 and items[2].v == 20 and items[2].r == "Torso" and items[2].p == at and items[1].v == 3.33)
	check("F-02 tagged events carry the capture", items and items[1].m and items[2].m and items[2].m.a == 1 and items[2].m.d == 2
		and items[2].m.mv == "Jian_Heavy" and items[2].m.st == 99.5 and items[2].m.c == 99.85)
	check("F-02 each in its own table", items and items[1].m ~= items[2].m and items[2].m ~= capture)
	check("F-03 an untagged event carries none", items and items[3].m == nil and items[3].p ~= nil)
	check("F-04 the tick's metadata clears with its events", #frameEvents == 0 and next(tags) == nil and next(points) == nil)
end

-------------------------------------------------------------------------------------------------
-- W. Decoding: one record per contact, listing its kinds; malformed metadata dropped
-------------------------------------------------------------------------------------------------

do
	local state = World.new(net)
	local received = {}
	state:OnEvent(function(event) table.insert(received, event) end)
	state:Receive(flushed)
	local bleed, hit, block = received[1], received[2], received[3]
	local p = hit and hit.Presentation
	check("W-01 tagged events decode their presentation", p and p.Attacker == 1 and p.Defender == 2 and p.Move == "Jian_Heavy" and p.Start == 99.5 and p.Contact == 99.85)
	check("W-02 one contact's events share one record that lists their kinds", bleed and bleed.Presentation == p and p and #p.Kinds == 2
		and p.Kinds[1] == "BleedProc" and p.Kinds[2] == "Hit")
	check("W-03 an untagged event decodes as before", block and block.Kind == "Block" and block.Presentation == nil and block.Point ~= nil and block.Value == 1)
	received = {}
	local code = Combat.EventCodes
	state:Receive({ v = "Asura1", t = 101, e = {
		{ k = code.Hit, s = 1, t = 2, v = 5, m = { a = 1, d = 2, mv = "Jian_Heavy", st = 100 } },
		{ k = code.Hit, s = 1, t = 3, v = 5, m = { a = 1, d = 3, mv = "Jian_Heavy", st = 100 } },
		{ k = code.Hit, s = 1, t = 4, v = 5, m = { a = "1", d = 4, mv = "Jian_Heavy", st = 100 } },
		{ k = code.Hit, s = 1, t = 5, v = 5, m = 7 },
	} })
	check("W-04 each defender of a swing is its own contact", received[1] and received[2] and received[1].Presentation and received[2].Presentation
		and received[1].Presentation ~= received[2].Presentation and received[1].Presentation.Key ~= received[2].Presentation.Key)
	check("W-05 malformed metadata is dropped and the event kept", #received == 4 and received[3].Presentation == nil and received[4].Presentation == nil)
	state:Destroy()
end

-------------------------------------------------------------------------------------------------
-- T. The trace: the Jian heavy's own style, every other swing unchanged
-------------------------------------------------------------------------------------------------

do
	local stopped = false
	local Trails = load("src/client/Controllers/WeaponTrails.luau", { Parent = { PlaybackScale = PlaybackScale, ParryClash = { meets = function() return stopped end }, BladeSmear = { on = function() return false end } } })
	local own = { Root = { Position = V3.new(0, 3, 30) } }
	local root = { CFrame = CF.new(0, 3, 0), Position = V3.new(0, 3, 0) }
	local model = { GetAttribute = function() return nil end, GetScale = function() return 1 end }
	local entity = { Root = root, Model = model }
	local state = { Own = function() return own end, Get = function() return entity end, Entities = { [7] = entity } }
	local function beams(move: string)
		local data = Trajectories.forMove(move)
		local trails = Trails.new(state)
		PlaybackScale.request(model :: any, "TestHold", 0, math.huge) -- widths are read as drawn: hold the fade
		local clip = 0
		trails.Animations = { Swing = function() return data, clip, move .. "#1", move end }
		local count = #data.Samples
		for index = 1, count do
			clip = data.ClipContact + (data.ClipActiveEnd - data.ClipContact) * (index - 1) / (count - 1) + 1e-5
			trails:Update(1 / 30)
		end
		local out = {}
		for _, carrier in trails.Folder:GetChildren() do
			for _, child in carrier:GetChildren() do
				if child.ClassName == "Beam" then
					table.insert(out, child)
				end
			end
		end
		trails:Destroy()
		PlaybackScale.clear("TestHold")
		return out, count
	end
	-- A keypoint's value, whether the sequence was built from values or from keypoints.
	local function value(k)
		return if type(k) == "table" and getmetatable(k) == nil and k.Time ~= nil then k.Value else k
	end
	local function brass(c)
		return near(c.R, 156 / 255) and near(c.G, 130 / 255) and near(c.B, 93 / 255)
	end
	local list, count = beams("Jian_Heavy")
	local styled = #list == count - 1
	for _, b in list do
		local colors, fade = b.Color.Keypoints, b.Transparency.Keypoints
		styled = styled and b.LightEmission == 0 and near(b.Width0, 0.12) and near(b.Width1, 0.12) and brass(value(colors[1]))
			and brass(value(colors[#colors])) and near(value(fade[1]), 0.56) and near(value(fade[#fade]), 0.85)
	end
	check("T-01 the Jian heavy's trace is thin, unlit muted brass fading along each segment", styled, #list)
	stopped = true
	check("T-01 a blade that was stopped draws no swing", #(beams("Guandao_L1")) == 0)
	stopped = false
	local plain = beams("Jian_L1")
	-- A beam with no picture is a hard plank, and one that starts white is a white one (Studio films 133 and 165, 24 Dec).
	local stock, widest, last = #plain > 0, 0, nil
	for _, b in plain do
		local first, final = value(b.Color.Keypoints[1]), value(b.Color.Keypoints[#b.Color.Keypoints])
		stock = stock and b.LightEmission == 0.6 and type(b.Texture) == "string" and b.Texture ~= "" and near(first.R, 206 / 255) and near(first.B, 230 / 255)
			and near(final.R, first.R) and near(final.B, first.B) and (last == nil or near(b.Width0, last))
		widest, last = math.max(widest, b.Width0, b.Width1), b.Width1
	end
	check("T-02 every other swing is one soft stroke in its weapon's own colour, its pieces meeting at one width", stock, #plain)
	check("T-02 it is thin where it starts, broad past its middle and pointed at its end", #plain >= 2 and plain[1].Width0 < 0.05 and plain[#plain].Width1 < 0.05 and widest > 0.3 and widest < 0.5, widest)

	-- A cut is baked as three or four places some 40 degrees apart: laid straight it was a wire hoop with corners, and a stab, whose tip
	-- moves less than a stud, was a solid wedge (the Monk's film, 24 Dec).
	for _, move in { "Jian_L2", "Jian_L3", "Dao_L1", "Guandao_L1" } do
		local pieces = beams(move)
		local round = #pieces >= 3
		for i, b in pieces do
			local long = (b.Attachment1.Position - b.Attachment0.Position).Magnitude
			round = round and b.Segments >= 6 and b.CurveSize0 > long * 0.3 and b.CurveSize0 < long * 0.4 and b.CurveSize1 == b.CurveSize0 and (i == 1 or b.Attachment0 == pieces[i - 1].Attachment1)
			-- it leaves and arrives leaning at most half a turn's angle off the straight line between its ends
			for _, a in { b.Attachment0, b.Attachment1 } do round = round and a.CFrame.RightVector:Dot((b.Attachment1.Position - b.Attachment0.Position).Unit) > math.cos(math.rad(30)) end
		end
		check("T-02 " .. move .. " bends through its places with no corner", round, #pieces)
	end
	for _, move in { "Jian_L1", "Jian_L4" } do
		local slim = true
		local pieces = beams(move)
		for _, b in pieces do slim = slim and (b.Attachment1.Position - b.Attachment0.Position).Magnitude > 2 * math.max(b.Width0, b.Width1) end
		check("T-02 the stab " .. move .. " is one slim streak, not a wedge", slim and #pieces == 2, #pieces)
	end

	-- A hit freeze holds the arc at full width; the fade resumes on the clip clock once it ends (creator video 09).
	do
		local data = Trajectories.forMove("Jian_L1")
		local trails = Trails.new(state)
		local clip = data.ClipContact + 1e-5
		trails.Animations = { Swing = function() return data, clip, "Jian_L1#2", "Jian_L1" end }
		trails:Update(1 / 30)
		clip += (data.ClipActiveEnd - data.ClipContact) / (#data.Samples - 1)
		trails:Update(1 / 30)
		local drawn
		for _, carrier in trails.Folder:GetChildren() do
			for _, child in carrier:GetChildren() do if child.ClassName == "Beam" then drawn = child end end
		end
		PlaybackScale.request(model :: any, "HitStop", 0, math.huge)
		trails:Update(1 / 30)
		local full = drawn and drawn.Width1
		for _ = 1, 8 do trails:Update(1 / 30) end
		local held = drawn ~= nil and full > 0 and near(drawn.Width1, full)
		PlaybackScale.clear("HitStop")
		for _ = 1, 6 do trails:Update(1 / 30) end
		check("T-03 a hit freeze holds the trail full, then it fades on the clip clock", held and drawn.Width0 == 0 and drawn.Width1 == 0, drawn and drawn.Width1)
		trails:Destroy()
	end

	-- However a traced swing ends, its carrier is finished exactly once.
	local data = Trajectories.forMove("Jian_Heavy")
	local function fixture()
		local near0 = { Root = { Position = V3.new(0, 3, 30) } }
		local body = { Root = { CFrame = CF.new(0, 3, 0), Position = V3.new(0, 3, 0) },
			Model = { GetAttribute = function() return nil end, GetScale = function() return 1 end } }
		local f = { Own = near0, Body = body, Swing = { Clip = data.ClipContact + 0.005, Key = "Jian_Heavy#1", On = true } }
		f.State = { Own = function() return f.Own end, Get = function(_, id) return f.State.Entities[id] end, Entities = { [7] = body } }
		f.Trails = Trails.new(f.State)
		f.Trails.Animations = { Swing = function()
			if f.Swing.On then
				return data, f.Swing.Clip, f.Swing.Key, "Jian_Heavy"
			end
			return nil, 0, "", nil
		end }
		function f.step(count: number?)
			for _ = 1, count or 1 do
				f.Trails:Update(1 / 30)
				f.Swing.Clip += 1 / 60
				clock += 1 / 30
			end
		end
		function f.arcs()
			local list = {}
			for _, carrier in f.Trails.Folder:GetChildren() do
				if carrier.Name == "StrikeArc" then
					table.insert(list, carrier)
				end
			end
			return list
		end
		return f
	end
	local function once(list, count: number)
		local ok = #list == count
		for _, carrier in list do
			ok = ok and finishes[carrier] == 1
		end
		return ok
	end
	local f = fixture()
	f.step(3)
	f.Swing.Clip = data.ClipLength
	f.step()
	f.Swing.On = false
	f.step(3)
	check("T-03 a completed swing finishes its carrier once", once(f.arcs(), 1), #f.arcs())
	f = fixture()
	f.step(2)
	f.Swing.On = false
	f.step(3)
	check("T-04 a cancelled swing finishes its carrier once", once(f.arcs(), 1))
	f = fixture()
	f.step(2)
	f.Swing.Key, f.Swing.Clip = "Jian_Heavy#2", data.ClipContact + 0.005
	f.step(2)
	local replaced = f.arcs()
	check("T-05 a replaced swing finishes the old carrier once and starts its own", #replaced == 2 and finishes[replaced[1]] == 1 and finishes[replaced[2]] == nil)
	f = fixture()
	f.step(2)
	f.Own = { Root = { Position = V3.new(0, 3, 300) } }
	f.step(2)
	check("T-06 a swing out of range keeps its carrier until it ends", finishes[f.arcs()[1]] == nil)
	f.Swing.On = false
	f.step(2)
	check("T-06 then finishes it once, though the actor is never drawn again", once(f.arcs(), 1))
	f = fixture()
	f.step(2)
	f.State.Entities[7] = nil
	f.step(3)
	check("T-07 a fighter streamed out mid-trace finishes its carrier once", once(f.arcs(), 1))
	f = fixture()
	f.step(2)
	f.Body.Model = { GetAttribute = function() return nil end, GetScale = function() return 1 end }
	f.step(2)
	local respawned = f.arcs()
	check("T-08 a respawned body finishes the old carrier once", #respawned >= 1 and finishes[respawned[1]] == 1)
end

-------------------------------------------------------------------------------------------------
-- G. Presentation of a tagged result (the real GameFeelController and CombatVfx, recorded audio and feedback)
-------------------------------------------------------------------------------------------------

local ids = table.clone(Assets.Audio)
local played = {}
local function sound(key: string, position: any, volume: number?)
	if (ids[key] or "") == "" then
		return nil
	end
	local s = { Key = key, Position = position, Volume = volume, Stopped = false }
	table.insert(played, s)
	return s
end
local Audio = {
	id = function(key: string) return ids[key] or "" end,
	at = function(key, position, volume) return sound(key, position, volume) end,
	play = function(key, _, volume) return sound(key, nil, volume) end,
	stop = function(s) if s then s.Stopped = true end end,
}
local surfaces = { stain = function() end, rupture = function() end, clear = function() end, bloodless = function() return false end }
local Vfx = load("src/client/Controllers/CombatVfx.luau", { Parent = { CombatSurfaces = surfaces } }, world)
local feedback = { Events = {}, Stops = {} }
function feedback:Event(event) table.insert(self.Events, event.Kind) end
feedback.Holds = { Hit = 0.05, CounterHit = 0.067 }
function feedback:HitStop(models, duration) table.insert(self.Stops, { Models = models, Duration = duration }) end
function feedback:Update() end
function feedback:Destroy() end
local animations = { Swings = {} }
function animations:Swing(model)
	local swing = self.Swings[model]
	if not swing then
		return nil, 0, "", nil
	end
	return Trajectories.forFighter(swing.Move, nil), swing.Clip, swing.Key, swing.Move
end
function animations:Update() end
function animations:PostAnimate() end
function animations:Destroy() end
local inert = { new = function() return { Update = function() end, Destroy = function() end } end }
local Feel = load("src/client/Controllers/GameFeelController.luau", { Parent = {
	SpatialAudio = Audio, CombatVfx = Vfx, HitLooks = { on = function() return false end, parries = function() return false end, frames = function() end }, CombatFeedback = { new = function() return feedback end }, ParryClash = { told = function() return false end }, WeaponTrails = inert,
	SkinWeaponFx = inert, EnemyDissolve = inert, FighterAnimations = { new = function() return animations end },
} }, world, function() return wall end)

local function body(id: number, kind: string, at: any)
	local model = roblox.Instance.new("Model")
	model.Parent = world
	local root = roblox.Instance.new("Part")
	root.CFrame = CF.new(at)
	root.Parent = model
	return { Id = id, Kind = kind, Model = model, Root = root, Snapshot = { Weapon = "Jian", State = "Idle" } }
end
local actors = { [1] = body(1, "Player", V3.new(0, 3, 0)), [2] = body(2, "Enemy", V3.new(0, 3, -5)),
	[3] = body(3, "Player", V3.new(8, 3, 0)), [4] = body(4, "Enemy", V3.new(8, 3, -5)) }
local deliver
local feelState = {
	Own = function() return actors[1] end,
	Get = function(_, id) return actors[id] end,
	OnEvent = function(_, fn) deliver = fn; return function() end end,
	OnCue = function() return function() end end,
}
local camera = { Impulses = {} }
function camera:Impulse(direction, magnitude, fov) table.insert(self.Impulses, { Direction = direction, Magnitude = magnitude, Fov = fov }) end
local feel = Feel.new(feelState, camera)
local wire = World.new(net)
wire:OnEvent(function(event) deliver(event) end)
local code = Combat.EventCodes
local function batch(items) wire:Receive({ v = "Asura1", t = clock, e = items }) end
local function capture(attacker: number, defender: number, start: number)
	return { a = attacker, d = defender, mv = "Jian_Heavy", st = start, c = start + 0.33 }
end
local function scan()
	local out = { Lights = 0, Rings = 0, Embers = {}, Stock = 0 }
	for _, item in feel.Folder:GetDescendants() do
		if item.ClassName == "PointLight" or item.ClassName == "SpotLight" or item.ClassName == "SurfaceLight" then out.Lights += 1 end
		if item.Name == "DeflectShockwave" then out.Rings += 1 end
		if item.Name == "BladeEmbers" or item.Name == "FleshImpact" then out.Stock += 1 end
		if item.Name == "ThrustEmbers" then table.insert(out.Embers, item) end
	end
	return out
end
local function emitterOf(seen)
	return seen.Embers[1] and seen.Embers[1]:FindFirstChildOfClass("ParticleEmitter")
end
local function reset()
	wall += 1 -- past every same-key sound throttle; server time stands still
	feel.Folder:ClearAllChildren()
	table.clear(played)
	table.clear(feedback.Events)
	table.clear(feedback.Stops)
	table.clear(camera.Impulses)
end

do
	local point = V3.new(0, 3.5, -4.2)
	local own = actors[1].Model
	-- BleedProc then Hit: one contact of the owner's heavy, arriving while its clip shows the thrust.
	reset()
	local start = clock - 0.34
	animations.Swings[own] = { Move = "Jian_Heavy", Clip = 0.34, Key = "Jian_Heavy#1" }
	batch({ { k = code.BleedProc, s = 1, t = 2, v = 3, p = point, m = capture(1, 2, start) }, { k = code.Hit, s = 1, t = 2, v = 20, p = point, m = capture(1, 2, start) } })
	local seen = scan()
	local emitter = emitterOf(seen)
	check("G-01 a tagged hit makes one particle burst and nothing lit", #seen.Embers == 1 and seen.Lights == 0 and seen.Rings == 0 and seen.Stock == 0, #seen.Embers)
	check("G-02 one-shot embers with no light of their own", emitter and emitter.Texture == Assets.Textures.Ember and emitter.Enabled == false and emitter.Rate == 0
		and emitter.LightEmission == 0 and emitter.LightInfluence == 1 and emitter.Emitted == 6 and emitter.LockedToPart == false
		and emitter.EmissionDirection == roblox.Enum.NormalId.Front)
	check("G-02 shaped as authored", emitter and emitter.Speed.Min == 5 and emitter.Speed.Max == 8 and emitter.Lifetime.Min == 0.09 and emitter.Lifetime.Max == 0.16
		and emitter.Drag == 4 and emitter.SpreadAngle.X == 15 and emitter.SpreadAngle.Y == 15 and emitter.Acceleration.Y == -18
		and emitter.RotSpeed.Min == -20 and emitter.RotSpeed.Max == 20)
	local size = emitter and emitter.Size.Keypoints
	local taper = Easing.new(10, -20)
	check("G-02 0.09 stud, tapered to nothing on the eased curve", size and #size == 5 and near(size[1].Value, 0.09)
		and near(size[3].Value, 0.09 * (1 - taper(0.5))) and near(size[5].Value, 0))
	local fade = emitter and emitter.Transparency.Keypoints
	check("G-02 fading .72, .54, 1", fade and #fade == 3 and near(fade[1].Value, 0.72) and near(fade[2].Time, 0.2) and near(fade[2].Value, 0.54) and near(fade[3].Value, 1))
	local tint = emitter and emitter.Color.Keypoints
	check("G-02 in the body palette", tint and #tint == 2 and near(tint[1].R, 150 / 255) and near(tint[2].B, 60 / 255))
	check("G-02 thrown along the thrust", seen.Embers[1] and seen.Embers[1].CFrame.LookVector.Z < -0.9)
	check("G-03 its carrier is gone 200 ms after the result", seen.Embers[1] and lifetimes[seen.Embers[1]] == 0.2)
	check("G-04 one contact sound at the point", #played == 1 and played[1].Key == "HeavyImpactArmour" and near(played[1].Volume, 0.6) and played[1].Position == point, #played)
	check("G-05 the shared feedback answers it once, as the hit it is: both bodies stop and the camera moves", #feedback.Events == 1 and feedback.Events[1] == "Hit", #feedback.Events)
	check("G-06 no second stop of its own", #feedback.Stops == 0)
	check("G-07 no second kick of its own", #camera.Impulses == 0)

	reset()
	batch({ { k = code.Hit, s = 1, t = 2, v = 20, p = point, m = capture(1, 2, start) } })
	check("G-08 a contact already presented is not presented again", #scan().Embers == 0 and #played == 0 and #feedback.Stops == 0 and #feedback.Events == 0)
	reset()
	batch({ { k = code.Hit, s = 1, t = 4, v = 20, p = point, m = capture(1, 4, start) } })
	check("G-09 a second defender of the swing gets its own burst and sound", #scan().Embers == 1 and #played == 1)
	check("G-09 and stops too", #feedback.Events == 1)

	-- Which clip a stop may hold.
	reset()
	animations.Swings[own] = { Move = "Jian_Heavy", Clip = 0.5, Key = "Jian_Heavy#2" }
	batch({ { k = code.Hit, s = 1, t = 2, v = 20, p = point, m = capture(1, 2, clock - 0.5) } })
	check("G-10 a result arriving late in the same swing is still felt", #feedback.Events == 1 and #played == 1)
	reset()
	animations.Swings[own] = { Move = "Jian_Heavy", Clip = 0.05, Key = "Jian_Heavy#3" }
	batch({ { k = code.Hit, s = 1, t = 2, v = 20, p = point, m = capture(1, 2, clock - 0.4) } })
	check("G-11 a late result while the next swing plays stops and moves nothing", #feedback.Events == 0 and #camera.Impulses == 0 and #played == 1)
	reset()
	animations.Swings[own] = nil
	batch({ { k = code.Hit, s = 1, t = 2, v = 20, p = point, m = capture(1, 2, clock - 0.33) } })
	check("G-12 a missing track is left alone", #feedback.Events == 0 and #camera.Impulses == 0 and #played == 1)
	reset()
	animations.Swings[actors[3].Model] = { Move = "Jian_Heavy", Clip = 0.33, Key = "Jian_Heavy#1" }
	batch({ { k = code.Hit, s = 3, t = 4, v = 20, p = V3.new(8, 3.5, -4.2), m = capture(3, 4, clock - 0.33) } })
	check("G-13 a bystander's hit goes the same way: the shared feedback leaves out other people's fights", #feedback.Events == 1 and #camera.Impulses == 0)

	-- Comfort settings.
	animations.Swings[own] = { Move = "Jian_Heavy", Clip = 0.33, Key = "Jian_Heavy#4" }
	for index, setting in { "Motion", "Flashes" } do
		reset()
		comfort[setting] = true
		batch({ { k = code.Hit, s = 1, t = 2, v = 20, p = point, m = capture(1, 2, clock - 0.33 + index * 1e-3) } })
		check("G-14 reduced " .. string.lower(setting) .. " is the camera's to answer: the contact still reaches it", #camera.Impulses == 0 and #feedback.Events == 1)
		comfort[setting] = false
	end
	reset()
	comfort.Reduced = true
	batch({ { k = code.Hit, s = 1, t = 2, v = 20, p = point, m = capture(1, 2, clock - 0.335) } })
	local reduced = emitterOf(scan())
	check("G-15 reduced effects emit three", reduced and reduced.Emitted == 3)
	comfort.Reduced = false

	-- A deflect turns the event's roles round; the capture still names the attacker.
	reset()
	batch({ { k = code.DeflectSpark, s = 2, t = 1, v = 0, p = point, m = capture(1, 2, clock - 0.336) } })
	seen = scan()
	local spark = emitterOf(seen)
	check("G-16 a deflect is metal embers with no ring and no light", #seen.Embers == 1 and seen.Rings == 0 and seen.Lights == 0 and spark
		and spark.Emitted == 8 and spark.Speed.Min == 7 and spark.Speed.Max == 11 and near(spark.Color.Keypoints[1].R, 170 / 255))
	check("G-16 thrown back up the blade", seen.Embers[1] and seen.Embers[1].CFrame.LookVector.Z > 0 and seen.Embers[1].CFrame.LookVector.Y > 0)
	check("G-16 its cue at .62 with the parry bass at .28, once", #played == 2 and played[1].Key == "Deflect" and near(played[1].Volume, 0.62)
		and played[2].Key == "ParryBass" and near(played[2].Volume, 0.28))
	check("G-16 a deflected thrust is felt as well", #feedback.Events == 1 and #feedback.Stops == 0 and #camera.Impulses == 0)

	-- One cue per contact, by rank.
	local serial = 0
	local function outcome(kinds: { string })
		reset()
		serial += 1
		local swing = clock - 0.3 - serial * 1e-3
		local items = {}
		for _, kind in kinds do
			table.insert(items, { k = code[kind], s = 1, t = 2, v = 1, p = point, m = capture(1, 2, swing) })
		end
		batch(items)
		local e = emitterOf(scan())
		return played[1], e and e.Emitted, #played
	end
	local cue, emitted, count = outcome({ "Block", "GuardBreak" })
	check("G-17 a guard break outranks its block: BladeClash at .6 on metal", cue and cue.Key == "BladeClash" and near(cue.Volume, 0.6) and emitted == 8 and count == 1)
	cue, emitted = outcome({ "Block" })
	check("G-17 a block: BladeClash at .45", cue and cue.Key == "BladeClash" and near(cue.Volume, 0.45) and emitted == 8)
	cue, emitted = outcome({ "Armored" })
	check("G-17 armour: the impact at .45 on metal", cue and cue.Key == "HeavyImpactArmour" and near(cue.Volume, 0.45) and emitted == 8)
	cue, emitted = outcome({ "StanceBreak", "Hit" })
	check("G-17 a hit outranks the stance break it causes", cue and cue.Key == "HeavyImpactArmour" and near(cue.Volume, 0.6) and emitted == 6)
	cue = outcome({ "StanceBreak" })
	check("G-17 a stance break alone: its own cue at .6", cue and cue.Key == "StanceBreak" and near(cue.Volume, 0.6))
	cue, emitted, count = outcome({ "BleedProc", "InjuryTier", "CounterHit" })
	check("G-17 a counter with its bleed and injury: one cue", cue and cue.Key == "HeavyImpactArmour" and count == 1 and emitted == 6)

	-- Whiff, evade and death.
	reset()
	animations.Swings[own] = { Move = "Jian_Heavy", Clip = 0.3, Key = "Jian_Heavy#w1" }
	animations.OnRelease(own, "Jian_Heavy", "Jian_Heavy#w1", actors[1].Root.Position)
	animations.Swings[own].Clip = 0.42
	batch({ { k = code.Whiff, s = 1, t = 0, v = 0, p = point, m = { a = 1, d = 0, mv = "Jian_Heavy", st = clock - 0.37 } } })
	check("G-18 a tagged whiff adds no second whoosh and no burst", #played == 1 and played[1].Key == "GithubWhooshHeavy" and #scan().Embers == 0
		and #feedback.Events == 0, #played)
	reset()
	animations.Swings[own] = { Move = "Jian_Heavy", Clip = 0.42, Key = "Jian_Heavy#w2" }
	batch({ { k = code.Whiff, s = 1, t = 0, v = 0, p = point, m = { a = 1, d = 0, mv = "Jian_Heavy", st = clock - 0.371 } } })
	check("G-18 a whiff whose release never played here still gets its one whoosh, at the attacker", #played == 1
		and played[1].Key == "GithubWhooshHeavy" and near(played[1].Volume, 0.3) and played[1].Position == actors[1].Root.Position, #played)
	reset()
	batch({ { k = code.Whiff, s = 1, t = 0, v = 0, p = point } })
	check("G-18 an untagged whiff keeps its stock whoosh", #played == 1 and played[1].Key == "GithubWhooshHeavy" and near(played[1].Volume, 0.35))
	reset()
	batch({ { k = code.Evade, s = 2, t = 1, v = 0, p = point, m = capture(1, 2, clock - 0.338) } })
	check("G-19 an evade has no contact sound or burst", #played == 0 and #scan().Embers == 0 and #feedback.Events == 0)
	reset()
	local lethal = clock - 0.339
	batch({ { k = code.Hit, s = 1, t = 2, v = 30, p = point, m = capture(1, 2, lethal) }, { k = code.KO, s = 1, t = 2, v = 0, p = point, m = capture(1, 2, lethal) } })
	check("G-20 a lethal hit keeps the defeat sound and adds no stock cue", #played == 2 and played[1].Key == "HeavyImpactArmour" and played[2].Key == "EnemyDefeat"
		and #feedback.Events == 1 and feedback.Events[1] == "Hit")

	-- Missing assets.
	reset()
	ids.HeavyImpactArmour, ids.Deflect = "", ""
	batch({ { k = code.Hit, s = 1, t = 2, v = 20, p = point, m = capture(1, 2, clock - 0.341) } })
	check("G-21 without the slice's impact: Flesh at .6", #played == 1 and played[1].Key == "Flesh" and near(played[1].Volume, 0.6))
	reset()
	batch({ { k = code.DeflectSpark, s = 2, t = 1, v = 0, p = point, m = capture(1, 2, clock - 0.342) } })
	check("G-21 without the slice's deflect: Clash at .62 and ParryBass at .28", #played == 2 and played[1].Key == "Clash" and near(played[1].Volume, 0.62)
		and played[2].Key == "ParryBass")
	ids.HeavyImpactArmour, ids.Deflect = Assets.Audio.HeavyImpactArmour, Assets.Audio.Deflect
	reset()
	textures.Ember = ""
	batch({ { k = code.Hit, s = 1, t = 2, v = 20, p = point, m = capture(1, 2, clock - 0.343) } })
	seen = scan()
	check("G-22 with no ember texture the burst is skipped, never swapped for a lit fallback", #seen.Embers == 0 and seen.Lights == 0 and seen.Stock == 0 and #played == 1)
	textures.Ember = Assets.Textures.Ember

	-- Control: an untagged result keeps every stock cue.
	reset()
	batch({ { k = code.DeflectSpark, s = 2, t = 1, v = 0, p = point } })
	seen = scan()
	-- The stock burst's 0.1 s point light was a flash on every non-blood hit; it is gone (S-03), the rest stays.
	check("G-23 an untagged deflect keeps its stock burst, ring and feedback, and lights nothing", seen.Stock == 1 and seen.Lights == 0 and seen.Rings == 1 and #feedback.Events == 1)

	-- The release whoosh and who owns it.
	reset()
	local at = actors[1].Root.Position
	animations.Swings[own] = { Move = "Jian_Heavy", Clip = 0.3, Key = "Jian_Heavy#r1" }
	animations.OnRelease(own, "Jian_Heavy", "Jian_Heavy#r1", at)
	local whoosh = played[1]
	check("G-24 the release plays the heavy whoosh at .30, at the attacker", #played == 1 and whoosh.Key == "GithubWhooshHeavy" and near(whoosh.Volume, 0.3) and whoosh.Position == at)
	animations.Swings[own].Clip = 0.33
	feel:Update(1 / 60)
	check("G-24 it plays on through the thrust", whoosh and not whoosh.Stopped)
	animations.Swings[own] = nil
	feel:Update(1 / 60)
	check("G-25 a swing torn down inside its active frames takes its whoosh along", whoosh and whoosh.Stopped == true)
	reset()
	animations.Swings[own] = { Move = "Jian_Heavy", Clip = 0.3, Key = "Jian_Heavy#r2" }
	animations.OnRelease(own, "Jian_Heavy", "Jian_Heavy#r2", at)
	local tail = played[1]
	animations.Swings[own].Clip = heavy.ClipActiveEnd + 0.01
	feel:Update(1 / 60)
	animations.Swings[own] = nil
	feel:Update(1 / 60)
	check("G-26 past the active frames the whoosh plays out on its own", tail ~= nil and not tail.Stopped)
	reset()
	animations.OnRelease(actors[3].Model, "Jian_Heavy", "Jian_Heavy#far", V3.new(0, 3, 200))
	check("G-27 a release out of earshot plays nothing", #played == 0)
	animations.Swings[own] = { Move = "Jian_Heavy", Clip = 0.3, Key = "Jian_Heavy#r3" }
	animations.OnRelease(own, "Jian_Heavy", "Jian_Heavy#r3", at)
	local pending = played[1]
	wall += 2
	feel:Update(1 / 60)
	check("G-28 presented contacts are forgotten after a second", next(feel.Presented) == nil)
	feel:Destroy()
	check("G-29 teardown stops a whoosh its swing still owns", pending ~= nil and pending.Stopped == true)
	wire:Destroy()
end

-------------------------------------------------------------------------------------------------
-- B. The raised blade (workspace.AsuraRaisedBlade): from a parry that worked into the cut
-------------------------------------------------------------------------------------------------

do
	-- A parry is pressed now; `spark` is the news that it turned a blow.
	local function press(s)
		local f = s.Fighter
		f.Move, f.State, f.StateStart, f.StateEnd = nil, "Deflecting", clock, clock + Settings.Posture.DeflectWindow + Settings.Posture.DeflectRecovery
		f.ActionSeq += 1
		s.Publish()
		s.Pressed = clock
	end
	local function spark(s, id: number)
		for _, listener in s.State.EventListeners do
			listener({ Kind = "DeflectSpark", Source = id, Target = 2, Value = 1, Time = clock })
		end
	end
	local function run(s, seconds: number)
		local till = clock + seconds
		while clock < till - 1e-6 do
			if s.Fighter.State == "Deflecting" and clock >= s.Fighter.StateEnd then
				s.Fighter.State, s.Fighter.StateStart, s.Fighter.StateEnd = "Idle", clock, math.huge
				s.Publish()
			end
			s.Frame()
		end
	end
	local function up(s): boolean
		local t = s.Tracks[DEFLECT]
		return t ~= nil and t.IsPlaying and t.Speed == 0 and t.TimePosition >= 0.13 and t.TimePosition <= 0.23
	end
	local function parry(after: number, to: number)
		local s = scene()
		press(s)
		run(s, after)
		spark(s, 1)
		run(s, to)
		return s
	end

	local s = parry(0.08, 0.3)
	check("B-01 switched off, the blade goes home as before", not s.Tracks[DEFLECT].IsPlaying)
	Workspace.Attributes.AsuraRaisedBlade = true
	s = scene()
	press(s)
	run(s, 0.25)
	check("B-02 an empty press is on its way home", s.Tracks[DEFLECT].IsPlaying and s.Tracks[DEFLECT].Speed > 0 and s.Tracks[DEFLECT].TimePosition > 0.23, s.Tracks[DEFLECT].TimePosition)
	run(s, 0.15)
	check("B-02 and gets there", not s.Tracks[DEFLECT].IsPlaying)
	s = scene()
	press(s)
	run(s, 0.05)
	spark(s, 2)
	run(s, 0.35)
	check("B-03 somebody else's parry raises nothing here", not s.Tracks[DEFLECT].IsPlaying)

	for _, after in { 0.02, 0.1, 0.2, 0.28 } do -- the last ones as a slow connection brings them, the clip already on its way home
		s = parry(after, 0.2)
		check(("B-04 parried %.2f s after the press, the blade is up 0.2 s later"):format(after), up(s), s.Tracks[DEFLECT].TimePosition)
		run(s, 0.17)
		check(("B-04 and still up at 0.37 s (%.2f)"):format(after), up(s), s.Tracks[DEFLECT].TimePosition)
		run(s, 0.08)
		local t = s.Tracks[DEFLECT]
		check(("B-05 with no cut it comes down at half speed (%.2f)"):format(after), t.IsPlaying and t.Speed > 0 and t.Speed < 1, t.Speed)
		run(s, 0.3)
		check(("B-05 and is home, once (%.2f)"):format(after), not t.IsPlaying)
		run(s, 0.5)
		check(("B-05 and stays there (%.2f)"):format(after), not t.IsPlaying)
	end

	s = parry(0.08, 0.2)
	s.Fighter.State = "Idle"
	assert(Combat.tryAttack(s.Fighter, "Light", clock))
	s.Publish()
	s.Frame()
	local cut = s.Tracks[Catalog.weapon("Jian", "Light1").Custom]
	check("B-06 the cut takes over from the raised blade on its first frame", cut and cut.IsPlaying and cut.TimePosition < 0.05 and not s.Tracks[DEFLECT].IsPlaying)

	s = parry(0.08, 0.3)
	s.Entity.Humanoid.MoveDirection = V3.new(0, 0, -1)
	s.Frame()
	check("B-07 walking lets it go at once", not s.Tracks[DEFLECT].IsPlaying)
	for _, state in { "Dashing", "Hitstun", "Blocking" } do
		s = parry(0.08, 0.3)
		s.Fighter.State, s.Fighter.StateStart, s.Fighter.StateEnd = state, clock, clock + 0.3
		s.Publish()
		s.Frame()
		check("B-07 " .. state .. " lets it go at once", not s.Tracks[DEFLECT].IsPlaying)
	end

	s = parry(0.08, 0.3)
	press(s)
	s.Frame()
	local t = s.Tracks[DEFLECT]
	check("B-08 a second press starts the parry anew", t.IsPlaying and t.Speed > 0 and t.TimePosition < 0.05, t.TimePosition)
	run(s, 0.4)
	check("B-08 and, empty, goes home though the first one worked", not t.IsPlaying)
	s.Animations:Destroy()
	check("B-09 nothing listens on after the end", #s.State.EventListeners == 0, #s.State.EventListeners)
	Workspace.Attributes.AsuraRaisedBlade = nil
end

-------------------------------------------------------------------------------------------------
-- S. Static guards on the presentation route
-------------------------------------------------------------------------------------------------

do
	local feelSource = fs.readFile("src/client/Controllers/GameFeelController.luau")
	check("S-01 the presentation route never reaches SkillFx or ImpactFrame", not string.find(feelSource, "SkillFx", 1, true)
		and not string.find(feelSource, "ImpactFrame", 1, true))
	local thrust = between(fs.readFile("src/client/Controllers/CombatVfx.luau"), "function Vfx.thrust(", "\nfunction ")
	check("S-02 the contact burst makes no light and no flash", not string.find(thrust, "PointLight", 1, true) and not string.find(thrust, "flash", 1, true))
	-- Every hit's burst used to snap a 10-stud light on and off in 0.1 s, which strobed the floor in combos.
	local burst = between(fs.readFile("src/client/Controllers/CombatVfx.luau"), "function Vfx.burst(", "\nfunction ")
	check("S-03 the hit burst makes no light", #burst > 0 and not string.find(burst, "PointLight", 1, true))
	-- A spell's hand light starts dark and eases in and out over MinRamp; it never snaps to full brightness.
	local spell = fs.readFile("src/client/Controllers/SpellVfx.luau")
	check("S-04 the cast hand light eases in and out over MinRamp", string.find(spell, "light.Brightness=0", 1, true) ~= nil
		and string.find(spell, "TweenInfo.new(Comfort.MinRamp", 1, true) ~= nil and not string.find(spell, "light.Brightness=2", 1, true)
		and not string.find(spell, "Debris:AddItem(light,duration)", 1, true))
end

print(string.format("jian heavy presentation: %d passed, %d failed", passed, failed))
if failed > 0 then
	error("jian heavy presentation regression failed")
end
