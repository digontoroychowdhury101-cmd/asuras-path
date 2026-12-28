--!nonstrict
-- The new boss warnings (GroundWarning) must cover what BossAttackService.strike hits, and nothing it does not: the real
-- module on Lune's datatypes, its outline sampled against the server's own rules. How it looks is for
-- tools/qa/vfx_preview/warnings.luau and Studio.
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local Scene = require("./rig_scene")
local Rules = require("../src/shared/BossEncounterRules")
local Catalog = require("../src/shared/BossAttackCatalog")
local V3, CF = roblox.Vector3, roblox.CFrame
local passed, failed = 0, 0
local function check(name: string, ok: any, note: any?) if ok then passed += 1 else failed += 1; print("FAIL " .. name .. " " .. tostring(note or "")) end end

local now, attributes, beats = 0, {}, {}
local function item(class)
	local o = { ClassName = class, Kids = {} }
	function o.Destroy() o.Dead = true; rawset(o, "Parent", nil) end
	setmetatable(o, { __index = function(self, k) return if k == "Position" and rawget(self, "CFrame") then self.CFrame.Position else nil end })
	return o
end
local made, marks = {}, {}
local env = { game = nil, task = nil, script = { Parent = {} },
	Instance = { new = function(c) local o = item(c); table.insert(made, o); return o end },
	Vector3 = V3, CFrame = CF, Color3 = roblox.Color3, Enum = roblox.Enum,
	Random = { new = function(seed) math.randomseed(seed); return { NextNumber = function(_, a, b) return (a or 0) + math.random() * ((b or 1) - (a or 0)) end, NextInteger = function(_, a, b) return math.random(a, b) end } end },
	NumberSequence = { new = function(a) return { Value = a } end }, ColorSequence = { new = function(c) return c end } }
local services = { RunService = { Heartbeat = { Connect = function(_, fn) local link = { Fn = fn }; function link.Disconnect() link.Off = true end; table.insert(beats, link); return link end } },
	Workspace = { GetAttribute = function(_, k) return attributes[k] end, GetServerTimeNow = function() return now end, CurrentCamera = { CFrame = CF.new(0, 9, 14) } },
	ReplicatedStorage = { AsurasPath = { Shared = { EffectsPreference = { reduced = function() return false end, flash = function(x) return x end, MinRecut = 0.35, MinRamp = 0.35 }, BossAttackCatalog = Catalog,
		BossBodies = require("../src/shared/BossBodies"), WorldDefinitions = { Bosses = {} } } } } }
env.game = { GetService = function(_, n) return services[n] end }
local painted = false -- whether the painted sheets of Anselm's cut are there
local asked = {}
env.script.Parent.SpellFx = { ECLIPSE = setmetatable({}, { __index = function() return env.Color3.fromRGB(255, 186, 92) end }), arrived = function(id) asked[id] = true; return painted or not string.find(id, "VOW_") end, HOT = {}, burst = function() return { Emit = function() end } end, TEX = { Spark = "p", Smoke = "s", Crack = "c", Band = "b", Streak = "k", Glow = "g", Bolt = { "1", "2", "3" } }, seq = function(p) return p end, count = function(n) return n end,
	turn = function(v, degrees) return CF.Angles(0, math.rad(degrees), 0):VectorToWorldSpace(v) end,
	flatUnit = function(v, fallback) local d = V3.new(v.X, 0, v.Z); return if d.Magnitude > 1e-3 then d.Unit else fallback end,
	mark = function(host, texture) local m = { Host = host, Texture = texture }; table.insert(marks, m); return m end }
env.script.Parent.CombatSurfaces = { ground = function() return nil end }
local Ground = Scene.load("src/client/Controllers/GroundWarning.luau", env)

check("today's warnings are the default", Ground.on() == false)
attributes.AsuraNewWarnings = true
check("the switch turns the new ones on", Ground.on() == true)
attributes.AsuraNewWarnings = "SovereignWu,AzureWyrm"
check("or it turns them on for the bosses it names, and for no other", Ground.on("SovereignWu") and Ground.on("AzureWyrm") and not Ground.on("GrandmasterShen") and not Ground.on("Sovereign") and not Ground.on())
attributes.AsuraNewWarnings = "GrandmasterShen"
check("named, Anselm has them in his first form only, and another boss in every form", Ground.on("GrandmasterShen") and Ground.on("GrandmasterShen", 1) and not Ground.on("GrandmasterShen", 2) and not Ground.on("SovereignWu", 2))
attributes.AsuraNewWarnings = "SovereignWu"
check("Hester named has them in her second form too", Ground.on("SovereignWu", 2))
attributes.AsuraNewWarnings = true

do -- what the painter makes is what is fetched ahead, picture for picture
	table.clear(asked)
	Ground.ready()
	local reach = string.match(fs.readFile("tools/vfx/vow_pictures.py"), "\nREACH = (%b{})")
	local missing, n = {}, 0
	for arc in string.gmatch(reach .. "FURROW:", "(%w+):") do
		n += 1
		for _, part in { "WEB_1", "WEB_2" } do if not asked[`rbxassetid://VOW_{arc}_{part}`] then table.insert(missing, arc .. "_" .. part) end end
	end
	local all = 0
	for _ in asked do all += 1 end
	local far = {} -- a shape that takes its neighbour's picture: its sides lie less than a stud from the picture's
	for _, blow in { { 80, 90, 10 }, { 120, 130, 11 }, { 160, 170, 11 }, { 180, 170, 10 } } do
		if math.rad(math.abs(blow[1] - blow[2]) / 2) * blow[3] >= 1 or not string.find(fs.readFile("src/client/Controllers/GroundWarning.luau"), `[{blow[1]}] = {blow[2]}`, 1, true) then table.insert(far, blow[1]) end
	end
	check("shapes that share a picture differ by less than a stud", #far == 0, table.concat(far, " "))
	check("every shape's pictures are fetched before the first blow, and none that nobody paints", n >= 9 and #missing == 0 and all == 2 * n + 4, table.concat(missing, " ") .. " " .. all)
end

-- Is a point (carrier space) inside the outline? Counts crossings of the pieces, each sampled along its own curve.
local function inside(pieces, x: number, z: number): boolean
	local crossings = 0
	for _, p in pieces do
		local a, b = p.A.P, p.B.P
		local c0, c1 = a + p.A.T * p.Pull, b - p.B.T * p.Pull
		local last = a
		for n = 1, 12 do
			local t = n / 12
			local at = a * (1 - t) ^ 3 + c0 * (3 * t * (1 - t) ^ 2) + c1 * (3 * t * t * (1 - t)) + b * t ^ 3
			if (last.Z > z) ~= (at.Z > z) and x < last.X + (z - last.Z) / (at.Z - last.Z) * (at.X - last.X) then crossings += 1 end
			last = at
		end
	end
	return crossings % 2 == 1
end
-- How many grid points the drawing and the server disagree on, more than `slack` studs from the shape's edge.
local function disagree(pieces, struck: (number, number) -> boolean, extent: number): number
	local wrong, slack = 0, 0.35
	for x = -extent, extent, 0.97 do
		for z = -extent, extent, 0.97 do
			local hit = struck(x, z)
			local sure = true
			for _, o in { { slack, 0 }, { -slack, 0 }, { 0, slack }, { 0, -slack } } do if struck(x + o[1], z + o[2]) ~= hit then sure = false end end
			if sure and inside(pieces, x, z) ~= hit then wrong += 1 end
		end
	end
	return wrong
end
for _, c in { { 14, 140 }, { 14, 170 }, { 15, 150 }, { 32, 150 }, { 16, 360 }, { 13, 360 } } do
	local wrong = disagree(Ground.sector(c[1], c[2]), function(x, z)
		if math.sqrt(x * x + z * z) < 2.4 and c[2] < 360 then return z < -1 end -- the server's own 2 stud core sits under his feet
		return Rules.cutHit(0, -1, x, z, c[1], c[2])
	end, c[1] + 4)
	check(string.format("a cut of %d studs over %d degrees is drawn as it is struck", c[1], c[2]), wrong <= (if c[2] < 360 then 6 else 0), wrong)
end
for _, length in { 0, 11, 28 } do
	local wrong = disagree(Ground.capsule(length, 5), function(x, z) return Rules.segmentHit(x, z, 0, 0, 0, -length, 5) end, length + 8)
	check(string.format("a %d stud charge is drawn as it is struck", length), wrong == 0, wrong)
end

-- A cut is drawn from where the server says he will stand (cx, cz), facing `yaw`, over `arc`; not from the foe, and not from his body.
local root = { Position = V3.new(0, 4.5, -20), CFrame = CF.lookAt(V3.new(0, 4.5, -20), V3.new(0, 4.5, 0)) }
local entity = { Root = root, Model = { GetAttribute = function() return nil end, GetScale = function() return 1 end } }
local carriers = {}
local function track(p) table.insert(carriers, p) end
local function step(t: number) now = t; for _, b in beats do if not b.Off then b.Fn(1 / 60) end end end
local cue = { Data = { move = "HesitantMoon", kind = "PerilousCut", motion = "Lunge", radius = 14, impact = 1.3, ox = 0, oz = -20, x = 0, z = 0, cx = 1, cz = -4, yaw = 0.3, arc = 140 } }
check("a cut is one of its shapes", Ground.warn(cue, V3.new(0, 0, 0), entity, track) == true)
local carrier = carriers[1]
check("it stands where the lunge will end from the first frame", (V3.new(carrier.CFrame.Position.X, 0, carrier.CFrame.Position.Z) - V3.new(1, 0, -4)).Magnitude < 0.01, carrier.CFrame.Position)
step(0.7)
root.Position = V3.new(1, 4.5, -4)
step(1.299)
check("at the blow it is still there", (V3.new(carrier.CFrame.Position.X, 0, carrier.CFrame.Position.Z) - V3.new(1, 0, -4)).Magnitude < 0.1, carrier.CFrame.Position)
check("facing the way the blow goes", (carrier.CFrame.LookVector - V3.new(math.sin(0.3), 0, math.cos(0.3))).Magnitude < 1e-3)
check("the damage has come down", #marks > 8, #marks)
local at = carrier.CFrame.Position
root.Position = V3.new(9, 4.5, 9)
step(1.4)
check("after the blow it stays and clears", (carrier.CFrame.Position - at).Magnitude < 1e-4 and not carrier.Dead)
step(1.7)
check("nothing is left behind", carrier.Dead == true and beats[1].Off == true)
now = 0
Ground.warn({ Data = { move = "FeralClaws", kind = "PerilousSweep", radius = 5.5, impact = 1, ox = 0, oz = -20, x = 2, z = -12 } }, V3.new(2, 0, -12), entity, track)
check("a blow from the front of his body is marked there, not round him", (V3.new(carriers[#carriers].CFrame.Position.X, 0, carriers[#carriers].CFrame.Position.Z) - V3.new(2, 0, -12)).Magnitude < 0.01)
step(2.5)

-- The wave at Hester's change strikes everywhere at once: the floor kicks up at the blow, not before it, inside what is struck and never as high
-- as it hurts (6 studs). Broken off, nothing kicks up. A wave that runs outwards (Anselm's, the hammer's) has a front and gets none of this.
do
	local plain, thrown = env.script.Parent.SpellFx.burst, {}
	env.script.Parent.SpellFx.burst = function(host, _, props) if host.Parent and host.Parent.Name == "GroundHeave" then table.insert(thrown, { At = host.Position, Fast = props.Speed.Max, Falls = -props.Acceleration.Y, Size = props.Size }) end; return { Emit = function() end } end
	local hers = { Root = root, Model = { GetAttribute = function(_, key) return if key == "AsuraEncounter" then "SovereignWu" else nil end, GetScale = function() return 1 end } }
	local function warn(move: string)
		table.clear(thrown)
		now = 0
		return Ground.warn({ Data = { move = move, kind = "Shockwave", radius = 32, impact = 1.8, x = 0, y = 0, z = 0 } }, V3.new(0, 0, 0), hers, track)
	end
	check("her wave is warned in the ground", warn("Shockwave") == true)
	step(1.79)
	check("nothing kicks up before the blow", #thrown == 0, #thrown)
	step(1.81)
	local far, high = 0, 0
	for _, t in thrown do
		far = math.max(far, V3.new(t.At.X, 0, t.At.Z).Magnitude)
		high = math.max(high, t.Fast ^ 2 / (2 * t.Falls))
	end
	check("the floor kicks up at the blow, all over", #thrown >= 30, #thrown)
	check("inside what is struck", far > 20 and far <= 32, far)
	check("well under the six studs a jump clears", high > 2 and high <= 4.61, high)
	local once = #thrown
	step(1.9); step(2.6)
	check("once", #thrown == once)
	warn("Shockwave")
	step(1)
	for _, o in made do if o.Name == "GroundWarning" and not o.Dead then o.Destroy() end end
	step(1.9)
	check("broken off, nothing kicks up", #thrown == 0, #thrown)
	warn("BloodWave"); step(1.81); step(2.6)
	check("a wave with a front has its own ground", #thrown == 0, #thrown)
	env.script.Parent.SpellFx.burst = plain
end

-- Anselm's cut carries six embers, one for each vow, and never a seventh; nobody else's does. A wide cut and a small circle alike.
do
	local plain, hosts = env.script.Parent.SpellFx.burst, {}
	env.script.Parent.SpellFx.burst = function(host, _, props) if props.Squash then table.insert(hosts, host.Position) end; return { Emit = function() end } end
	local function embers(who: string, radius: number, arc: number): (number, number)
		table.clear(hosts)
		now = 0
		local model = { GetAttribute = function(_, key) return if key == "AsuraEncounter" then who else nil end, GetScale = function() return 1 end }
		Ground.warn({ Data = { move = "HesitantMoon", kind = "PerilousCut", radius = radius, impact = 1.3, ox = 0, oz = 0, x = 0, z = 0, cx = 0, cz = 0, yaw = 0, arc = arc } }, V3.new(0, 0, 0), { Root = root, Model = model }, track)
		local groups, outside = {}, 0
		for _, p in hosts do
			local near = false
			for _, g in groups do if (g - p).Magnitude < 1.35 then near = true end end
			if not near then table.insert(groups, p) end
			outside = math.max(outside, V3.new(p.X, 0, p.Z).Magnitude - radius)
		end
		step(1.4); step(2.6)
		return #groups, outside
	end
	for _, c in { { 14, 140 }, { 16, 360 }, { 6, 360 } } do
		local count, outside = embers("GrandmasterShen", c[1], c[2])
		check(string.format("six embers stand round a cut of %d studs over %d degrees", c[1], c[2]), count == 6 or (c[2] < 360 and count == 5), count) -- two may meet at his feet
		check("and none stands outside what is struck", outside <= 0.1, outside)
	end
	check("no other foe carries them", (embers("Other", 16, 360)) == 0)
	env.script.Parent.SpellFx.burst = plain
end

-- With its painted sheets his cut is two strips and a lamp. They cover exactly the ground it strikes, from the first picture until just after the blow;
-- a shape nobody painted keeps the strips, and every arc he cuts, sweeps or grabs with has been painted.
do
	painted = true
	local anselm = { GetAttribute = function(_, key) return if key == "AsuraEncounter" then "GrandmasterShen" else nil end, GetScale = function() return 1 end }
	now = 0
	table.clear(made)
	Ground.warn({ Data = { move = "HesitantMoon", kind = "PerilousCut", radius = 14, impact = 1.3, ox = 0, oz = 0, x = 0, z = 0, cx = 0, cz = 0, yaw = 0, arc = 140 } }, V3.new(0, 0, 0), { Root = root, Model = anselm }, track)
	local sheets, lamps = {}, 0
	for _, o in made do
		if o.ClassName == "Beam" then table.insert(sheets, o) elseif o.ClassName == "PointLight" then lamps += 1 end
	end
	check("two sheets and one lamp", #sheets == 2 and lamps == 1, #sheets)
	local wrong = 0
	for _, b in sheets do
		local far, near = b.Attachment0.CFrame.Position, b.Attachment1.CFrame.Position
		if math.abs(b.Width0 - 2 * 16) > 0.01 or math.abs(-far.Z - 16) > 0.01 or near.Z < 1.5 or near.Z > 2.5 then wrong += 1 end
	end
	check("they lie from him to the reach, and as wide", wrong == 0, wrong)
	step(1.4)
	check("it still stands as the blow lands", not sheets[1].Parent.Dead)
	step(1.7)
	check("and is gone just after", sheets[1].Parent.Dead == true)
	-- His leap strikes all round the place: the square picture, as far every way as it reaches, from the first moment.
	table.clear(made)
	Ground.warn({ Data = { move = "GuandaoSkyfall", kind = "Leap", radius = 28, impact = now + 1.5, x = 0, z = 0 } }, V3.new(0, 0, 0), { Root = root, Model = anselm }, track)
	local laid, short = 0, 0
	for _, o in made do
		if o.ClassName ~= "Beam" then continue end
		laid += 1
		local from, to = o.Attachment0.CFrame.Position, o.Attachment1.CFrame.Position
		if math.abs(o.Width0 - 60) > 0.01 or math.abs(from.Z + 30) > 0.01 or math.abs(to.Z - 30) > 0.01 then short += 1 end
	end
	check("his leap is two square sheets", laid == 2 and short == 0, laid)
	step(now + 1.6); step(now + 0.4)
	-- Rending Arc strikes again 0.42 s after its first cut, warned as that one lands: the first light is out before the second stands. Two foes keep their own.
	local him, twin = { Root = root, Model = anselm }, { Root = root, Model = anselm }
	local function lit(who: any, wind: number): any
		table.clear(made)
		Ground.warn({ Data = { move = "RendingArc", kind = "PerilousCut", radius = 14, impact = now + wind, ox = 0, oz = 0, x = 0, z = 0, cx = 0, cz = 0, yaw = 0, arc = 160 } }, V3.new(0, 0, 0), who, track)
		for _, o in made do if o.ClassName == "Beam" then return o.Parent end end
		return nil
	end
	local first, beside = lit(him, 0.9), lit(twin, 1.8)
	step(now + 0.88)
	check("the first cut's light stands until it lands", not first.Dead)
	step(now + 0.03)
	local second = lit(him, 0.41)
	check("the next cut puts it out", first.Dead == true and not second.Dead)
	check("and leaves another foe's alone", not beside.Dead)
	step(now + 0.2)
	local over = lit(him, 1.2)
	check("a blow still to come keeps its light", not second.Dead and not over.Dead)
	step(now + 2.5); step(now + 0.4)
	-- Before a cut that `moves` he steps 4 studs and comes round 60 degrees. The light goes with him: at the blow it lies where he stands and strikes, and it never jumps on the way.
	local function walked(more: any): (number, number, number, number) -- studs and degrees off at the blow, the longest slide in one picture, and how far off it was laid
		table.clear(made)
		local body = { Position = V3.new(0, 4.5, 0), CFrame = CF.new(0, 4.5, 0), Parent = {} }
		local told, d = now, { move = "FlowingJian", kind = "PerilousCut", radius = 17, impact = now + 0.6, ox = 0, oz = 0, x = 0, z = 0, cx = 0, cz = 0, yaw = math.pi, arc = 130, moves = true }
		for k, v in more do d[k] = v end
		Ground.warn({ Data = d }, V3.new(0, 0, 0), { Root = body, Model = anselm }, track)
		local light
		for _, o in made do if o.ClassName == "Beam" then light = o.Parent; break end end
		local ends = V3.new(4 * math.sin(math.rad(60)), 0, -4 * math.cos(math.rad(60)))
		local far, was, laid = 0, light.CFrame.Position, (V3.new(light.CFrame.Position.X, 0, light.CFrame.Position.Z) - ends).Magnitude
		for i = 1, 36 do
			local k = i / 36
			body.Position = V3.new(ends.X * k, 4.5, ends.Z * k)
			body.CFrame = CF.new(body.Position) * CF.Angles(0, -math.rad(60) * math.min(k * 1.5, 1), 0) -- he stands still in his turn for the last 0.2 s
			step(told + 0.6 * k - 0.0001)
			far, was = math.max(far, (light.CFrame.Position - was).Magnitude), light.CFrame.Position
		end
		local look, true_ = light.CFrame.LookVector * (if d.back then -1 else 1), body.CFrame.LookVector
		local off = (V3.new(was.X, 0, was.Z) - ends).Magnitude
		step(told + 1); step(told + 1.3)
		return off, math.deg(math.acos(math.clamp(look:Dot(true_), -1, 1))), far, laid
	end
	local off, turned, slid = walked({})
	check("the light goes with him and lies under his blow", off < 0.6 and turned < 5, `{off} studs, {turned} degrees`)
	check("it slides there and never jumps", slid < 0.3, slid)
	local lx, lz = 4 * math.sin(math.rad(60)), -4 * math.cos(math.rad(60))
	off, turned, slid, laid = walked({ lx = lx, lz = lz })
	check("told where he will stand it lies there from the first picture", laid < 0.01 and off < 0.01 and turned < 5, `{laid}, {off} studs, {turned} degrees`)
	off, turned = walked({ lx = lx, lz = lz, back = true })
	check("a cut behind him is lit behind him", turned < 5, turned)
	off = walked({ moves = false })
	check("where he does not step the light stays where it was laid", math.abs(off - 4) < 0.01, off)
	-- The same cut told again with another place: the light slides over, no second one is laid.
	table.clear(made)
	local body = { Position = V3.new(0, 4.5, 0), CFrame = CF.new(0, 4.5, 0), Parent = {} }
	local who = { Root = body, Model = anselm }
	local d = { move = "FlowingJian", kind = "PerilousCut", radius = 17, impact = now + 1, ox = 0, oz = 0, x = 0, z = 0, cx = 0, cz = 0, lx = 0, lz = 0, yaw = math.pi, arc = 130, moves = true, pulse = 2 }
	Ground.warn({ Data = d }, V3.new(0, 0, 0), who, track)
	local again = table.clone(d)
	again.lx = 5
	Ground.warn({ Data = again }, V3.new(0, 0, 0), who, track)
	local lights = 0
	for _, o in made do if o.ClassName == "Beam" then lights += 1 end end
	for _ = 1, 40 do step(now + 1 / 60) end
	check("told again it slides over and is not laid twice", lights == 2 and math.abs(made[1].CFrame.Position.X - 5) < 0.05, `{lights} sheets, at {made[1].CFrame.Position.X}`)
	step(now + 1); step(now + 0.4)
	-- He splits the lake: nine lanes (Combat's, 8 studs wide) are three crooked furrows, two strips each. The light lies over all that is struck, past its sides and its ends, and goes as its own furrow bursts.
	local parts, told, from = {}, now, V3.new(4, 0, -26)
	for _, f in { { 0, 0.45, { { 12, 0 }, { 26, 2.5 }, { 43, -2 }, { 60, 1.5 } } }, { -36, 0.8, { { 12, 0 }, { 24, -2.5 }, { 38, 1.5 }, { 50, -1 } } }, { 36, 0.8, { { 12, 0 }, { 22, 2 }, { 40, -2 }, { 54, 2 } } } } do
		local turn = math.rad(f[1])
		local out, side = V3.new(math.sin(turn), 0, math.cos(turn)), V3.new(math.cos(turn), 0, -math.sin(turn))
		for i = 1, 3 do
			local a, b = from + out * f[3][i][1] + side * f[3][i][2], from + out * f[3][i + 1][1] + side * f[3][i + 1][2]
			table.insert(parts, { x = a.X, z = a.Z, dx = (b - a).Unit.X, dz = (b - a).Unit.Z, length = (b - a).Magnitude, width = 4, r = 4, lane = true, t = told + f[2] })
		end
	end
	table.clear(made)
	local split = Ground.warn({ Data = { move = "SplitLake", kind = "Pattern", pulse = 2, stray = true, radius = 60, impact = told + 0.45, x = 0, y = 0, z = 0, parts = parts } }, V3.new(0, 0, 0), { Root = root, Model = anselm }, track)
	local curves, strips = {}, {}
	for _, o in made do
		if o.ClassName ~= "Beam" or o.Name == "Split" then continue end
		table.insert(strips, o)
		local at, a, b, line = o.Parent.CFrame, o.Attachment0.CFrame, o.Attachment1.CFrame, {}
		local p0, p3 = at * a.Position, at * b.Position
		local p1, p2 = at * (a.Position + a.RightVector * o.CurveSize0), at * (b.Position - b.RightVector * o.CurveSize1)
		for i = 0, 120 do
			local t = i / 120
			table.insert(line, p0 * (1 - t) ^ 3 + p1 * (3 * t * (1 - t) ^ 2) + p2 * (3 * t * t * (1 - t)) + p3 * t ^ 3)
		end
		table.insert(curves, line)
	end
	check("the split lake is three furrows of two strips", split == true and #strips == 6, #strips)
	local farthest = 0
	for n, part in parts do
		for i = 0, 8 do
			local p, near = V3.new(part.x + part.dx * part.length * i / 8, 0, part.z + part.dz * part.length * i / 8), math.huge
			for k = 2 * math.ceil(n / 3) - 1, 2 * math.ceil(n / 3) do
				local best = math.huge
				for _, q in curves[k] or {} do best = math.min(best, (V3.new(q.X, 0, q.Z) - p).Magnitude) end
				near = if near == math.huge then best else math.max(near, best)
			end
			farthest = math.max(farthest, near)
		end
	end
	check("no struck place lies outside the light: every strip follows its lanes within a stud", farthest < 1, farthest)
	local lit = math.huge -- its picture is lit in full 4 of its 8 studs either side of the middle (vow_pictures.py: HALF, ROOM); a lane hurts 4 studs, the strip lies beside it, and from the player's eye the light ends half a stud sooner
	for _, o in strips do lit = math.min(lit, o.Width0 * 4 / 16, o.Width1 * 4 / 16) end
	check("where the strip lies beside its lanes the light still covers the blow", lit >= 4.5 + farthest, `{lit} {4.5 + farthest}`)
	local least = math.huge -- a lane hurts 4 studs round its ends as well (BossEncounterRules.segmentHit), and the light ends 1.5 later
	for n, line in curves do
		local first, last = parts[3 * math.ceil(n / 2) - 2], parts[3 * math.ceil(n / 2)]
		for _, p in { V3.new(first.x, 0, first.z), V3.new(last.x + last.dx * last.length, 0, last.z + last.dz * last.length) } do
			least = math.min(least, math.min((V3.new(line[1].X, 0, line[1].Z) - p).Magnitude, (V3.new(line[#line].X, 0, line[#line].Z) - p).Magnitude))
		end
	end
	check("and it runs on past both ends of a furrow, as far as those hurt and 1.5 studs more", least > 5.5, least)
	-- As a furrow bursts the lake breaks open along it: water stands up out of its lanes and nowhere else, never before its own moment, and lies flat again within 0.6 s.
	local water, off = {}, 0
	for _, o in made do
		if o.ClassName ~= "Beam" or o.Name ~= "Split" then continue end
		local root, near = o.Parent, math.huge
		local foot = root.CFrame * o.Attachment1.Position
		for _, part in parts do
			local rel, way = V3.new(foot.X - part.x, 0, foot.Z - part.z), V3.new(part.dx, 0, part.dz)
			near = math.min(near, (rel - way * math.clamp(rel:Dot(way), 0, part.length)).Magnitude)
		end
		off = math.max(off, near)
		if not table.find(water, root) then table.insert(water, root) end
	end
	local function up(root) local n = 0; for _, o in made do if o.Name == "Split" and o.Parent == root and not root.Dead and type(o.Transparency.Value) == "number" and o.Transparency.Value < 0.9 then n += 1 end end; return n end
	check("three furrows break open, each along its own lanes", #water == 3 and off < 2, `{#water} {off}`)
	step(told + 0.44)
	check("no water stands before its burst", up(water[1]) + up(water[2]) + up(water[3]) == 0)
	step(told + 0.5)
	check("the middle one stands until it bursts", not strips[1].Parent.Dead)
	step(told + 0.6)
	check("then the lake stands open there, and the outer two wait", up(water[1]) >= 3 and up(water[2]) + up(water[3]) == 0, up(water[1]))
	step(told + 0.78)
	check("then it is gone, and the outer two still stand", strips[1].Parent.Dead == true and not strips[3].Parent.Dead and not strips[5].Parent.Dead)
	step(told + 0.95)
	check("the outer two break open too", up(water[2]) >= 3 and up(water[3]) >= 3)
	step(told + 1.2)
	check("and they go after theirs", strips[3].Parent.Dead == true and strips[5].Parent.Dead == true)
	step(told + 1.4)
	check("half a second later the lake lies flat", water[1].Dead == true and water[2].Dead == true and water[3].Dead == true)
	for _, turn in { 1, -1 } do -- a cut tears the lake up behind the blade: only where it struck, low enough to see who stands there, and from the side the blade came from
		local before, begins, jets, far, wide, tall = #made, told + 2 - turn / 2, {}, 0, 0, 0
		step(begins - 0.1)
		Ground.thrown(V3.new(0, 0, 0), V3.new(0, 0, -1), 160, 11, begins, turn, track)
		for n = before + 1, #made do
			local o = made[n]
			if o.ClassName ~= "Beam" or o.Name ~= "Split" then continue end
			local foot = o.Parent.CFrame * o.Attachment1.Position
			table.insert(jets, { Beam = o, X = foot.X })
			far, wide = math.max(far, V3.new(foot.X, 0, foot.Z).Magnitude), math.max(wide, math.abs(math.deg(math.atan2(foot.X, -foot.Z))))
			tall = math.max(tall, o.Attachment0.Position.Y - o.Attachment1.Position.Y)
		end
		check("five jets inside the blow, none taller than a player", #jets == 5 and far <= 11 and wide <= 80 and tall <= 5, `{#jets} {far} {wide} {tall}`)
		check("the first on the side the blade came from", jets[1].X * turn < 0 and jets[5].X * turn > 0)
		check("no water before the blade", up(jets[1].Beam.Parent) == 0)
		step(begins + 0.12)
		check("then all of it stands", up(jets[1].Beam.Parent) == 5)
		step(begins + 0.65)
		check("and lies flat again half a second later", jets[1].Beam.Parent.Dead == true)
	end
	local file = fs.readFile("tools/vfx/vow_pictures.py")
	local missing, like = {}, {}
	for arc, other in string.gmatch(string.match(fs.readFile("src/client/Controllers/GroundWarning.luau"), "VOW_LIKE.- = (%b{})") :: string, "%[(%d+)%] = (%d+)") do like[tonumber(arc)] = tonumber(other) end
	for _, form in { Catalog.Shen } do -- his second form keeps today's look for now (FORMS)
		for name, attack in form do
			if type(attack) == "table" and attack.Arc and not string.find(file, (like[attack.Arc] or attack.Arc) .. ": ", 1, true) then table.insert(missing, name .. " " .. attack.Arc) end
		end
	end
	check("every arc of his first form has been painted", #missing == 0, table.concat(missing, ", "))
	painted = false
end

-- A lane stands within two tenths of a second, and its lip holds just as strong with reduced flashes: the old neon fill did both.
do
	local comfort = services.ReplicatedStorage.AsurasPath.Shared.EffectsPreference
	local flash = comfort.flash
	comfort.flash = function(x) return x * 0.35 end
	for name, blow in { ["the lightning lane"] = { "LightningSpear", "Lightning" }, ["the lane of a Twin left alone"] = { "IronCharge", "Lightning+Iron" }, ["Voss's quickstep"] = { "ThunderQuickstep", nil } } :: any do
		now = 0
		local from, lit = #made, #marks
		Ground.warn({ Data = { move = blow[1], kind = "ShieldCharge", element = blow[2], radius = 30, impact = 0.8, ox = 0, oz = -20, x = 0, z = 0 } }, V3.new(0, 0, 0), entity, track)
		step(0.2)
		local lips, faint, gold = 0, 0, 0
		for i = from + 1, #made do
			local o = made[i]
			if o.ClassName ~= "Beam" or o.Name ~= "Lip" then continue end
			lips += 1
			for _, key in o.Transparency do if type(key) == "table" and key[2] and key[2] > 0.8 then faint += 1 end end
			if o.Color.R > 0.9 and o.Color.G > 0.7 then gold += 1 end
		end
		check(name .. " has its lip, in its own colour", lips > 6 and gold == lips, lips .. " " .. gold)
		check(name .. " can be read after 0.2 seconds with reduced flashes", faint == 0, faint)
		check(name .. " glows from one end to the other", #marks - lit > 24, #marks - lit)
		step(0.9); step(2)
	end
	comfort.flash = flash
end

-- Every live move that BossEffects used to ring draws here; the two shapes nobody uses, and a volley, are handed back.
local AROUND = { PerilousSweep = true, PerilousCut = true, PerilousGrab = true } -- BossAttackService
local drawn = 0
for who, list in Catalog do
	if type(list) ~= "table" or who == "Wyrm" then continue end
	for _, a in list do
		if type(a) ~= "table" or not a.Id or a.Kind == "Pattern" or a.Kind == "Breath" or a.Kind == "Barrage" then continue end
		now = 0
		local ok = Ground.warn({ Data = { move = a.Id, kind = a.Kind, motion = a.Motion, element = a.Element, radius = a.Radius, impact = a.Windup, ox = 0, oz = -20, x = 0, z = 0,
			cx = if AROUND[a.Kind] then 0 else nil, cz = if AROUND[a.Kind] then -20 else nil, yaw = 0, arc = a.Arc or (if a.Kind == "PerilousCut" then 150 else nil) } }, V3.new(0, 0, 0), entity, track)
		if ok then drawn += 1 else check(who .. " " .. a.Id .. " is drawn", false) end
		step(a.Windup - 0.01); step(a.Windup + 1)
	end
end
check("every move is drawn", drawn > 20, drawn)
check("a shape it does not know goes back to BossEffects", Ground.warn({ Data = { kind = "Pattern", radius = 4, impact = 1 } }, V3.new(0, 0, 0), entity, track) == false)
check("a volley leaves the ground alone: only its shots strike", Ground.warn({ Data = { kind = "Barrage", radius = 90, impact = 1 } }, V3.new(0, 0, 0), entity, track) == false)
now = 0
Ground.hold(V3.new(0, 0, 0), 100, 2.6, "Frost", track)
step(1.5)
check("a held hazard lasts as long as it hurts", not carriers[#carriers].Dead)
step(3)
check("and then goes", carriers[#carriers].Dead == true)
-- Drust's pounce hunts one player: the mark goes with him until it stops, then the real one lies there, round and not a lane.
do
	now = 0
	local prey, from = { Position = V3.new(4, 3, 0), Parent = true }, #made
	Ground.hunt(prey, 6, 1.2, { move = "Pounce" }, entity, track)
	local hunt = nil
	for i = from + 1, #made do if made[i].Name == "GroundHunt" then hunt = made[i] end end
	step(0.6)
	prey.Position = V3.new(-20, 3, 9)
	step(1.19)
	check("the mark goes with him", hunt ~= nil and (V3.new(hunt.CFrame.Position.X, 0, hunt.CFrame.Position.Z) - V3.new(-20, 0, 9)).Magnitude < 0.01)
	local wide = 0
	for i = from + 1, #made do local o = made[i]; if o.ClassName == "Beam" then wide = math.max(wide, o.Attachment0.CFrame.Position.Magnitude, o.Attachment1.CFrame.Position.Magnitude) end end
	check("inside the place it will strike", wide > 2 and wide <= 6, wide)
	prey.Position = V3.new(50, 3, 50)
	step(1.21)
	check("it stops where he was", (V3.new(hunt.CFrame.Position.X, 0, hunt.CFrame.Position.Z) - V3.new(-20, 0, 9)).Magnitude < 0.01)
	step(1.5)
	check("and is gone when the real one lies there", hunt.Dead == true)
	Ground.warn({ Data = { move = "Pounce", kind = "PerilousThrust", radius = 6, impact = 2, ox = -60, oz = 0, x = -20, y = 0, z = 9 } }, V3.new(-20, 0, 9), entity, track)
	local laid = carriers[#carriers]
	check("round, where it stopped, though it names where he springs from", (V3.new(laid.CFrame.Position.X, 0, laid.CFrame.Position.Z) - V3.new(-20, 0, 9)).Magnitude < 0.01)
	step(1.9); step(3.5)
end

-- What her black sun leaves: nothing is laid over its middle, the gold is gone 0.3 seconds after it stops hurting, the dark thins out later.
do
	now = 0
	local from = #made
	Ground.hold(V3.new(0, 0, 0), 32, 4, "Eclipse", track, 7.7)
	local function left(): (number, number)
		local gold, dark = 0, 0
		for i = from + 1, #made do
			local o = made[i]
			if o.ClassName ~= "Beam" then continue end
			local seen = 0
			for _, key in o.Transparency do if type(key) == "table" and key[2] then seen = math.max(seen, 1 - key[2]) end end
			if o.LightEmission > 0 then gold = math.max(gold, seen) else dark = math.max(dark, seen) end
		end
		return gold, dark
	end
	step(2)
	local close = math.huge
	for i = from + 1, #made do
		local o = made[i]
		if o.ClassName ~= "Beam" or o.Name ~= "Tear" then continue end
		local a, b = o.Attachment0.CFrame.Position, o.Attachment1.CFrame.Position
		for k = 0, 1, 0.1 do local p = a:Lerp(b, k); close = math.min(close, V3.new(p.X, 0, p.Z).Magnitude) end
	end
	check("no crack runs over the middle", close >= 7.5, close)
	local gold, dark = left()
	check("it burns gold on dark ground while it hurts", gold > 0.3 and dark > 0.3, gold .. " " .. dark)
	step(4.31)
	gold, dark = left()
	check("then the gold is gone and the dark still thins out", gold < 0.02 and dark > 0.2, gold .. " " .. dark)
	step(5.3)
	check("and it goes too", carriers[#carriers].Dead == true)
end

-- A shock wave: every break lies on the front where BossHazards measures it at that instant, none ahead, and none of it is a line.
local asked = {}
local flown = {}
env.script.Parent.CombatSurfaces.ground = function(_, at)
	table.insert(asked, { P = at, T = now })
	return { Position = V3.new(at.X, at.X * 0.3 + 2, at.Z), Normal = V3.new(-0.3, 1, 0).Unit, Material = roblox.Enum.Material.Grass, Instance = nil }
end
env.script.Parent.SpellFx.burst = function(host) return { Emit = function(_, n) table.insert(flown, { Y = host.CFrame.Position.Y + (if host.ClassName == "Part" then 0 else 0.15), X = host.CFrame.Position.X, N = n }) end } end
env.script.Parent.SpellFx.count = function(n) return n end
local stones = {}
env.script.Parent.SpellFx.boulder = function(parent, size) local p = item("Part"); p.Parent, p.Size, p.Transparency, p.FindFirstChildOfClass = parent, size, 0, function() return nil end; table.insert(stones, p); return p end
now = 10
local beams = 0
for _, o in made do if o.ClassName == "Beam" then beams += 1 end end
Ground.wave(V3.new(0, 0, 0), 60, 30, 10.5, "Iron", 7, track)
local wave = carriers[#carriers]
step(10.4)
check("nothing breaks before the wave leaves", #asked == 0 and #stones == 0)
local ahead, behind, over, high, quiet, last, sides = 0, 0, 0, 0, 0, 10.5, {}
local eye = V3.new(0, 0, 14)
for t = 10.5, 12.7, 1 / 30 do
	table.clear(asked)
	step(t)
	local front = math.min((t - 10.5) * 30, 60)
	for _, q in asked do
		local d = V3.new(q.P.X, 0, q.P.Z).Magnitude
		ahead, behind = math.max(ahead, d - front), math.max(behind, front - d)
		sides[math.floor(math.atan2(q.P.X, q.P.Z) / (math.pi / 4)) % 8] = true
		if math.abs(q.P.X) < 12 and q.P.Z > 0 then quiet, last = math.max(quiet, t - last), t end -- on the watcher's own bearing
	end
	for _, p in stones do
		if not p.CFrame or p.Transparency >= 1 then continue end
		for x = -1, 1, 2 do for y = -1, 1, 2 do for z = -1, 1, 2 do
			local q = p.CFrame * (V3.new(p.Size.X * x, p.Size.Y * y, p.Size.Z * z) / 2)
			over, high = math.max(over, V3.new(q.X, 0, q.Z).Magnitude - front), math.max(high, q.Y - (q.X * 0.3 + 2))
		end end end
	end
end
check("every break is on the server's front", ahead <= 0.01 and behind < 2, ahead .. " " .. behind)
check("no stone reaches past it", over < 0.6, over)
check("and none stands higher than a jump clears", high > 2 and high < 7, high)
check("toward the watcher something breaks at least every quarter second", quiet < 0.25, quiet)
check("it runs out on every side", #sides == 7 and sides[0] == true, #sides)
check("a few stones are used again and again", #stones > 8 and #stones <= 44, #stones)
local after = 0
for _, o in made do if o.ClassName == "Beam" then after += 1 end end
check("there is no strip in it that could close into a ring", after == beams, after - beams)
local off = 0
for _, f in flown do
	off = math.max(off, math.abs(f.Y - (f.X * 0.3 + 2)))
end
check("dirt and splits lie on the slope, not at the height of the blow", #flown > 100 and off < 1, off)
check("a wave stands until it has run its radius", not wave.Dead)
step(14.5); step(14.6)
check("and is cleared", wave.Dead == true)
-- Its boss broken off: it stops where it is and goes down, and no stone is left standing.
now = 16
local older = #stones
Ground.wave(V3.new(0, 0, 0), 60, 30, 16, "Iron", 7, track)
for t = 16, 17, 1 / 30 do step(t) end
local standing = 0
for i = older + 1, #stones do if stones[i].Transparency < 1 then standing += 1 end end
Ground.fall(carriers[#carriers], 0.2)
table.clear(asked)
for t = 17, 17.3, 1 / 30 do step(t) end
local still = 0
for i = older + 1, #stones do if stones[i].Transparency < 1 then still += 1 end end
check("a wave whose boss is broken off stops breaking and is down in a fifth of a second", standing > 3 and #asked == 0 and still == 0, standing .. " " .. #asked .. " " .. still)
step(19.5)
check("and clears", carriers[#carriers].Dead == true)
now = 20
Ground.wave(V3.new(0, 0, 0), 60, 30, 20, "Iron", 7, track)
carriers[#carriers].Parent = nil -- cancelled (BossEffects.clear destroys what it tracks)
step(20.1)
check("a cancelled wave stops", carriers[#carriers].Dead == true)
-- An attack broken off (BossHazardCancel: a broken stance, a flinch, a finisher) takes its mark with it: BossEffects destroys what the
-- boss had registered, and every mark is registered to the boss whose cue drew it.
now = 26
Ground.warn({ Data = { move = "HesitantMoon", kind = "PerilousCut", radius = 14, impact = 28, ox = 0, oz = -20, x = 0, z = 0, cx = 0, cz = -4, yaw = 0, arc = 140 } }, V3.new(0, 0, 0), entity, track)
step(26.5)
carriers[#carriers].Parent = nil
step(26.6)
check("a mark taken away with its attack is gone at once, long before the blow", carriers[#carriers].Dead == true)
local effects = string.gsub(fs.readFile("src/client/Controllers/BossEffects.luau"), "\r\n", "\n")
check("every mark belongs to the boss who drew it, and goes when his attack is broken off", string.find(effects, "local function own(part: Part) trackArea(part, cue.Source) end", 1, true) ~= nil
	and string.find(effects, "ground.warn(cue, origin, entity, own)", 1, true) ~= nil and string.find(effects, 'elseif cue.Kind == "BossHazardCancel" then\n		Effects.clear(cue.Source)', 1, true) ~= nil)
-- What a cut or a wing throws up breaks the same way, only over the fan it covers: 2 radians wide, starting 4 studs out, facing -Z.
local had = #stones
for n, element in { "Water", "Gust", "Blood" } do
	local begun = 20 + n * 10
	now = begun
	table.clear(asked)
	Ground.wave(V3.new(0, 0, 0), 16, 20, begun, element, 5.5, track, { Facing = V3.new(0, 0, -1), Width = 2, From = 4 })
	wave = carriers[#carriers]
	local wrong, wide = 0, 0
	for t = begun, begun + 0.7, 1 / 30 do
		table.clear(asked)
		step(t)
		for _, q in asked do
			local d, a = V3.new(q.P.X, 0, q.P.Z).Magnitude, math.atan2(q.P.X, -q.P.Z)
			wide = math.max(wide, math.abs(a))
			if d > math.min(4 + (t - begun) * 20, 16) + 0.01 or d < 3.99 or math.abs(a) > 1.001 then wrong += 1 end
		end
	end
	check(element .. " thrown by a cut keeps to its front and its fan, out to both sides", wrong == 0 and wide > 0.7, wrong .. " " .. wide)
	step(begun + 3); step(begun + 3.1)
	check(element .. " clears", wave.Dead == true)
end
check("none of them throws stones", #stones == had, #stones - had)

local open = 0
for _, b in beats do if not b.Off then open += 1 end end
check("no loop is left running", open == 0, open)
check("the module is in the place", string.find(fs.readFile("default.project.json"), "src/client/Controllers/GroundWarning.luau", 1, true))

print(string.format("ground warning: %d passed, %d failed", passed, failed))
if failed > 0 then error("ground warning failed") end
