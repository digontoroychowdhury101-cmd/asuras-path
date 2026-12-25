--!nonstrict
-- The Twins' three lanes (TwinLanes): for every charge, distance and wind-up the marks stay on the ground that is struck, stand early enough,
-- reach the far end as the blow lands, leave nothing behind, and no strip is shown before its picture has come. How it looks is for
-- tools/qa/vfx_preview/warnings.luau and Studio.
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local Scene = require("./rig_scene")
local V3, CF = roblox.Vector3, roblox.CFrame
local passed, failed = 0, 0
local function check(name: string, ok: any, note: any?) if ok then passed += 1 else failed += 1; print("FAIL " .. name .. " " .. tostring(note or "")) end end

local now, beats, made, marks, bursts, come = 0, {}, {}, {}, {}, true
local function item(class)
	local o = { ClassName = class }
	function o.Destroy() o.Dead = true; rawset(o, "Parent", nil) end
	function o.FindFirstChildOfClass() return nil end
	setmetatable(o, { __index = function(self, k) return if k == "Position" and rawget(self, "CFrame") then self.CFrame.Position else nil end })
	table.insert(made, o)
	return o
end
local comfort = { reduced = function() return false end, flash = function(x) return x end, MinRecut = 0.35, MinRamp = 0.35 }
local services = { RunService = { Heartbeat = { Connect = function(_, fn) local link = { Fn = fn }; function link.Disconnect() link.Off = true end; table.insert(beats, link); return link end } },
	Workspace = { GetServerTimeNow = function() return now end, CurrentCamera = {} },
	ReplicatedStorage = { AsurasPath = { Shared = { EffectsPreference = comfort } } } }
local env = { game = { GetService = function(_, n) return services[n] end }, Instance = { new = item }, Vector3 = V3, CFrame = CF, Color3 = roblox.Color3, Enum = roblox.Enum,
	Random = { new = function(seed) math.randomseed(seed); return { NextNumber = function(_, a, b) return (a or 0) + math.random() * ((b or 1) - (a or 0)) end, NextInteger = function(_, a, b) return math.random(a, b) end } end },
	NumberSequence = { new = function(a) return { Value = a } end }, ColorSequence = { new = function(c) return c end },
	script = { Parent = {
		CombatSurfaces = { ground = function() return nil end },
		SpellFx = { HOT = {}, TEX = { Spark = "p", Smoke = "s", Crack = "c", CrackGlow = "h", Streak = "k", Glow = "g", Bolt = { "1", "2", "3" } },
			seq = function(p)
				for i, k in p do assert(k[1] >= 0 and k[1] <= 1 and (i == 1 or k[1] > p[i - 1][1]), "keys do not rise") end
				assert(p[1][1] == 0 and p[#p][1] == 1, "keys do not run from 0 to 1")
				return p
			end,
			count = function(n) return n end, arrived = function() return come end,
			flatUnit = function(v, fallback) local d = V3.new(v.X, 0, v.Z); return if d.Magnitude > 1e-3 then d.Unit else fallback end,
			burst = function(host, n, props) local e = { Host = host, N = n, Props = props }; table.insert(bursts, e); return e end,
			boulder = function(_, size) local p = item("Part"); p.Stone, p.Size = true, size; return p end,
			mark = function(host, picture, colour) local m = { Host = host, Picture = picture, Colour = colour, At = now }; table.insert(marks, m); return m end } } } }
local Lanes = Scene.load("src/client/Controllers/TwinLanes.luau", env)

-- The true edge, as GroundWarning.capsule gives it: a half circle at each end, straight sides between.
local REACH = 5
local function capsule(length)
	local out = {}
	local function round(z, from)
		for i = 0, 3 do
			local function joint(a) local n = V3.new(math.sin(a), 0, -math.cos(a)); return { P = V3.new(0, 0, z) + n * REACH, T = V3.new(math.cos(a), 0, math.sin(a)), N = n } end
			table.insert(out, { A = joint(from + math.pi * i / 4), B = joint(from + math.pi * (i + 1) / 4), Pull = 2, Round = REACH })
		end
	end
	round(-length, -math.pi / 2); round(0, math.pi / 2)
	if length > 0.5 then
		for _, s in { -1, 1 } do
			local n = math.max(1, math.ceil(length / 6))
			for i = 1, n do
				table.insert(out, { A = { P = V3.new(s * REACH, 0, -length * (i - 1) / n), T = V3.new(0, 0, -1), N = V3.new(s, 0, 0) }, B = { P = V3.new(s * REACH, 0, -length * i / n), T = V3.new(0, 0, -1), N = V3.new(s, 0, 0) }, Pull = 2 })
			end
		end
	end
	return out
end
local function outside(p, length) -- how far past the struck ground
	local z = math.clamp(p.Z, -length, 0)
	return V3.new(p.X, 0, p.Z - z).Magnitude - REACH
end
local function finite(v) return v.X == v.X and v.Y == v.Y and v.Z == v.Z and math.abs(v.X) + math.abs(v.Y) + math.abs(v.Z) < 1e5 end
local function step(t) now = t; for _, b in beats do if not b.Off then b.Fn(1 / 60) end end end

check("it takes the Twins' three charges and nothing else", Lanes.handles("LightningSpear") and Lanes.handles("ThunderQuickstep") and Lanes.handles("IronCharge") and not Lanes.handles("RidgeMaw") and not Lanes.handles(nil))
for move, wind in { LightningSpear = 0.7, ThunderQuickstep = 1, IronCharge = 1.5 } do
	for _, length in { 0, 3, 11, 28 } do
		local name = string.format("%s over %d studs", move, length)
		table.clear(made); table.clear(marks); table.clear(bursts); table.clear(beats)
		now = 10
		local tracked = {}
		local root = Lanes.draw(move, CF.new(0, 0, 0), capsule(length), length, REACH, 10 + wind, function(p) table.insert(tracked, p) end)
		check(name .. " is tracked, so a broken-off charge clears it", tracked[1] == root)
		step(10.13)
		local rim, far, near = 0, 0, 0
		for _, o in made do
			if o.ClassName == "Beam" and o.Name == "Rim" and o.LightEmission == 1 and o.Transparency.Value < 0.5 then
				rim += 1
				if o.Attachment1.CFrame.Position.Z < -length - 2 then far += 1 end
				if o.Attachment0.CFrame.Position.Z > 2 then near += 1 end
			end
		end
		check(name .. " shows its edge after an eighth of a second, both ends of it", rim >= (if length == 0 then 8 else 10) and far >= 2 and near >= 2, rim .. " " .. far .. " " .. near)
		for t = 10.15, 10 + wind - 0.01, 1 / 60 do step(t) end
		step(10 + wind - 0.005)
		local worst, sound, reached = 0, true, 0
		for _, o in made do
			if o.ClassName ~= "Beam" then continue end
			if o.Transparency.Value >= 1 then continue end
			for _, a in { o.Attachment0, o.Attachment1 } do
				local p = a.CFrame.Position
				if not finite(p) then sound = false end
				worst = math.max(worst, outside(p, length))
				if not (o.Name == "Rim") then reached = math.min(reached, p.Z) end
			end
			check(name .. " has a clear strip", o.Transparency.Value >= 0 and o.Transparency.Value <= 1, o.Transparency.Value)
		end
		check(name .. " has no lost place", sound)
		check(name .. " stays on the struck ground", worst <= 0.35, worst)
		if length >= 11 then check(name .. " has come to the far end as it lands", reached < -length - 1, reached) end
		local wide = 0
		for _, m in marks do if m.Colour.R + m.Colour.G > 0.4 then wide = math.max(wide, outside(m.Host.Position, length)) end end
		check(name .. " glows only where it strikes", wide <= 0, wide)
		local up = 0
		for _, o in made do if o.Stone and o.Transparency == 0 then up += 1 end end
		check(name .. (if move == "IronCharge" then " throws up clods" else " throws up none"), if move == "IronCharge" then up >= 6 else up == 0, up)
		step(10 + wind + 0.2)
		check(name .. " is still clearing after the blow", not root.Dead)
		step(10 + wind + 0.31)
		check(name .. " leaves nothing behind", root.Dead == true and beats[1].Off == true)
	end
end
come = false
table.clear(made); table.clear(beats); now = 50
Lanes.draw("LightningSpear", CF.new(0, 0, 0), capsule(12), 12, REACH, 50.8, function() end)
step(50.5)
local boards = 0
for _, o in made do if o.ClassName == "Beam" and type(o.Transparency) == "table" and o.Transparency.Value < 1 then boards += 1 end end
check("no strip is shown before its picture has come", boards == 0, boards)
local project = fs.readFile("default.project.json")
check("it is mapped into the place", string.find(project, "src/client/Controllers/TwinLanes.luau", 1, true) ~= nil)
print(string.format("%s twin lanes: %d passed, %d failed", if failed == 0 then "PASS" else "FAIL", passed, failed))
if failed > 0 then error("twin lanes regression failed") end
