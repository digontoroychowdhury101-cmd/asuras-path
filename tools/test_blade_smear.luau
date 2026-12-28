--!nonstrict
-- The blade smear's shape: its tip's side runs where the blade's tip ran, it never covers more than a third of a circle, its back end
-- is eaten first, it is gone 0.12 s after the blade stops and within two pictures of a clash, and nothing hangs before the camera. The real BladeSmear on Lune's datatypes. How it looks is
-- for tools/qa/vfx_preview/swings.luau and Studio.
local roblox = require("@lune/roblox")
local Scene = require("./rig_scene")
local V3, CF = roblox.Vector3, roblox.CFrame
local passed, failed = 0, 0
local function check(name: string, ok: any, note: any?) if ok then passed += 1 else failed += 1; print("FAIL " .. name .. " " .. tostring(note or "")) end end

local attributes = {}
local services = { Workspace = { GetAttribute = function(_, k) return attributes[k] end } }
local made = {}
local function item(class)
	local o = { ClassName = class, Emitted = 0, Emit = function(self, n) self.Emitted += n end }
	if class == "Attachment" then
		setmetatable(o, { __index = function(self, k) return if k == "WorldPosition" and rawget(self, "WorldCFrame") then self.WorldCFrame.Position else nil end })
	end
	table.insert(made, o)
	return o
end
local pictures, asked = false, {}
local Smear = Scene.load("src/client/Controllers/BladeSmear.luau", { script = { Parent = { SpellFx = "SpellFx" } }, require = function() return { TEX = { Streak = "streak" }, arrived = function(id) asked[id] = true; return pictures end, named = function(switch, who, form) return switch == "AsuraNewSwingLooks" and who == "GrandmasterShen" and form ~= 2 end } end, game = { GetService = function(_, n) return services[n] end }, Instance = { new = item },
	Vector3 = V3, CFrame = CF, Vector2 = roblox.Vector2, NumberRange = roblox.NumberRange, NumberSequenceKeypoint = roblox.NumberSequenceKeypoint, Color3 = roblox.Color3, Enum = roblox.Enum, NumberSequence = { new = function(a, b) return { a, b or a } end }, ColorSequence = { new = function(c) return c end } })
local look = { Edge = roblox.Color3.new(1, 1, 1), Body = roblox.Color3.new(1, 1, 1) }

check("the streak is fetched as the game starts, all switches off, and none of the new pictures", asked.streak and next(asked, "streak") == nil and next(asked) == "streak")
check("today's look is the default", Smear.on() == false)
attributes.AsuraNewSwingLooks = true
check("without its pictures today's trail stays", Smear.on() == false)
pictures = true
check("the switch turns it on", Smear.on() == true)
local function fighter(who, form) return { GetAttribute = function(_, k) return if k == "AsuraEncounter" then who elseif k == "AsuraBossPhase" then form else nil end } end
attributes.AsuraNewSwingLooks = "GrandmasterShen"
check("naming him it is his in his first form, and nobody else's", Smear.on(fighter("GrandmasterShen", 1)) and not Smear.on(fighter("GrandmasterShen", 2)) and not Smear.on(fighter("Other", 1)) and not Smear.on(fighter()) and not Smear.on())
attributes.AsuraNewSwingLooks = true

-- A blade of 3.5 pointing at the middle runs `degrees` round a circle of radius 5, a place every 45 degrees.
local function sweep(options, degrees: number?)
	local s = Smear.new({}, options or look)
	for a = 0, degrees or 90, 45 do
		local r = math.rad(a)
		s:add(V3.new(math.cos(r) * 5, 3, math.sin(r) * 5), V3.new(math.cos(r) * 1.5, 3, math.sin(r) * 1.5))
	end
	return s
end
local function body(s) return s.Strips[1] end
local function flat(p) return V3.new(p.X, 0, p.Z) end
local function shown(s) local n = 0; for _, strip in s.Strips do if strip.Beam.Enabled then n += 1 end end; return n end

local s = sweep()
check("it lives while it is fresh", s:step(1 / 60) == true and shown(s) == #s.Strips, shown(s))
local worst, head = 0, 0
do -- the strip's middle line, less half its width, is the side of the tip
	local strip = body(s)
	local a, b, w = strip.A.WorldCFrame, strip.B.WorldCFrame, strip.Beam.Width1
	local p0, p3 = a.Position, b.Position
	local p1, p2 = p0 + a.RightVector * strip.Beam.CurveSize0, p3 - b.RightVector * strip.Beam.CurveSize1
	for n = 3, 10 do
		local t = n / 10
		local at = p0 * (1 - t) ^ 3 + p1 * (3 * t * (1 - t) ^ 2) + p2 * (3 * t * t * (1 - t)) + p3 * t ^ 3
		local side = a.UpVector:Lerp(b.UpVector, t).Unit
		local over = flat(at - side * w / 2).Magnitude - 5
		worst = math.max(worst, over)
		if n == 10 then head = math.abs(over) end
	end
end
check("no part of it lies further out than the tip ran", worst < 0.45, worst)
check("and at its head it is where the tip is; its back end drifts in towards the hilt", head < 0.45, head)
do -- a short blade cuts past its own tip, as far as it hits; from behind nobody saw a dagger's cut
	local d = Smear.new({}, look)
	d:add(V3.new(1.8, 0, 0), V3.zero); d:add(V3.new(0, 0, 1.8), V3.zero)
	check("a dagger's stroke reaches past its point", math.abs(d.Places[1].Tip.Magnitude - 2.92) < 0.01, d.Places[1].Tip.Magnitude)
end
check("a heavy cut is broader", (function() local h = sweep({ Edge = look.Edge, Body = look.Body, Heavy = true }); h:step(1 / 60); return body(h).Beam.Width1 > body(s).Beam.Width1 end)())

local whole = sweep(nil, 315)
whole:step(1 / 60)
for _, strip in whole.Strips do
	local a, b = flat(strip.A.WorldCFrame.RightVector).Unit, flat(strip.B.WorldCFrame.RightVector).Unit
	check("a full circle is never drawn as one", math.deg(math.acos(math.clamp(a:Dot(b), -1, 1))) < 125, a:Dot(b))
	check("and what is drawn lies behind the blade", (strip.B.WorldCFrame.Position - whole.Places[#whole.Places].Tip).Magnitude < 4)
end

local before = body(s).A.WorldCFrame.Position
s:step(0.06)
check("the back end runs after the blade", (body(s).A.WorldCFrame.Position - body(s).B.WorldCFrame.Position).Magnitude < (before - body(s).B.WorldCFrame.Position).Magnitude - 0.5)
check("and it is torn further", body(s).Stage > 1, body(s).Stage)
check("nothing is left 0.12 s after the blade stops", s:step(0.06) == false and shown(s) == 0)

local met, far = sweep(), sweep()
met:step(1 / 60); far:step(1 / 60)
for _, p in far.Places do p.Tip += V3.new(60, 0, 0) end
Smear.clash(V3.new(0, 3, 5))
met:add(V3.new(-5, 3, -1), V3.new(-2, 3, 0)) -- the blade runs on behind the parry
check("a clash ends it within two pictures", met:step(2 / 60) == false)
check("and leaves a stroke elsewhere alone", far:step(2 / 60) == true)

local cut = sweep() -- a struck body asks which way the blade ran over it
cut:step(1 / 60)
local tip, back = cut.Places[#cut.Places].Tip, cut.Places[#cut.Places - 1].Tip
local ran = Smear.way(tip + V3.new(0, 0, 1))
check("the blade's way over a struck body", ran ~= nil and math.abs(ran.Magnitude - 1) < 1e-3 and ran:Dot((tip - back).Unit) > 0.9, ran)
for _, fps in { 30, 60 } do -- a cut that comes over the top and falls to the left while it runs at the player: to the left it is, though a moment ago it still rose to the right
	for phase = 0, 3 do
		local over = Smear.new({}, look)
		for n = 6, 0, -1 do
			local t = -(n + phase / 4) / fps
			local p = V3.new(3 - 700 * (t + 0.03 + 1 / fps) ^ 2, 9.5 - 200 * t * t, 110 * t)
			over:step(1 / fps)
			over:add(p + V3.new(fps * 9, 0, phase * 90), p + V3.new(fps * 9 - 1, -2, phase * 90))
		end
		local way = Smear.way(over.Places[#over.Places].Tip)
		check(`a cut over the top is known to fall left, {fps} a second, {phase}`, way ~= nil and way.X < -0.1, way)
	end
end
for _, fps in { 30, 60 } do -- a wide cut has swept past him to the right and runs back round its owner as the hurt comes: over his body it ran to the right
	local wide = Smear.new({}, look)
	for t = -0.1, 0.021, 1 / fps do
		local turn = math.rad(-130 + 1500 * (t + 0.1))
		local p = V3.new(6 * math.cos(turn), 4, -900 * fps - 6 * math.sin(turn))
		wide:step(1 / fps)
		wide:add(p, p * V3.new(0.6, 1, 1) + V3.new(0, 0, 0.4 * 6 * math.sin(turn)))
	end
	local way = Smear.way(V3.new(0.2, 4, -900 * fps + 6.1))
	check(`a cut that has gone past ran to the right over him, {fps} a second`, way ~= nil and way.X > 0.8, way)
end
check("no way for a body no blade is near", Smear.way(tip + V3.new(0, 0, 200)) == nil)

services.Workspace.CurrentCamera = { CFrame = CF.new(0, 3, 6) }
local near = sweep(nil, 180)
near:step(1 / 60)
local wide = 0
for _, strip in near.Strips do
	for _, at in { strip.A, strip.B } do
		if strip.Beam.Enabled and (at.WorldCFrame.Position - V3.new(0, 3, 6)).Magnitude < 3.5 then wide += 1 end
	end
end
check("nothing hangs before the camera", wide == 0, wide)
services.Workspace.CurrentCamera = nil

local function pierced(heavy) -- a thrust's air: how much, and which way it goes
	local w = Smear.new({}, { Edge = look.Edge, Body = look.Body, Heavy = heavy })
	w:pierce(V3.new(0, 3, -7), V3.new(0, 3, -2))
	local n = 0
	for _, e in w.Torn do n += e.Emitted end
	w:step(1 / 60)
	return n, w.Shed.WorldCFrame, w
end
local loose, at, stab = pierced(true)
check("a heavy thrust tears air loose", loose > 0, loose)
check("and it goes on along the blade", at.LookVector.Z < -0.999 and at.Position.Z < -5, at)
check("its strips lie along the blade and close on the point", shown(stab) > 0 and body(stab).B.WorldCFrame.Position.Z < -6 and math.abs(body(stab).B.WorldCFrame.RightVector.Z) > 0.99)
local still = Smear.new({}, look)
for _ = 1, 5 do still:add(V3.new(1, 0, 0), V3.new(0, 0, 0)) end
check("a blade that does not move leaves one place and no strip", #still.Places == 1 and still:step(1 / 60) == true and shown(still) == 0)

print(string.format("blade smear: %d passed, %d failed", passed, failed))
if failed > 0 then error("blade smear failed") end
