--!nonstrict
-- Sparks of a parry: they fall, go out on water, skip on stone, stop at a limit, and leave nothing running; the white point is no bigger
-- than a fist, never lies level and is gone after two pictures. How it looks is for tools/qa/vfx_preview/hits.luau and Studio.
local roblox = require("@lune/roblox")
local Scene = require("./rig_scene")
local V3, CF = roblox.Vector3, roblox.CFrame
local passed, failed = 0, 0
local function check(name: string, ok: any, note: any?) if ok then passed += 1 else failed += 1; print("FAIL " .. name .. " " .. tostring(note or "")) end end

local beat, flash, calm, spans, later, gone = nil, true, false, {}, {}, 0
local parts = {}
local function item(class)
	local o = { ClassName = class, Clear = function() end, Destroy = function() gone += 1 end }
	if class == "Part" then table.insert(parts, o) end
	return o
end
local comfort = { reduced = function() return calm end, mayFlash = function() return flash end, flash = function(x) return x end }
local fx = { TEX = { Streak = "streak" }, arrived = function() return true end,
	strip = function() return { A = item("Attachment"), B = item("Attachment"), Beam = item("Beam") } end,
	span = function(_, from, to, w0) table.insert(spans, { from, to, w0 }) end, show = function() end }
local run = { Heartbeat = { Connect = function(_, fn) beat = fn; return { Disconnect = function() beat = nil end } end } }
local services = { Workspace = { CurrentCamera = { CFrame = CF.new(0, 4, 12) } }, RunService = run, ReplicatedStorage = { AsurasPath = { Shared = { EffectsPreference = comfort } } } }
local Sparks = Scene.load("src/client/Controllers/SteelSparks.luau", { script = { Parent = { SpellFx = fx } }, require = function(m) return m end, game = { GetService = function(_, n) return services[n] end },
	Instance = { new = item }, task = { delay = function(s, fn) table.insert(later, { s, fn }) end },
	Vector3 = V3, NumberSequenceKeypoint = roblox.NumberSequenceKeypoint, Color3 = roblox.Color3, NumberSequence = roblox.NumberSequence, ColorSequence = roblox.ColorSequence })

local at, way = V3.new(0, 4, 0), V3.new(1, 0.5, 0).Unit
local function flying() local n = 0; for _, p in parts do if p.Parent then n += 1 end end; return n end
local function past(seconds) for _ = 1, seconds * 60 do if beat then beat(1 / 60) end end end
Sparks.throw(at, way, 46, 34, 1.4, 0, true)
check("they fly", flying() == 46 and beat ~= nil, flying())
local along = 0
past(0.05)
for _, p in parts do if (p.Position - at):Dot(way) > 0 then along += 1 end end
check("nearly all leave the way the blades slide", along >= 38, along)
past(1.4)
check("all are out within a second and a half, those of a burst too, and nothing runs on", flying() == 0 and beat == nil, flying())
Sparks.throw(V3.new(0, 0.5, 0), V3.new(0, -1, 0), 30, 40, 0, 0, true)
past(0.05)
check("on water they go out at once", flying() < 12, flying())
past(1)
Sparks.throw(V3.new(0, 0.5, 0), V3.new(0, -1, 0), 30, 40, 0, 0, false)
past(0.05)
check("off stone they skip", flying() > 20, flying())
for _, p in parts do if p.Parent then check("never through the floor", p.Position.Y >= 0, p.Position.Y) end end
for _ = 1, 9 do Sparks.throw(at, way, 46, 34, 1.4) end
check("never more than 110 at once", flying() <= 110, flying())
Sparks.quench(0.04)
past(0.06)
check("a blow that was no parry puts them out", flying() == 0, flying())
calm = true
Sparks.throw(at, way, 46, 34, 1.4)
check("half of them with reduced flashes", flying() == 23, flying())
calm = false

for _ = 1, 40 do Sparks.core({}, at, way) end
local long, level = 0, 0
for _, s in spans do
	long = math.max(long, (s[1] - at).Magnitude, (s[2] - at).Magnitude)
	local dir = (s[2] - s[1]).Unit
	if math.abs(dir.Y) < 0.1 then level += 1 end
end
check("the white point stays about a fist", long < 1.2, long)
check("no stroke of it lies level", level == 0, level)
check("it is gone after two pictures", #later == 40 and later[1][1] < 0.04)
for _, l in later do l[2]() end
check("and leaves nothing behind", gone == #spans * 3, gone)
flash, spans = false, {}
Sparks.core({}, at, way)
check("none with three flashes in this second already", #spans == 0)

print(string.format("steel sparks: %d passed, %d failed", passed, failed))
if failed > 0 then error("steel sparks failed") end
