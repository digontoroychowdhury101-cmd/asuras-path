--!nonstrict
-- The blade smear's shape: its line lies on the blade's tip, three samples of a cut bend like the circle they lie on, a
-- thrust sweeps no sheet, and nothing is left after its life. The real BladeSmear on Lune's datatypes. How it looks is
-- for tools/qa/vfx_preview/swings.luau and Studio.
local roblox = require("@lune/roblox")
local Scene = require("./rig_scene")
local V3, CF = roblox.Vector3, roblox.CFrame
local passed, failed = 0, 0
local function check(name: string, ok: any, note: any?) if ok then passed += 1 else failed += 1; print("FAIL " .. name .. " " .. tostring(note or "")) end end

local attributes = {}
local services = { Workspace = { GetAttribute = function(_, k) return attributes[k] end }, ContentProvider = {} }
local made = {}
local function item(class)
	local o = { ClassName = class, Emitted = 0, Emit = function(self, n) self.Emitted += n end }
	if class == "Attachment" then
		setmetatable(o, { __index = function(self, k) return if k == "WorldPosition" and rawget(self, "WorldCFrame") then self.WorldCFrame.Position else nil end })
	end
	table.insert(made, o)
	return o
end
local Smear = Scene.load("src/client/Controllers/BladeSmear.luau", { game = { GetService = function(_, n) return services[n] end }, Instance = { new = item },
	Vector3 = V3, CFrame = CF, Vector2 = roblox.Vector2, NumberRange = roblox.NumberRange, NumberSequenceKeypoint = roblox.NumberSequenceKeypoint, Color3 = roblox.Color3, Enum = roblox.Enum, NumberSequence = { new = function(a, b) return { a, b or a } end }, ColorSequence = { new = function(c) return c end } })
local look = { Edge = roblox.Color3.new(1, 1, 1), Body = roblox.Color3.new(1, 1, 1) }

check("today's look is the default", Smear.on() == false)
attributes.AsuraNewSwingLooks = true
check("the switch turns it on", Smear.on() == true)

-- A flat quarter circle of radius 5 in three samples, a blade of 3 pointing at the middle.
local function sweep(options)
	local s = Smear.new({}, options or look)
	for i = 0, 2 do
		local a = math.rad(i * 45)
		s:add(V3.new(math.cos(a) * 5, 3, math.sin(a) * 5), V3.new(math.cos(a) * 2, 3, math.sin(a) * 2))
	end
	return s
end
local s = sweep()
check("it lives while it is fresh", s:step(1 / 60) == true)
local worst, off = 0, 0
for i = 2, 3 do
	local beam = s.Places[i].LineBeam
	local a, b = beam.Attachment0.WorldCFrame, beam.Attachment1.WorldCFrame
	local p0, p3 = a.Position, b.Position
	local p1, p2 = p0 + a.RightVector * beam.CurveSize0, p3 - b.RightVector * beam.CurveSize1
	for n = 0, 10 do
		local t = n / 10
		local at = p0 * (1 - t) ^ 3 + p1 * (3 * t * (1 - t) ^ 2) + p2 * (3 * t * t * (1 - t)) + p3 * t ^ 3
		worst = math.max(worst, math.abs(V3.new(at.X, 0, at.Z).Magnitude - 5))
	end
	off = math.max(off, (p3 - s.Places[i].Tip).Magnitude)
end
check("the line stands on the tip's own places", off < 1e-4, off)
check("between them it bends with the cut", worst < 0.25, worst) -- a straight piece is 0.38 off
local mid = s.Places[2]
check("the sheet lies in the plane of the cut", math.abs(mid.Sheet.WorldCFrame.UpVector.Y) < 1e-3 and math.abs(mid.Sheet.WorldCFrame.RightVector.Y) < 1e-3)
check("and reaches inward from the tip", V3.new(mid.Sheet.WorldPosition.X, 0, mid.Sheet.WorldPosition.Z).Magnitude < 5 - mid.Width * 0.4 and mid.Width > 1, mid.Width)
check("both ends are drawn to a point", s.Places[1].Width < 0.01 and s.Places[3].Width < 0.01)
check("a heavy cut is broader", (function() local h = sweep({ Edge = look.Edge, Body = look.Body, Heavy = true }); h:step(1 / 60); return h.Places[2].Width > mid.Width end)())
check("it holds still when its fighter's clip does", (function() local w = mid.Width; s:step(0); return mid.Width == w end)())
check("nothing is left after its life", s:step(1) == false and mid.Width == 0 and s.Places[3].SheetBeam.Transparency[1] == 1)

local thrust = Smear.new({}, look)
for i = 0, 3 do thrust:add(V3.new(0, 3, -2 - i), V3.new(0, 3, 0)) end
thrust:step(1 / 60)
check("a thrust is a needle with no sheet", thrust.Places[2].Width < 1e-3 and thrust.Places[2].Thin > 0.1, thrust.Places[2].Thin)
local function pierced(heavy) -- a thrust's air: how much, and which way it goes
	local w = Smear.new({}, { Edge = look.Edge, Body = look.Body, Heavy = heavy })
	w:pierce(V3.new(0, 3, -7), V3.new(0, 3, -2))
	local n = 0
	for _, e in w.Torn do n += e.Emitted end
	return n, w.Shed.WorldCFrame
end
local light, at = pierced(false)
check("a thrust drives air off its point, a heavy one more", light > 0 and pierced(true) > light, light)
check("and it goes on along the blade", at.LookVector.Z < -0.999 and at.Position.Z < -5, at)
local still = Smear.new({}, look)
for _ = 1, 5 do still:add(V3.new(1, 0, 0), V3.new(0, 0, 0)) end
check("a blade that does not move leaves one place and no strip", #still.Places == 1 and still:step(1 / 60) == true)

print(string.format("blade smear: %d passed, %d failed", passed, failed))
if failed > 0 then error("blade smear failed") end
