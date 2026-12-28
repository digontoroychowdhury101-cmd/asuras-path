--!nonstrict
-- The new hit looks stay behind AsuraNewHitLooks: unset, every hit, parry, spell and rage draws today's shapes; set, each
-- goes to HitLooks once and draws none of them. Looks themselves are seen in tools/qa/vfx_preview/hits.luau.
local fs, luau = require("@lune/fs"), require("@lune/luau")
local V3 = require("@lune/roblox").Vector3
local C3 = require("@lune/roblox").Color3
local passed, failed = 0, 0
local function check(name, ok, why) if ok then passed += 1 else failed += 1; print("  FAIL " .. name .. (if why then ": " .. why else "")) end end
local on, old, new, ash = false, 0, {}, false
local source = string.gsub(fs.readFile("src/client/Controllers/HitLooks.luau"), "\r\n", "\n")
local hits, switches = { on = function() return on end }, {}
for _, rule in { "parries", "strikes" } do -- whose parry has the new fire, whose blow lights a body: the game's own rules
	local from = assert(string.find(source, `function Hits.{rule}(`, 1, true))
	local text = "local Hits = ...\n" .. string.sub(source, from, assert(string.find(source, "\nend\n", from, true)) + 4)
	luau.load(text, { debugName = rule, environment = { Workspace = { GetAttribute = function(_, name) return switches[name] end }, Ground = { named = function(_, who, form) return who == "GrandmasterShen" and form ~= 2 end } } })(hits)
end
for _, name in { "hit", "parry", "surge", "ground", "vanish", "deathblow" } do hits[name] = function(...) table.insert(new, { name, ... }) end end
local geometry = setmetatable({}, { __index = function() return function() old += 1 end end })
local function load(name)
	local parent = { SanguineGeometry = geometry, HitLooks = hits, BladeSmear = { on = function() return false end, clash = function() end, way = function() return nil end }, CombatSurfaces = { bloodless = function() return ash end } }
	return luau.load(fs.readFile("src/client/Controllers/" .. name .. ".luau"), { debugName = name, environment = { script = { Parent = parent },
		require = function(m) return m end, Vector3 = V3, Color3 = C3, CFrame = require("@lune/roblox").CFrame } })()
end
local combat, magic = load("SanguineCombat"), load("SanguineMagic")
local ctx = {}
function ctx:Group() return {} end
function ctx:Emit() old += 1 end
local at, way = V3.new(0, 3, 0), V3.new(0, 0, -1)
local calls = {
	hit = function() combat.hit(ctx, at, true, false, way) end,
	block = function() combat.hit(ctx, at, false, true, way) end,
	parry = function() combat.parry(ctx, at, way) end,
	rage = function() magic.phase(ctx, at, 9) end,
	death = function() magic.death(ctx, at) end,
	foeground = function() magic.impact(ctx, at, 9) end,
	cast = function() magic.spell(ctx, at, nil, "CrimsonFlame", false) end,
	thrownback = function() magic.spell(ctx, at, nil, nil, true, true) end,
}
local goes = { hit = "hit", block = "hit", parry = "parry", rage = "surge", death = "surge", thrownback = "parry" }
for name, call in calls do
	on, old, new = false, 0, {}
	call()
	check(name .. " draws today's look with the switch unset", old > 0 and #new == 0)
	on, old, new = true, 0, {}
	call()
	check(name .. " draws only the new look with it set", old == 0 and #new == (if goes[name] then 1 else 0) and (not goes[name] or new[1][1] == goes[name]))
end
do -- with every switch but AsuraBladesMeet unset, only Anselm's first form burns new
	local function foe(who: string, form: number?): any return { GetAttribute = function(_, name) return if name == "AsuraEncounter" then who elseif name == "AsuraBossPhase" then form else nil end } end
	local function burns(whose: any): boolean
		on, old, new = false, 0, {}
		combat.parry(ctx, at, way, whose)
		check("a parry draws one look, never both or none", (old > 0) ~= (#new == 1))
		return #new == 1
	end
	check("with every switch off no parry changes", not burns(foe("GrandmasterShen", 1)) and not burns(nil))
	switches.AsuraBladesMeet = true
	check("AsuraBladesMeet: his first form's parry has the new fire", burns(foe("GrandmasterShen", 1)) and burns(foe("GrandmasterShen")))
	check("and his second form, another boss and an ordinary foe keep today's", not burns(foe("GrandmasterShen", 2)) and not burns(foe("SovereignWu", 1)) and not burns(nil))
	switches.AsuraBladesMeet = nil
	local function lights(from: any, blocked: boolean?): boolean
		on, old, new = false, 0, {}
		combat.hit(ctx, at, false, blocked, way, nil, from)
		check("a blow draws one look, never both or none", (old > 0) ~= (#new == 1))
		return #new == 1
	end
	check("with every switch off no blow changes", not lights(foe("GrandmasterShen", 1)) and not lights(nil))
	switches.AsuraNewSwingLooks = "GrandmasterShen"
	check("AsuraNewSwingLooks naming him: his blows light a body in his first form, also when they are blocked", lights(foe("GrandmasterShen", 1)) and lights(foe("GrandmasterShen", 1), true))
	check("and not in his second, nor another's, nor a player's", not lights(foe("GrandmasterShen", 2)) and not lights(foe("SovereignWu", 1)) and not lights(foe(nil :: any)) and not lights(nil))
	switches.AsuraNewSwingLooks = true
	check("true for everybody leaves the hits to their own switch", not lights(foe("GrandmasterShen", 1)))
	switches.AsuraNewSwingLooks = nil
end
on, new = true, {}
combat.hit(ctx, at, false, true, way)
check("a block says it is one, and which way the blow came", new[1][6] == true and new[1][4] == way)
combat.hit(ctx, at, false, nil)
check("a hit with no direction still draws", new[2][4] ~= nil and new[2][6] == false)
on, old, new, ash = false, 0, {}, true
combat.deathblow(ctx, at, way)
check("without blood the finishing blow is light and dust, with no old spark under it", old == 0 and #new == 1 and new[1][1] == "deathblow")
ash = false
do -- a blow that lands is always shown: with every group taken the oldest blow gives way, and nothing else does
	local from = assert(string.find(source, "local function room", 1, true))
	local room = luau.load(string.sub(source, from, assert(string.find(source, "\nend\n", from, true)) + 4) .. "return room")()
	local full = { Groups = {}, Names = {} }
	function full:Group(name)
		local n = 0
		for _ in self.Groups do n += 1 end
		if n >= 4 then return nil end
		local group = { Name = name }
		self.Groups[group] = { Until = 100 + n }
		return group
	end
	function full:Drop(group) self.Groups[group] = nil end
	local parry = full:Group("ParryLook")
	local first = room(full)
	for _ = 1, 2 do room(full) end
	local fifth = room(full)
	check("with no room left a new blow takes the oldest one's place", fifth ~= nil and full.Groups[first] == nil and full.Groups[parry] ~= nil)
	for group in table.clone(full.Groups) do full:Drop(group) end
	for _ = 1, 4 do full:Group("ParryLook") end
	check("a blow never pushes out anything but a blow", room(full) == nil)
end
do -- impact frames: Hits.frames, read out of the shipped file and run on a clock
	local R = require("@lune/roblox")
	local clock, switch, calm, step, left, looks = 0, true, false, nil, 0, {}
	local yes = {} -- when a large flash was allowed; the real count is EffectsPreference's (test_photosensitivity)
	local camera = { CFrame = R.CFrame.lookAt(V3.new(0, 6, 12), V3.new(0, 3, 0)), FieldOfView = 70 }
	local function part(_, name, color, size, cframe) local p = R.Instance.new("Part"); p.Name, p.Color, p.Size, p.CFrame = name, color, size, cframe; p.Parent = left; return p end
	local env = { Hits = {}, rgb = C3.fromRGB, BONE = C3.fromRGB(255, 240, 216), GOLD = C3.new(1, 0.7, 0.3), EMBER = C3.new(0.8, 0.4, 0.1), ASH = C3.new(0.1, 0.1, 0.1), TEX = { Streak = "torn" },
		Vector2 = R.Vector2, Vector3 = V3, Color3 = C3, CFrame = R.CFrame, Instance = R.Instance, Enum = R.Enum, ColorSequence = R.ColorSequence,
		between = function(a, b) return (a + b) / 2 end, either = function() return 1 end,
		Workspace = { CurrentCamera = camera, GetAttribute = function(_, name) return if name == "AsuraImpactFrames" then switch else nil end },
		Comfort = { reducedFlashes = function() return calm end, mayFlash = function() table.insert(yes, clock); return #yes <= 3 end },
		RunService = { RenderStepped = { Connect = function(_, f) step = f; return { Disconnect = function() step = nil end } end } },
		alone = function() left = R.Instance.new("Folder"); return { Trove = { left }, Bag = { Folder = left } } end,
		Kit = { part = part, add = function(t, item) table.insert(t, item); return item end, clean = function(t) for _, item in t do if item == left then item:Destroy() else item:Disconnect() end end end },
		Fx = { arrived = function() return true end, strip = function(host) table.insert(looks, host); return { Beam = {} } end, lens = function() end } }
	local a = assert(string.find(source, "local PICTURES", 1, true))
	local _, b = string.find(source, "\nend\n", assert(string.find(source, "function Hits.frames", a, true)), true)
	local frames = luau.load(string.sub(source, a, b) .. "return Hits.frames", { environment = env })()
	local one, two = R.Instance.new("Model"), R.Instance.new("Model")
	-- how long each picture stood, in pictures drawn on the screen, at so many a second
	local function play(kind: string, rate: number, at: any?)
		looks, yes = {}, {}
		frames(kind, at or V3.new(0, 4, 0), V3.new(1, 0.3, -1).Unit, one, two)
		local stood, last, seconds = {}, nil, 0
		while step do
			local sheet = left:FindFirstChild("Sheet")
			if sheet ~= last then table.insert(stood, { Dark = sheet.Color.R < 0.2, Whole = sheet.Transparency == 0, N = 0, Bodies = 0, Shape = nil }); last = sheet end
			local now = stood[#stood]
			now.N += 1
			now.Bodies = 0
			for _, d in sheet:GetChildren() do if d.ClassName == "Highlight" then now.Bodies += 1; now.Shape = d.FillColor.R < 0.2 end end
			clock += 1 / rate; seconds += 1 / rate
			step(1 / rate)
			assert(seconds < 3, "it never ends")
		end
		return stood, seconds
	end
	switch = false
	check("no impact frame while the switch is off", #play("Great", 60) == 0)
	switch, calm = true, true
	check("and none with Reduced flashes", #play("Great", 60) == 0)
	calm = false
	check("nor for a blow behind the player's view", #play("Parry", 60, V3.new(0, 6, 40)) == 0)
	local parry, heavy, great, long = play("Parry", 60), play("Heavy", 60), nil, nil
	great, long = play("Great", 60)
	check("one picture for a parry and a heavy blow, only round the blow", #parry == 1 and #heavy == 1 and not parry[1].Whole and not heavy[1].Whole)
	check("three for a great one, over the whole screen, and a quarter of a second for all of it", #great == 3 and great[1].Whole and great[3].Whole and long < 0.25, long)
	check("dark, pale, dark: one way up and one way back", great[1].Dark and not great[2].Dark and great[3].Dark)
	local seen = true
	for _, p in { parry[1], heavy[1], great[1], great[2], great[3] } do seen = seen and p.Bodies == 2 and p.Shape ~= p.Dark end
	check("both bodies stand out against every picture, so whoever strikes stays in sight", seen)
	local slow = play("Great", 12)
	check("on a slow PC every picture is still drawn once", #slow == 3 and slow[1].N >= 1 and slow[2].N >= 1 and slow[3].N >= 1)
	check("and nothing is left", step == nil and left.Parent == nil and #left:GetChildren() == 0)
	env.Comfort.mayFlash = function() return false end
	check("with three large flashes in this second already, none is drawn", #play("Great", 60) == 0 and #looks == 0)
end
-- Film three's own places (26 Dec 2026, 49 recorded parries): the player's root in the middle, looking down -Z, the lake 3 under it, Anselm 9.8 before it.
local MET = { heavy = { 2.31, 2.14, -3.68 }, light = { 2.54, 0.59, -3.30 }, low = { 2.24, -0.70, -3.61 }, high = { 1.98, 2.68, -3.90 } }
local LENS, LOOK, FOE, FACE = { 4.43, 1.37, 11.65 }, { 0.173, 0.003, 0.985 }, { 0, 0, -9.8 }, { 0, 3.1, -9 }
do -- fetched ahead of the fight, and only what the switches will ask for
	local from = assert(string.find(source, "function Hits.ready", 1, true))
	local got, parries, strikes = 0, false, false
	local Ready = { Flares = { "C", "F" }, parries = function() return parries end, strikes = function() return strikes end }
	luau.load(string.sub(source, from, assert(string.find(source, "\nend\n", from, true)) + 4), { environment = { Hits = Ready, MEET = { A = "1", B = "2" }, Fx = { arrived = function() got += 1; return false end } } })()
	Ready.ready({}); check("with the switches off nothing is fetched", got == 0)
	parries = true; Ready.ready({}); check("the parry's pictures", got == 2)
	parries, strikes, got = false, true, 0; Ready.ready({}); check("the struck body's pictures", got == 6)
end
do -- a parry's light: flat pictures, the side the slide leans to, and nothing kept
	local from = assert(string.find(source, 'local MEET = {', 1, true))
	local text = string.sub(source, from, assert(string.find(source, "\nend\n", from, true)) + 4) .. "return meet"
	local rb = require("@lune/roblox")
	local V, CF = rb.Vector3, rb.CFrame
	local missing, may, calm, stone, asked, shots, strips, later, dims, driven = {}, true, false, false, 0, {}, {}, {}, {}, {}
	local env = {
		Vector3 = V, Color3 = C3, NumberSequence = rb.NumberSequence, ColorSequence = rb.ColorSequence, Enum = rb.Enum, UP = V.yAxis, ALONG = "along", Lighting = "Lighting",
		Workspace = { CurrentCamera = { CFrame = CF.lookAt(V.new(0, 6, 19), V.new(0, 5, 0)) } },
		Instance = { new = function() local d = {}; table.insert(dims, d); return d end },
		range = function(a) return a end, between = function() return 1 end, seq = function() return 0 end,
		Comfort = { mayFlash = function() asked += 1; return may end, reducedFlashes = function() return calm end, flash = function(x) return x end },
		Kit = { add = function(t, item) table.insert(t, item) end, after = function(_, s, fn) table.insert(later, { s, fn }) end, tween = function() end },
		Fx = {
			arrived = function(id) for part in missing do if string.find(id, part, 1, true) then return false end end return true end,
			holder = function(_, _, where, way) return { Part = true, At = where, Way = way } end, burst = function(h, n, props) table.insert(shots, { At = h.At, Way = h.Way, N = n, P = props }) end,
			flatUnit = function(v, other) v = V.new(v.X, 0, v.Z); return if v.Magnitude > 0.01 then v.Unit else other end,
			strip = function(host, _, id) local s = { Id = id, Beam = {}, Hangs = host.Part == true }; table.insert(strips, s); return s end,
			bend = function(s, a, b) s.From, s.To = a, b end, drive = function(_, seconds, step) table.insert(driven, { seconds, step }) end,
		},
	}
	local meet = luau.load(text, { debugName = "meet", environment = env })()
	local function parry(way, floor)
		asked, shots, strips, later, dims, driven = 0, {}, {}, {}, {}, {}
		local cast = { Trove = {} }
		local drawn = meet(cast, V.new(0, 5, 0), way.Unit, floor, floor ~= nil and not stone)
		for _, l in later do if l[1] < 0.05 then l[2]() end end
		return drawn, cast
	end
	local function has(name) for _, s in shots do if string.find(s.P.Texture, name, 1, true) then return s end end return nil end
	local drawn, cast = parry(V.new(1, 0.6, 0), 0)
	local fan = has("FAN_R")
	check("a parry is one fan and two lights on the lake", drawn and #shots == 1 and fan and #strips == 2)
	-- the engine draws a particle twice as wide as its Size and turns it counter-clockwise on the screen (a board in Studio, 26 Dec 2026)
	local function lies(shot, left) -- which way the picture's top points, and where the point of it that lies on the blades comes to stand
		local eye = env.Workspace.CurrentCamera.CFrame
		local up, right = eye.UpVector, eye.RightVector
		if shot.P.Orientation == "along" then up, right = eye.LookVector:Cross(shot.Way.Unit), shot.Way.Unit -- its right edge leads and it is mirrored
			local turn = math.rad(shot.P.Rotation)
			up, right = up * math.cos(turn) - right * math.sin(turn), right * math.cos(turn) + up * math.sin(turn)
		else
			local turned = eye * CF.Angles(0, 0, math.rad(shot.P.Rotation))
			up, right = turned.UpVector, turned.RightVector
		end
		local size = shot.P.Size.Keypoints[1]
		local wide = (if type(size) == "number" then size else size.Value) * 2
		return up, shot.At - up * wide * 0.2 - right * wide * 0.1 * (if left then -1 else 1), wide
	end
	local top, meets, wide = lies(fan, false)
	check("the fan is one picture that faces the lens, gone after four thirtieths", fan.N == 1 and fan.P.Orientation == nil and fan.P.Speed == 0 and math.abs(fan.P.Lifetime - 4 / 30) < 1e-6)
	check("its fire stands where the blades meet, 15 studs wide, and it leans the way they slide", (meets - V.new(0, 5, 0)).Magnitude < 0.01 and math.abs(wide - 15) < 0.01 and top.X > 0.5 and top.Y > 0.5)
	check("the lake throws it towards the lens, from strips that hang on a part", strips[1].Hangs and strips[2].Hangs and strips[1].To.Z > strips[1].From.Z and strips[1].To.Y == 0)
	local lit = 0
	for t = 0, 1, 1 / 120 do
		for n, d in driven do
			d[2](math.min(t / d[1], 1))
			local clear: any = strips[n].Beam.Transparency.Keypoints[1]
			if (if type(clear) == "number" then clear else clear.Value) < 0.99 then lit = t end
		end
	end
	check("the lake is dark again 0.25 s after the blades met: gold left there is read as the sign of his next blow", #driven == 2 and lit > 0.15 and lit <= 0.25, lit)
	check("what darkens the distance goes with the cast", #dims == 1 and cast.Trove[1] == dims[1] and dims[1].Contrast <= 0.15)
	parry(V.new(-1, 0.6, 0), 0)
	local other, stands = lies(has("FAN_L"), true)
	check("a slide to the left throws to the left, from the same point", has("FAN_L").At.X < 0 and not has("_R") and other.X < -0.5 and (stands - V.new(0, 5, 0)).Magnitude < 0.01)
	local held = true
	for _, way in { V.new(1, 0.1, 0), V.new(-1, -0.4, 0), V.new(0.3, -1, 0) } do
		parry(way, 1.4)
		local fanned, here = lies(shots[1], way.X < 0)
		held = held and fanned.Y > 0.75 and (here - V.new(0, 5, 0)).Magnitude < 0.01
	end
	check("low over the water even a flat or falling slide throws it up, so the water cuts nothing off", held)
	parry(V.new(1, 0.1, 0), nil)
	check("with no ground under it, it leans all the way", lies(shots[1], false).X > 0.9)
	local before, worst, tried = env.Workspace.CurrentCamera.CFrame, 0, 0
	for turn = 0, 315, 45 do -- the player turned in eight directions, the lens over either shoulder, a slide to every side, towards the lens and away
		local world = CF.new(300, 151, -80) * CF.Angles(0, math.rad(turn), 0)
		for over = -1, 1, 2 do
			local eye = V.new(LENS[1] * over, LENS[2], LENS[3])
			env.Workspace.CurrentCamera.CFrame = world * CF.lookAt(eye, eye + V.new(-LOOK[1] * over, LOOK[2], -LOOK[3]))
			for _, met in MET do
				local there = world * V.new(met[1], met[2], met[3])
				for a = 0, 345, 15 do
					for deep = -0.6, 0.6, 0.6 do
						asked, shots, strips, later, dims, driven = 0, {}, {}, {}, {}, {}
						local way = world:VectorToWorldSpace(V.new(math.sin(math.rad(a)), math.cos(math.rad(a)), deep).Unit)
						meet({ Trove = {} }, there, way, (world * V.new(0, -3, 0)).Y, true)
						local _, root = lies(shots[1], string.find(shots[1].P.Texture, "FAN_L", 1, true) ~= nil)
						worst, tried = math.max(worst, (root - there).Magnitude), tried + 1
					end
				end
			end
		end
	end
	env.Workspace.CurrentCamera.CFrame = before
	check("the fire comes out of the crossing of the blades, whichever way anybody stands or strikes", tried == 4608 and worst < 0.5, `{worst} studs at most, {tried} parries`)
	stone = true
	parry(V.new(1, 0.6, 0), 0)
	check("on stone there is no lake", #shots == 1 and #strips == 0)
	stone = false
	missing = { LAKE = true }
	check("without the lake's pictures the fan still stands", parry(V.new(1, 0.6, 0), 0) and #shots == 1 and #strips == 0)
	calm, missing = true, {}
	parry(V.new(1, 0.6, 0), 0)
	check("with fewer flashes the picture's contrast is left alone", #dims == 0)
	calm, may = false, false
	check("with three large flashes in this second already it is not drawn", not parry(V.new(1, 0.6, 0), 0) and #shots == 0 and asked == 1)
	may, missing = true, { FAN = true }
	check("without its fan it says so and spends no flash, so today's sparks stand in", not parry(V.new(1, 0.6, 0), 0) and #shots == 0 and asked == 0)
end
do -- what the fan leaves behind: it follows the fan, and leaves him
	local from = assert(string.find(source, "local COALS = ", 1, true))
	local text = string.sub(source, from, assert(string.find(source, "\nend\n", from, true)) + 4) .. "return coals"
	local rb = require("@lune/roblox")
	local V, CF, shots = rb.Vector3, rb.CFrame, {}
	local coals = luau.load(text, { debugName = "coals", environment = {
		UP = V.yAxis, Vector2 = rb.Vector2, Vector3 = V, ColorSequence = rb.ColorSequence, ColorSequenceKeypoint = rb.ColorSequenceKeypoint, NumberSequence = rb.NumberSequence, Enum = rb.Enum, rgb = C3.fromRGB, TEX = { Glow = "glow", Spark = "spark" }, ALONG = "along",
		range = function(a, b) return { a, b or a } end, seq = function(points) return points end,
		Fx = { holder = function(_, _, where, way) return { At = where, Way = way } end, burst = function(h, n, props) table.insert(shots, { H = h, N = n, P = props }) end },
	} })()
	coals({}, V.new(0, 5, 0), V.new(-0.8, 0.6, 0), V.xAxis)
	local all, ok = 0, true
	for _, s in shots do
		all += s.N
		-- those of the fan's own way are out in 0.2 s; the others go to the sword hand's side
		ok = ok and s.P.Texture == "spark" and s.P.Orientation == "along" -- none is a round dot
			and (if s.H.Way.X > 0.5 then s.P.Speed[2] <= 40 else s.H.Way:Dot(V.new(-0.8, 0.6, 0)) > 0.99 and s.P.Lifetime[2] <= 0.2) and s.P.SpreadAngle.X <= 25 and s.P.Lifetime[2] <= 0.5 and s.P.Lifetime[2] > 1.3 * s.P.Lifetime[1] and s.P.Acceleration.Y < -40
			and 2 * (s.P.Size[1][2] + s.P.Size[1][3]) * 1.8 <= 2 -- drawn twice as wide as its Size and 1.8 times as long: never longer than his head
	end
	check("the fan ends in small sparks, unequal in size and life; the last are shaken off the blades and fall beside him", ok and all <= 26 and #shots == 2, tostring(all))
	-- where each of them can be from 0.2 s on, seen past his outline: 2.2 studs to each side of his root, from the lake to the knot of his hair
	local before, seen = 0, 0
	for over = -1, 1, 2 do
		local eye = CF.lookAt(V.new(LENS[1] * over, LENS[2], LENS[3]), V.new((LENS[1] - LOOK[1]) * over, LENS[2] + LOOK[2], LENS[3] - LOOK[3]))
		local function flat(p) local q = eye:PointToObjectSpace(p); return q.X / -q.Z, q.Y / -q.Z, 1 / -q.Z end
		local left, foot = flat(V.new(FOE[1] - 2.2, -3, FOE[3]))
		local right, top = flat(V.new(FOE[1] + 2.2, 4.1, FOE[3]))
		for _, met in MET do
			local at = V.new(met[1], met[2], met[3])
			local most = math.clamp(((at.Y + 3) / 15 - 0.12) / 0.0034, 15, 90) -- as far as the fan leans at this height
			for lean = -most, most, most / 6 do
				local along = eye.UpVector * math.cos(math.rad(lean)) + eye.RightVector * math.sin(math.rad(lean))
				table.clear(shots)
				coals({}, at, along, V.xAxis)
				for _, s in shots do
					local aim = CF.lookAt(V.zero, s.H.Way)
					for _, stray in { { 0, 0 }, { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 }, { 0.7, 0.7 }, { -0.7, 0.7 }, { 0.7, -0.7 }, { -0.7, -0.7 } } do
						local out = (aim * CF.Angles(math.rad(stray[1] * s.P.SpreadAngle.X), math.rad(stray[2] * s.P.SpreadAngle.Y), 0)).LookVector
						for _, speed in s.P.Speed do
							local p, v, dt = at, out * speed, 1 / 120
							for step = 1, math.floor(s.P.Lifetime[2] / dt) do
								v = (v + s.P.Acceleration * dt) * 2 ^ (-s.P.Drag * dt)
								p += v * dt
								if step * dt >= 0.2 and p.Y > -3 then
									local x, y, near = flat(p)
									local r = s.P.Size[1][2] * near
									seen += 1
									if x + r > left and x - r < right and y + r > foot and y - r < top then before += 1 end
								end
							end
						end
					end
				end
			end
		end
	end
	check("0.2 s after the blades met no spark stands before his face, chest or feet", seen > 1000 and before == 0, `{before} of {seen}`)
end
do -- the lamps leave his face its own shading
	local from = assert(string.find(source, "local MEETS =", 1, true))
	local text = "local Hits = {}\n" .. string.sub(source, from, assert(string.find(source, "\nend\n", from, true)) + 4) .. "return Hits.parry"
	local V, lamps = V3, {}
	local parry = luau.load(text, { debugName = "parry", environment = {
		Vector3 = V, UP = V.yAxis, WARM = 0, math = math, Enum = require("@lune/roblox").Enum, either = function() return 1 end, flat = function(v) return V.new(v.X, 0, v.Z).Unit end, casting = function() return {} end,
		Surfaces = { ground = function() return nil end }, meet = function() return true, V.yAxis end, coals = function() end, Sparks = {},
		Fx = { holder = function(_, _, at) return at end, glow = function(_, at, _, range, peak, rise, fall) table.insert(lamps, { At = at, Range = range, Peak = peak, Out = (rise or 0.35) + (fall or 0.5) }) end },
	} })()
	-- What reaches his head: peak * (1 - distance / range)^2, both lamps. Film 1257 burnt him white at 0.85; at 0.43 and less he keeps his shading (Player feel).
	local worst, before, out = 0, false, 0
	for _, met in { MET.heavy, MET.light, MET.low, MET.high, { -MET.heavy[1], MET.heavy[2], MET.heavy[3] } } do
		for apart = 5, 14, 0.5 do
			table.clear(lamps)
			parry({ Group = function() return {} end }, V.new(met[1], met[2], met[3]), V.new(0, 0, -apart), V.yAxis)
			local head, sum = V.new(FACE[1], FACE[2], FACE[3] - FOE[3] - apart), 0
			for _, lamp in lamps do
				sum += lamp.Peak * math.max(0, 1 - (lamp.At - head).Magnitude / lamp.Range) ^ 2
				out = math.max(out, lamp.Out)
			end
			worst, before = math.max(worst, sum), before or #lamps ~= 2 or lamps[2].At.Z > -apart - 2
		end
	end
	check("a parry's lamps never burn his face white, from 5 to 14 studs and from either side", worst <= 0.43, worst)
	check("and still draw him brighter than nothing", worst > 0.2, worst)
	check("the second lamp always stands behind him", not before)
	check("a parry's gold has left the water after 0.25 s, before it could be read as the sign of his next blow", out <= 0.25, out)
	-- His head bowed into the cut or thrown back, straight before the blades or beside them: as he really stands in the three-cut attack, where his body alone does not tell.
	local least, most = 1, 0
	for away = 2, 8.5, 0.5 do
		for _, lean in { V.new(0, 0, -1), V.new(0.5, 0.3, -0.8), V.new(-0.6, 0.6, -0.5), V.new(0.2, -0.3, -0.9) } do
			for _, apart in { 4.5, 7, 11 } do
				table.clear(lamps)
				local at = V.new(0, 4, -3.4)
				local head, sum = at + lean.Unit * away, 0
				parry({ Group = function() return {} end }, at, V.new(0, 0, -apart), V.yAxis, head)
				for _, lamp in lamps do sum += lamp.Peak * math.max(0, 1 - (lamp.At - head).Magnitude / lamp.Range) ^ 2 end
				least, most = math.min(least, sum), math.max(most, sum)
			end
		end
	end
	check("where his head is known it is neither burnt nor dark, bowed or thrown back", most <= 0.43 and least >= 0.2, string.format("%.2f to %.2f", least, most))
end
-- Young children play this: nothing a blow draws is the colour of blood. Ember and brown are fine, a red with little else in it is not.
local bloody = {}
for _, part in { { "local COALS", "function Hits.parry" }, { "function Hits.bleed", "\nend\n" }, { "function Hits.rally", "\nend\n" } } do
	local a = assert(string.find(source, part[1], 1, true), part[1])
	local text = string.sub(source, a, assert(string.find(source, part[2], a, true)))
	if string.find(text, "CRIMSON", 1, true) then table.insert(bloody, part[1] .. " CRIMSON") end
	for r, g, b in string.gmatch(text, "rgb%((%d+), (%d+), (%d+)%)") do
		if tonumber(r) > 60 and tonumber(r) > 2.6 * math.max(tonumber(g), tonumber(b)) then table.insert(bloody, part[1] .. " " .. r .. "," .. g .. "," .. b) end
	end
end
check("no blow, bleed or rally is drawn in blood red " .. table.concat(bloody, "; "), #bloody == 0)
check("the old spray and stain stop when the new looks are on", string.find(fs.readFile("src/client/Controllers/GameFeelController.luau"), "not shown and not Hits.on() then self.Vfx:blood", 1, true) ~= nil)
-- The camera's answer to a blow that lands near the player (Hits.landing), read out of the shipped file.
local from, to = string.find(source, "local BLOWS", 1, true), string.find(source, "\nreturn table.freeze(Hits)", 1, true)
local landing = luau.load("local Hits = {}\n" .. string.sub(source, from, to) .. "\nreturn Hits.landing", { environment = { Vector3 = V3, typeof = require("@lune/roblox").typeof or typeof } })()
local function boss(kind, x, cue) return landing({ Kind = cue or "BossStrike", Data = { kind = kind, x = x, y = 0, z = 0, radius = 20 } }, V3.new(0, 0, 0)) end
local near, hard = boss("Tail", 2)
local far, soft = boss("Tail", 30)
check("a boss's blow beside you pushes the camera, less from further off", near ~= nil and far ~= nil and hard > soft and soft > 0 and hard <= 1)
check("one across the arena does not", (boss("Tail", 90)) == nil)
check("a wave that runs 240 studs shakes nobody 150 away", (landing({ Kind = "BossHazard", Data = { kind = "Shockwave", x = 150, y = 0, z = 0, radius = 240 } }, V3.new(0, 0, 0))) == nil)
check("a ritual or a breath is no single blow", (boss("Ritual", 2, "BossHazard")) == nil and (boss("Breath", 2, "BossHazard")) == nil)
local function skarn(stage, move) return (landing({ Kind = "BossHazard", Data = { kind = "Leap", move = move, stage = stage, x = 1, y = 0, z = 0, radius = 20 } }, V3.new(0, 0, 0))) ~= nil end
check("Skarn's warning mark moves nothing, his blow does, his approved thunder never", not skarn("mark", "Orbit") and skarn("strike", "Orbit") and not skarn("strike", "DescendingThunder"))
local function spell(kind, id) return (landing({ Kind = kind, Data = { spell = id, position = V3.new(1, 0, 0) } }, V3.new(0, 0, 0))) ~= nil end
check("a thrown line kicks once, as it leaves the hand", spell("SpellRelease", "FissureSlam") and not spell("SpellPulse", "FissureSlam"))
check("every other spell kicks when it lands, not at the release", spell("SpellPulse", "EmberCataclysm") and not spell("SpellRelease", "EmberCataclysm"))
check("the two sky spells keep their own shake", not spell("SpellPulse", "CelestialSupernova") and not spell("SpellPulse", "BlazingSunAwakening"))
check("a cue with nothing in it is ignored", (landing({ Kind = "BossStrike" }, V3.new(0, 0, 0))) == nil)
-- Every look for real, undrawn: the viewer's own jobs run on the shim from the cue to the last ember, and nothing is left behind.
local function sources(folder)
	return setmetatable({}, { __index = function(_, name) local ok, text = pcall(fs.readFile, folder .. "/" .. name .. ".luau"); return if ok then text else nil end })
end
local JOBS = {
	{ "hits", { LIST = { "launch", "dodge", "slip", "essence", "finisher", "turning", "tatters", "snatch", "rift", "bleed", "burning" } } }, { "hits", {} },
	{ "hits", { LIST = { "deathblow", "thrust", "heavythrust", "blunt", "heavyblunt", "notice", "winded", "opened", "fallen", "rally", "bead", "LevelUp", "EssenceRecovered", "MaterialFound", "HealComplete" } } }, { "arts", { LIST = { "Unarmed", "Jian", "Dao", "Guandao", "Odachi" } } }, { "arts", { LIST = { "TwinDaggers", "ChainScythe", "Catalyst", "IronBullMaul", "SeventhClapper" } } },
	{ "boss_impacts", { MOVE = "WorldTremor" } }, { "boss_impacts", { MOVE = "HeaveStone" } }, { "boss_impacts", { MOVE = "MeteorPounce" } }, { "boss_impacts", { MOVE = "Encase" } },
	{ "wu", {} }, { "wyrm", {} }, { "wyrm", { MOVES = { { "Arrival", 14, 360, 0.3 } } } },
}
for _, entry in JOBS do
	local job, settings = entry[1], entry[2]
	local left: string? = nil
	local ok, err = pcall(function()
		local run = luau.load(fs.readFile("tools/qa/vfx_preview/" .. job .. ".luau"), { debugName = job, environment = settings })()
		luau.load(fs.readFile("tools/qa/vfx_preview/preview.luau"), { debugName = "preview", environment = { __JOB = function(w) return run(w) + 2 end, __CAM = { 0, 6, 14, 0, 3, 0 }, require = function() return require("./roblox_shim") end,
			__SOURCES = { Shared = sources("src/shared"), Simulation = sources("src/simulation"), Controllers = sources("src/client/Controllers") },
			print = function(line) left = left or string.match(line, "^LEFT (%d+)$") end } })()
	end)
	local label = job .. " " .. (settings.MOVE or (settings.LIST and "small looks") or (settings.MOVES and settings.MOVES[1][1]) or "")
	if not ok then print("  " .. label .. ": " .. tostring(err)) end
	check(label .. " plays to its end and leaves nothing (" .. tostring(left) .. ")", ok and left == "0")
end

print(string.format("hit looks: %d passed, %d failed", passed, failed))
if failed > 0 then error("failed") end
