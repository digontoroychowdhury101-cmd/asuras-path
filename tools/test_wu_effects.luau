--!strict
local Roblox = require("@lune/roblox")
local Scene = require("./rig_scene")
local Catalog = require("../src/shared/BossAttackCatalog")
local V3 = Roblox.Vector3

local camera = Roblox.Instance.new("Camera")
camera.CFrame = Roblox.CFrame.new(0, 9, 24)
local now = 0
local lifetimes: { [any]: number } = {}
local frames: { (number) -> () } = {}
local arena = V3.new(40, 5, -80)
local hudWorkspace = { CurrentCamera = camera, GetServerTimeNow = function() return now end }
local services = {
	Debris = { AddItem = function(_, item, lifetime) lifetimes[item] = lifetime end },
	RunService = { RenderStepped = {
		Connect = function(_, update)
			table.insert(frames, update)
			return { Disconnect = function() end }
		end,
	} },
	TweenService = { Create = function() return { Play = function() end } end },
	ReplicatedStorage = { AsurasPath = { Shared = {
		BossAttackCatalog = Catalog,
		EffectsPreference = { flash = function(strength) return strength * 0.35 end, reduced = function() return false end },
		PresentationAssets = { Textures = {} }, -- SpellFx names a few of its pictures there
		WorldDefinitions = { Bosses = { SovereignWu = { Arena = { Center = arena } } } },
	} } },
}
local gameStub = { GetService = function(_, name) return (services :: any)[name] end }
local Wu = Scene.load("src/client/Controllers/WuEffects.luau", {
	game = gameStub, workspace = hudWorkspace, os = { clock = function() return now end },
	NumberSequence = Roblox.NumberSequence, NumberRange = Roblox.NumberRange,
	ColorSequence = Roblox.ColorSequence, ColorSequenceKeypoint = Roblox.ColorSequenceKeypoint,
})
local moduleStub = { IsA = function(_, class) return class == "ModuleScript" end }
local Effects = Scene.load("src/client/Controllers/BossEffects.luau", {
	game = gameStub, workspace = hudWorkspace, TweenInfo = { new = function() return {} end },
	script = { Parent = { WorldStateController = {}, FindFirstChild = function(_, name) return if name == "WuEffects" then moduleStub else nil end } },
	require = function(module) return if module == moduleStub then Wu else module end,
})

local passed, failed = 0, 0
local function check(name: string, condition: any, note: any?)
	if condition then passed += 1
	else failed += 1; print("FAIL " .. name .. " " .. tostring(note or "")) end
end

local function near(a: number, b: number): boolean
	return math.abs(a - b) < 1e-5
end

local center, radius = V3.new(2, 4, -9), 27
local forward = V3.new(3, 7, -4)
local flatForward = V3.new(3, 0, -4).Unit
local points = Wu.pentagon(center, radius, forward)
check("pentagon has five points", #points == 5)
check("the first point faces Wu's forward", (points[1] - center - flatForward * radius).Magnitude < 1e-5)
for i, point in points do
	local offset, nextOffset = point - center, points[i % 5 + 1] - center
	check(`point {i} is on the floor circle`, offset.Y == 0 and near(offset.Magnitude, radius))
	check(`point {i} is 72 degrees from the next`, near(offset.Unit:Dot(nextOffset.Unit), math.cos(math.rad(72))))
end

local disc, rim, accretion = Wu.lensRadii(18)
check("lens disc radius is 35 percent of the hazard radius", near(disc, 18 * 0.35))
check("lens disc and accretion are inside the full hazard radius", disc < accretion and accretion < rim and rim == 18)
check("the lens holds through the hazard and collapses in 0.3 seconds",
	Wu.collapseScale(-1) == 1 and near(Wu.collapseScale(0.15), 0.5) and Wu.collapseScale(0.30) == 0)
check("the draw curve clamps and eases", Wu.drawProgress(-1) == 0 and Wu.drawProgress(2) == 1
	and near(Wu.drawProgress(0.25), 0.15625))
-- Hester's blink cue timings (Wu session and Combat 808d1469, 10 Dec 2026).
check("the gather runs to the cue's at, falls back to 0.5 s, and is never longer",
	Wu.BlinkGather == 0.5 and near(Wu.gatherHold(10.5, 10, 10), 0.5) and near(Wu.gatherHold(nil, 10, 10.2), 0.3)
	and near(Wu.gatherHold(12, 10, 10), 0.5) and Wu.gatherHold(10.5, 10, 11) == 0)
local d0, s0 = Wu.gatherBeats(0.1, 0.5)
local d1, s1 = Wu.gatherBeats(0.2, 0.5)
local d2, s2 = Wu.gatherBeats(0.5, 0.5)
check("the dark draws in over 0.2 s, then parts along her hands until the vanish",
	near(d0, 0.5) and s0 == 0 and d1 == 1 and s1 == 0 and d2 == 1 and s2 == 1)
check("the vanish seam starts open and closes in about two frames",
	Wu.seamOpening(0, false) == 1 and Wu.seamOpening(Wu.VanishLife, false) == 0 and Wu.VanishLife <= 3 / 30)
check("the arrival seam opens in 0.05 s and is shut by 0.2 s; the ripple trails for 0.25 s",
	Wu.seamOpening(0, true) == 0 and near(Wu.seamOpening(0.05, true), 1) and Wu.seamOpening(Wu.ArriveLife, true) == 0
	and Wu.ArriveLife == 0.2 and Wu.RippleLife == 0.25)
for i = 1, 5 do
	local deterministic, bounded = true, true
	for frame = 0, 20 do
		local t = frame / 20
		local offset = Wu.spearGatherOffset(i, t)
		deterministic = deterministic and offset == Wu.spearGatherOffset(i, t)
		bounded = bounded and offset.Magnitude <= 7 and offset.Y >= 0 and offset.Y <= 0.75 and offset.Z < 0
	end
	check(`spear {i} gathers at deterministic bounded offsets`, deterministic and bounded)
end

local demand = { Parts = 1, Emitters = 0, Lights = 0 }
local spears, busy = Wu.plan({ Parts = 14, Emitters = 8, Lights = 1 }, 500, demand)
check("overlapping effects admit only as many spears as fit",
	spears == 46 and busy.Parts == 60 and busy.Emitters == 8 and busy.Lights == 1)
local count, maxed = Wu.plan({ Parts = 0, Emitters = 0, Lights = 0 }, 500, { Parts = 1, Emitters = 1, Lights = 1 })
check("a fourth light is refused even when parts and emitters are free", count == 3 and maxed.Lights == 3)
count, maxed = Wu.plan({ Parts = 0, Emitters = 7, Lights = 0 }, 1, { Parts = 2, Emitters = 3, Lights = 0 })
check("a lens is admitted whole or refused", count == 0 and maxed.Parts == 0 and maxed.Emitters == 7)

local wuModel = Roblox.Instance.new("Model")
wuModel:SetAttribute("AsuraEncounter", "SovereignWu")
local wuRoot = Roblox.Instance.new("Part", wuModel)
wuRoot.Position = V3.new(61, 9, -82)
local actor = { Model = wuModel, Root = wuRoot }
local source, participant = 31, 8
local state = { LocalId = participant, Get = function(_, id) return if id == source then actor else nil end }
local function cue(kind: string, data: { [string]: any }, owner: number?)
	Effects.cue({ Kind = kind, Source = owner or source, Data = data, Time = now }, state)
end

local function named(name: string): any
	return camera:FindFirstChild(name, true)
end

local function tally(class: string): number
	local total = 0
	for _, descendant in camera:GetDescendants() do
		if descendant:IsA(class) then total += 1 end
	end
	return total
end

cue("Telegraph", { move = "BloodflameRitual", kind = "Ritual", impact = 2.5, x = 70, y = 5, z = -84, ox = 61, oz = -82 })
local warning = named("WuRitualWarning")
check("the ritual warning is at the arena center and owns its five floor edges and four beds of embers",
	warning ~= nil and warning.Position.X == arena.X and warning.Position.Z == arena.Z and tally("BasePart") == 10 and tally("ParticleEmitter") == 5)
now = 2.5
cue("BossHazard", { move = "BloodflameRitual", kind = "Ritual", x = arena.X, y = 5.3, z = arena.Z, duration = Catalog.Wu[3].Duration })
check("ritual impact replaces its warning with five emitters",
	named("WuRitualWarning") == nil and named("WuRitual") ~= nil and tally("ParticleEmitter") == 5)
cue("BossHazard", { move = "StarlessSingularity", kind = "Gravity", x = 61, y = 5.3, z = -82, ax = 75, az = -88, duration = 4 })
local lens = named("WuGravityLens")
do -- 24 Dec: the dark at its heart was a glossy cylinder that mirrored the sun: now only soft sheets, never a solid
	local solid, sheets = 0, 0
	for _, d in lens:GetDescendants() do
		if d:IsA("BasePart") then solid += 1 elseif d.Name == "WuLensDark" and d.TextureSpeed == 0 then sheets += 1 end
	end
	check("the dark star's heart is five soft sheets that do not slide, and nothing solid", solid == 0 and sheets == 5)
end
do -- 24 Dec: the floor that burns is shown where the player looks, and never outside the circle that hurts
	local radius, near60, out = Catalog.Wu[3].Radius, 0, 0
	local eye = camera.CFrame.Position + camera.CFrame.LookVector * 12
	for _, bed in camera:GetDescendants() do
		if bed.Name == "WuRitualFloor" then
			local from = V3.new(bed.Position.X - arena.X, 0, bed.Position.Z - arena.Z).Magnitude
			for _, corner in { { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } } do
				local at = V3.new(bed.Position.X + corner[1] * bed.Size.X / 2 - arena.X, 0, bed.Position.Z + corner[2] * bed.Size.Z / 2 - arena.Z)
				if at.Magnitude > radius + 0.01 then out += 1 end
			end
			local gap = V3.new(bed.Position.X - eye.X, 0, bed.Position.Z - eye.Z).Magnitude
			if gap < 60 or from > radius - bed.Size.X * 1.5 then near60 += 1 end
		end
	end
	check("her fire burns round the player, inside the circle that hurts", near60 == 4 and out == 0, near60 .. " near, " .. out .. " outside")
end
check("the lens uses the aim, the hazard floor height, and the collapse deadline", lens ~= nil and lens.Position.X == 75
	and lens.Position.Z == -88 and near(lens.Position.Y, 5.43) and near(lifetimes[lens], 4.3))
check("overlapping rituals and lenses use eight emitters", tally("ParticleEmitter") == 8)
do -- 24 Dec: her first spells froze the picture
	local body = Roblox.Instance.new("Part")
	Wu.ready(body); Wu.ready(body)
	local kept = 0
	for _, b in body:GetChildren() do if b.Name == "WuPicture" then kept += 1 end end
	check("her pictures are kept in use on her, once each", kept == 1, kept)
end

cue("Telegraph", { move = "SoulSpears", kind = "Barrage", impact = now + 1.25, x = 71, y = 5, z = -82, ox = 61, oz = -82 })
check("the gather shows five silhouettes", named("WuSpearGather") ~= nil and #named("WuSpearGather"):GetChildren() == 5)
local spearRadius = Catalog.Wu[1].Radius
cue("BossHazard", { move = "SoulSpears", kind = "Barrage", x = 61, y = 5.3, z = -82, radius = spearRadius, speed = Catalog.Wu[1].Speed })
local volley = named("WuSpearVolley")
check("the volley replaces the gather and uses the server's flight duration",
	named("WuSpearGather") == nil and volley ~= nil and near(lifetimes[volley], spearRadius / Catalog.Wu[1].Speed + 1))
for i = 1, 70 do
	cue("BossProjectile", { move = "SoulSpears", attack = 4, index = i, state = "fly", x = 65, y = 13, z = -82 })
end
local first = named("WuSpear_4_1")
cue("BossProjectile", { move = "SoulSpears", attack = 4, index = 1, state = "fly", x = 67, y = 13, z = -82 })
check("the next packet keeps the same spear and trail",
	first ~= nil and first == named("WuSpear_4_1") and first:FindFirstChildWhichIsA("Trail") ~= nil)
now += 0.05
for _, frame in frames do frame(0.05) end
check("spear snapshots are interpolated", first ~= nil and near(first.Position.X, 66))
check("live resources respect the caps with repeated projectile updates",
	tally("BasePart") == 60 and tally("ParticleEmitter") == 8 and tally("PointLight") == 1)
cue("BossHazardCancel", {}, 44)
check("another boss's cancel leaves Wu's effects", named("WuSpearVolley") ~= nil)
cue("BossHazardCancel", {})
check("Wu's cancel clears every tracked descendant", #camera:GetDescendants() == 0)

do -- star, blink, ritual with nothing between: the dying star and the ripple fill her budget, and the floor must still speak
	cue("BossHazard", { move = "StarlessSingularity", kind = "Gravity", x = 61, y = 5.3, z = -82, ax = 75, az = -88, duration = 4 })
	now += 4.05
	for _, frame in table.clone(frames) do frame(4.05) end
	cue("BossTeleport", { stage = "arrive", x = 91, y = 9, z = -82, ox = 61, oy = 9, oz = -82 })
	now += 0.15
	for _, frame in table.clone(frames) do frame(0.15) end
	check("her star is still closing and the ripple still runs", named("WuGravityLens") ~= nil and named("WuBlinkRipple") ~= nil and tally("ParticleEmitter") == 4, tally("ParticleEmitter"))
	cue("Telegraph", { move = "BloodflameRitual", kind = "Ritual", impact = now + 2.5, x = 70, y = 5, z = -84, ox = 61, oz = -82 })
	check("the ritual that follows still has its warning on the floor", named("WuRitualWarning") ~= nil)
	cue("BossHazardCancel", {})
	check("and it goes with the rest", #camera:GetDescendants() == 0)
end

local charm = Roblox.Instance.new("Bone", wuRoot) -- her skin pads the charm names (Charm_01..05)
charm.Name = "Charm_01"
cue("BossTeleport", { stage = "gather", at = now + 0.5, tx = 91, ty = 9, tz = -82 })
check("the gather brightens her padded Charm_01 bone", charm:FindFirstChildWhichIsA("ParticleEmitter") ~= nil)
charm:Destroy()
local gathering = named("WuBlinkGather")
check("the gather holds at her chest until the cue's at, with no legacy bloom",
	gathering ~= nil and near(lifetimes[gathering], 0.5) and #camera:GetChildren() == 1)
for _, ending in { "BossReset", "BossDefeated", "BossParticipantLeft" } do
	for _, data in { { stage = "arrive", x = 91, y = 9, z = -82, ox = 61, oy = 9, oz = -82 }, { x = 91, y = 9, z = -82 } } do
		cue("BossTeleport", data)
		local vanish, arrive = named("WuVanish"), named("WuArrive")
		check(ending .. (if data.stage then " arrive cue" else " stageless cue") .. ": a seam where she left, one where she lands, the ripple, and no shade or bloom",
			vanish ~= nil and vanish.Position == wuRoot.Position and arrive ~= nil and arrive.Position == V3.new(91, 9, -82)
			and near(lifetimes[vanish], Wu.VanishLife) and named("WuBlinkRipple") ~= nil and #camera:GetChildren() == 3)
		cue(ending, {}, if ending == "BossParticipantLeft" then participant else nil)
		check(ending .. " clears the seams and the ripple", #camera:GetDescendants() == 0)
	end
end

cue("BossTeleport", { x = 91, y = 9, z = -82 }, 44) -- another boss's teleport draws BossEffects' own spark bloom
local bloom = camera:FindFirstChildWhichIsA("BasePart")
check("BossEffects spark parts cast no shadow (Twins-lag audit)", bloom ~= nil and bloom.CastShadow == false)
cue("BossReset", {})
for _, child in camera:GetChildren() do child:Destroy() end

-- HER NEW LOOKS: the module once more with the switch on, SpellFx's own colours and pictures, and a stand-in for the torn ground. Reduced flashes
-- are on all the while (flash above), so whatever has to be read is read with them.
local TAU = 2 * math.pi
local function flatFrom(c, p): number return V3.new(p.X - c.X, 0, p.Z - c.Z).Magnitude end
local laid: { any } = {}
local function sibling(m) return setmetatable({ IsA = function(_, class) return class == "ModuleScript" end }, { __index = m }) end
local newEnv = { game = gameStub, workspace = hudWorkspace, os = { clock = function() return now end }, Random = (Roblox :: any).Random, ColorSequenceKeypoint = Roblox.ColorSequenceKeypoint }
local Fx = Scene.load("src/client/Controllers/SpellFx.luau", { game = gameStub, workspace = hudWorkspace, script = { Parent = {} } })
local siblings = { SpellFx = sibling(Fx), GroundWarning = sibling({ on = function(who) return who == "SovereignWu" end,
	patch = function(at, _, r, arc, look, impact) table.insert(laid, { At = at, Radius = r, Arc = arc, Look = look, Until = impact }) end,
	hold = function(at, r, life, look) table.insert(laid, { At = at, Radius = r, Arc = TAU, Look = look, Until = now + life }) end }) }
local function loadNew(extra)
	local env = table.clone(newEnv) :: any
	env.script = { Parent = { FindFirstChild = function(_, name) return (siblings :: any)[name] end } }
	for k, v in extra do env[k] = v end
	return Scene.load("src/client/Controllers/WuEffects.luau", env)
end
local New = loadNew({})
Roblox.implementProperty("Attachment", "WorldCFrame", function(a) return a.Parent.CFrame * a.CFrame end, function(a, at) a.CFrame = a.Parent.CFrame:Inverse() * at end)
local areas: { [any]: number } = {}
local function tell(module, kind: string, data: { [string]: any })
	module.cue({ Kind = kind, Source = source, Data = data, Time = now }, V3.new(data.x, data.y, data.z), actor, nil, function(p, owner) areas[p] = owner end, areas)
end
local function run(seconds: number, look: (() -> ())?)
	for _ = 1, math.round(seconds * 60) do
		now += 1 / 60
		for _, frame in table.clone(frames) do frame(1 / 60) end
		if look then look() end
	end
end
local function strips(name: string?): { any }
	local out = {}
	for _, d in camera:GetDescendants() do
		if d:IsA("Beam") and (not name or string.find(d.Name, name, 1, true)) then table.insert(out, d) end
	end
	return out
end
local function value(k): any return if typeof(k) == "Color3" then k else k.Value end -- the shim keeps a plain colour as it is
local function opacity(beam, t: number): number -- of a strip, `t` of its length along
	if beam.Enabled == false then return 0 end
	local keys = beam.Transparency.Keypoints
	if type(keys[1]) == "number" then return 1 - keys[1] end
	for i = 2, #keys do
		if t <= keys[i].Time + 1e-9 then return 1 - (keys[i - 1].Value + (keys[i].Value - keys[i - 1].Value) * (t - keys[i - 1].Time) / (keys[i].Time - keys[i - 1].Time)) end
	end
	return 1 - keys[#keys].Value
end
local function peak(beam): number
	local most = 0
	for t = 0, 1.001, 1 / 18 do most = math.max(most, opacity(beam, math.min(t, 1))) end
	return most
end
-- Where a strip runs: its middle line as the engine bends it, half its width across, and how clear it stands, at `n` places.
local function along(beam, n: number): { any }
	local a, b = beam.Attachment0.Parent.CFrame * beam.Attachment0.CFrame, beam.Attachment1.Parent.CFrame * beam.Attachment1.CFrame
	local p0, p3 = a.Position, b.Position
	local p1, p2 = p0 + a.RightVector * (beam.CurveSize0 or 0), p3 - b.RightVector * (beam.CurveSize1 or 0)
	local out = {}
	for i = 0, n do
		local t = i / n
		local m = 1 - t
		out[i + 1] = { At = p0 * (m * m * m) + p1 * (3 * m * m * t) + p2 * (3 * m * t * t) + p3 * (t * t * t), Side = a.UpVector * m + b.UpVector * t, Half = (beam.Width0 * m + beam.Width1 * t) / 2, Seen = opacity(beam, t) }
	end
	return out
end
local function red(color): boolean return color.R > 0.35 and color.G < 0.4 * color.R and color.B < 0.6 * color.R end
local function reds(): string? -- a strong red anywhere, or the orange fire picture tinted towards violet, which turns it red
	for _, d in camera:GetDescendants() do
		local colors = if d:IsA("Beam") or d:IsA("ParticleEmitter") or d:IsA("Trail") then d.Color.Keypoints elseif d:IsA("PointLight") or (d:IsA("BasePart") and d.Transparency < 1) then { d.Color } else {}
		for _, k in colors do
			local c = value(k)
			if red(c) or ((d:IsA("Beam") or d:IsA("ParticleEmitter")) and d.Texture == Fx.TEX.Fire and c.B > c.R) then return d.Name .. " " .. d.ClassName end
		end
	end
	return nil
end
check("the test for red knows her old crimson from her burnt gold", red(Roblox.Color3.fromRGB(186, 22, 51)) and not red(Fx.ECLIPSE.Burnt) and not red(Fx.ECLIPSE.Rose))

do -- the dark star, warned and pulling, as the server times it
	table.clear(frames)
	local R, floorY = 32, 5
	local C, core = V3.new(75, 5.43, -88), R * 0.2
	-- in how many of 60 places round the true edge gold can be read: clear, and its outer lip no more than 3 studs in from the edge
	local function edged(): number
		local places, count = {}, 0
		for _, beam in strips("WuStarEdge") do
			for _, p in along(beam, 30) do
				if p.Seen >= 0.4 and flatFrom(C, p.At) + p.Half >= R - 3 then places[math.floor(math.atan2(p.At.Z - C.Z, p.At.X - C.X) / TAU * 60) % 60] = true end
			end
		end
		for _ in places do count += 1 end
		return count
	end
	local outside, tall, emitters, parts, most, hurry = 0, 0, 0, 0, 0, 0
	local before: { [any]: { any } } = {}
	local outward = 0
	local function look()
		local e, p, b = 0, 0, 0
		for _, d in camera:GetDescendants() do
			if d:IsA("ParticleEmitter") then e += 1 elseif d:IsA("BasePart") then p += 1 end
		end
		for _, beam in strips() do
			local seen = peak(beam)
			if seen > 0.02 then
				b += 1
				local soft = beam.Name == "WuStarDark" or beam.Name == "WuStarVeil" -- a soft picture is seen to 0.4 of its width from its middle
				for n, at in along(beam, 12) do
					if soft then
						if n == 7 then outside = math.max(outside, flatFrom(C, at.At) + 0.8 * at.Half - R) end
					else
						for _, s in { -1, 1 } do outside = math.max(outside, flatFrom(C, at.At + at.Side * at.Half * s) - R) end
						if beam.Name == "WuStarLick" or beam.Name == "WuStarNeedle" then tall = math.max(tall, at.At.Y + math.abs(at.Side.Y) * at.Half - floorY) end
					end
				end
			end
			if beam.Name == "WuStarThread" or beam.Name == "WuStarLick" then
				local line = along(beam, 1)
				local tail, head = flatFrom(C, line[1].At), flatFrom(C, line[2].At)
				local last = before[beam]
				if last and seen > 0.02 and last[3] > 0.02 then
					outward = math.max(outward, tail - last[1], head - last[2])
					if beam.Name == "WuStarThread" then hurry = math.max(hurry, (last[2] - head) * 60) end
				end
				before[beam] = { tail, head, seen }
			end
		end
		emitters, parts, most = math.max(emitters, e), math.max(parts, p), math.max(most, b)
	end

	local start = now + 1.8
	tell(New, "Telegraph", { move = "StarlessSingularity", kind = "Gravity", impact = start, x = 75, y = 5, z = -88, ox = 61, oz = -82, radius = R })
	check("the new star's ground is marked in her own look, on the true circle, until the blow", #laid == 1 and laid[1].Look == "Eclipse" and laid[1].Radius == R and near(laid[1].Arc, TAU) and near(laid[1].Until, start) and laid[1].At.X == 75 and laid[1].At.Z == -88)
	check("nothing of it jumps up in the first frame", edged() == 0)
	run(0.2, look)
	check("within 0.2 s gold stands all round the true edge, with no gap that reads as a way out", edged() == 60, edged())
	local whole = true
	local function both() look(); whole = whole and edged() == 60 end
	run(0.4, both)
	local slow = hurry -- of the threads' heads, in studs a second
	run(1.18, both)
	check("and it stays whole until the blow", whole)
	local marks = {}
	for i, beam in strips("WuStarEdge") do marks[i] = along(beam, 2)[3].At end

	run(1 / 60 + 0.15, both) -- the blow falls, and its cue is a network trip late
	check("the edge does not dim while the blow's cue is on its way", whole)
	laid = {}
	tell(New, "BossHazard", { move = "StarlessSingularity", kind = "Gravity", start = start, x = 61, y = 5.3, z = -82, ax = 75, az = -88, duration = 4, radius = R })
	check("the pull holds the same ground for its four seconds", #laid == 1 and laid[1].Look == "Eclipse" and laid[1].Radius == R and near(laid[1].Until, start + 4))
	local shown, moved = {}, 0
	for _, beam in strips("WuStarEdge") do if beam.Enabled ~= false then table.insert(shown, beam) end end
	for i, beam in shown do moved = math.max(moved, if marks[i] then (along(beam, 2)[3].At - marks[i]).Magnitude else 99) end
	check("the blow takes the warning's strips away and lays its own in the same places in that frame", #shown == #marks and moved < 0.3 and edged() == 60, #shown .. " strips, " .. moved .. " studs")
	hurry, whole = 0, true
	table.clear(before)
	run(0.35, look)
	check("the warning's emitters and the pull's together keep to her eight", emitters <= 8 and parts <= 60, emitters .. " emitters, " .. parts .. " parts")

	-- the specks, flown as the engine flies them, slow and fast ones: always inwards, faster and faster, into the black
	local flown, away, last, quick = 0, 0, 0, math.huge
	for _, e in named("WuGravityLens"):GetDescendants() do
		if e:IsA("ParticleEmitter") and e.Parent.Parent.Name == "WuGravityLens" then
			for _, speed in { e.Speed.Min, e.Speed.Max } do
				flown += 1
				local at = e.Parent.Parent.CFrame * e.Parent.CFrame
				local p, v, r = at.Position, at.LookVector * speed, flatFrom(C, at.Position)
				for _ = 1, math.floor(e.Lifetime.Max * 100) do
					v += e.Acceleration * 0.01
					p += v * 0.01
					local now2 = flatFrom(C, p)
					if now2 > core then away = math.max(away, now2 - r) end
					r = now2
					outside = math.max(outside, r - R)
				end
				last, quick = math.max(last, r), math.min(quick, v.Magnitude / speed)
			end
		end
	end
	check("three streams of specks run in and none ever moves away from the middle", flown == 6 and away < 0.02, flown .. " " .. away)
	check("they end in the black, much faster than they set out", last <= core * 1.25 and quick > 1.5, last .. " studs, " .. quick .. " times")

	run(3.4, both)
	check("the gold edge can be read in every frame of the pull", whole)
	check("no thread and no lick ever moves outwards, and the threads fall faster than while they crept", outward < 0.02 and hurry > slow, outward .. " out, " .. slow .. " then " .. hurry)
	check("the most that hangs there: 42 strips", most <= 42 and #strips() <= 42, most)
	check("the rim stays low: 2.6 studs over the floor", tall > 1 and tall <= 2.6, tall)
	check("no strong red in her star", reds() == nil, reds())
	local function dark(): number local least = 1; for _, b in strips("WuStarDark") do least = math.min(least, peak(b)) end; return least end
	local full = dark()
	run(0.1 + 0.35, look)
	check("after the pull the gold goes at once, for it says danger; the dark only thins", edged() == 0 and full > 0.9 and dark() > 0.7, full .. " to " .. dark())
	run(0.4, look)
	check("and is on its way out", dark() < 0.5)
	run(0.7, look)
	check("nothing of the star lies outside the circle that hurts", outside <= 0.35, outside)
	check("nothing of it is left", #camera:GetDescendants() == 0, #camera:GetDescendants())
end

do -- a warning whose blow never comes, and a pull whose warning was never seen
	tell(New, "Telegraph", { move = "StarlessSingularity", kind = "Gravity", impact = now + 1.8, x = 75, y = 5, z = -88, ox = 61, oz = -82, radius = 32 })
	run(2.35)
	local lit = 0
	for _, beam in strips() do lit = math.max(lit, peak(beam)) end
	check("a star that is broken off clears by itself", lit < 0.01, lit)
	run(1.4)
	check("and leaves nothing", #camera:GetDescendants() == 0)
	tell(New, "BossHazard", { move = "StarlessSingularity", kind = "Gravity", start = now - 2, x = 61, y = 5.3, z = -82, ax = 75, az = -88, duration = 4, radius = 32 })
	local first = 0
	for _, beam in strips() do first = math.max(first, peak(beam)) end
	run(0.4)
	local then_ = 0
	for _, beam in strips("WuStarEdge") do then_ = math.max(then_, peak(beam)) end
	check("who comes into a running pull sees it come up, not jump", first < 0.01 and then_ > 0.7, first .. " " .. then_)
	run(3)
	check("and go again at its end", #camera:GetDescendants() == 0)
end

do -- the ritual: the whole floor
	laid = {}
	local R, start = 130, now + 2.5
	local function heat(): number local most = 0; for _, b in strips("WuRitualCrack") do most = math.max(most, peak(b)) end; return most end
	local function reach(): number
		local far = 0
		for _, b in strips("WuRitualCrack") do
			if peak(b) > 0 then for _, p in along(b, 2) do far = math.max(far, flatFrom(arena, p.At)) end end
		end
		for _, d in camera:GetDescendants() do if d:IsA("ParticleEmitter") then far = math.max(far, flatFrom(arena, if d.Parent:IsA("BasePart") then d.Parent.Position else (d.Parent.Parent.CFrame * d.Parent.CFrame).Position)) end end
		return far
	end
	tell(New, "Telegraph", { move = "BloodflameRitual", kind = "Ritual", impact = start, x = 70, y = 5, z = -84, ox = 61, oz = -82, radius = R })
	check("the ritual marks the whole floor in her own look", #laid == 1 and laid[1].Look == "Eclipse" and laid[1].Radius == R and laid[1].At.X == arena.X and laid[1].At.Z == arena.Z)
	run(0.6)
	local h1, sparks = heat(), named("WuRitualFloor"):FindFirstChildWhichIsA("ParticleEmitter")
	local rate = sparks.Rate
	run(0.9)
	local h2 = heat()
	run(0.98)
	local h3 = heat()
	check("the cracks round the player heat up to the blow, and the sparks fly up thicker", h1 > 0 and h2 > h1 + 0.05 and h3 > h2 + 0.05 and sparks.Rate > rate * 2, h1 .. " " .. h2 .. " " .. h3)
	check("inside the ground that hurts", reach() <= R, reach())
	run(1 / 60 + 0.15) -- its cue is late too
	check("nor do the cracks cool while the blow's cue is on its way", heat() >= h3, h3 .. " then " .. heat())
	tell(New, "BossHazard", { move = "BloodflameRitual", kind = "Ritual", start = start, x = arena.X, y = 5.3, z = arena.Z, duration = 1, radius = R })
	local parts, emitters = tally("BasePart"), tally("ParticleEmitter")
	check("the floor burns in the frame of the blow: five fires, inside her budget and inside the ground that hurts", heat() > 0.2 and emitters == 8 and parts <= 60 and reach() <= R, emitters .. " emitters, " .. reach() .. " studs")
	check("no strong red in her fire", reds() == nil, reds())
	run(0.5)
	check("and it burns on", heat() > 0.2 and reds() == nil)
	run(1.5)
	check("nothing of the fire is left", #camera:GetDescendants() == 0, #camera:GetDescendants())

	-- the star still pulls when the fire comes: some fires stay out, never the floor
	tell(New, "BossHazard", { move = "StarlessSingularity", kind = "Gravity", start = now, x = 61, y = 5.3, z = -82, ax = 75, az = -88, duration = 4, radius = 32 })
	tell(New, "BossHazard", { move = "BloodflameRitual", kind = "Ritual", start = now, x = arena.X, y = 5.3, z = arena.Z, duration = 1, radius = R })
	check("star and fire together keep to eight emitters, and both are drawn", tally("ParticleEmitter") == 8 and #strips("WuStarEdge") == 13 and #strips("WuRitualCrack") == 9, tally("ParticleEmitter"))
	run(5.5)
	check("both are gone", #camera:GetDescendants() == 0)
end

do -- her five spears, in both forms
	for _, form in { 1, 2 } do
		wuModel:SetAttribute("AsuraBossPhase", form)
		tell(New, "Telegraph", { move = "SoulSpears", kind = "Barrage", impact = now + 1.25, x = 71, y = 5, z = -82, ox = 61, oz = -82 })
		run(0.6)
		local held = named("WuSpearGather"):GetChildren()
		local level, solid, bodies = 0, 0, 0
		for i, a in held do
			if a:FindFirstChildWhichIsA("SpecialMesh").Scale.Z > 0.5 then solid += 1 end
			local strands = 0
			for _, d in a:GetChildren() do if d:IsA("Beam") and peak(d) > 0.1 then strands += 1 end end
			if strands == 2 then bodies += 1 end
			for j = i + 1, #held do
				local b = held[j]
				if math.abs(a.Position.Y - b.Position.Y) < 0.05 or a.CFrame.LookVector:Dot(b.CFrame.LookVector) > 0.9999 then level += 1 end
			end
		end
		check(`form {form}: five spears are held, each at its own height and angle, soft and torn round a small heart`, #held == 5 and level == 0 and solid == 0 and bodies == 5, level .. " alike, " .. solid .. " solid, " .. bodies .. " bodies")
		check(`form {form}: nothing about them is crimson`, reds() == nil, reds())
		run(0.65)
		tell(New, "BossHazard", { move = "SoulSpears", kind = "Barrage", x = 61, y = 5.3, z = -82, radius = spearRadius, speed = Catalog.Wu[1].Speed })
		for i = 1, 5 do
			tell(New, "BossProjectile", { move = "SoulSpears", attack = form, index = i, state = "fly", x = 65, y = 13, z = -82 })
		end
		local one = named(`WuSpear_{form}_1`)
		tell(New, "BossProjectile", { move = "SoulSpears", attack = form, index = 1, state = "fly", x = 67, y = 13, z = -82 })
		run(0.05)
		check(`form {form}: five fly, where the server says, with a soft trail and nothing crimson`, #named("WuSpearVolley"):GetChildren() == 5 and near(one.Position.X, 66)
			and one:FindFirstChildWhichIsA("Trail").Texture == Fx.TEX.Streak and reds() == nil and tally("ParticleEmitter") <= 8, one.Position)
		for _, child in camera:GetChildren() do child:Destroy() end
	end
	wuModel:SetAttribute("AsuraBossPhase", nil)
end

do -- a strip without its picture is a hard board: until the pictures are there no strip and no trail may be seen
	local Early = loadNew({ task = { spawn = function() end } })
	tell(Early, "Telegraph", { move = "StarlessSingularity", kind = "Gravity", impact = now + 1.8, x = 75, y = 5, z = -88, ox = 61, oz = -82, radius = 32 })
	tell(Early, "Telegraph", { move = "BloodflameRitual", kind = "Ritual", impact = now + 1.8, x = 70, y = 5, z = -84, ox = 61, oz = -82, radius = 130 })
	tell(Early, "Telegraph", { move = "SoulSpears", kind = "Barrage", impact = now + 1.8, x = 71, y = 5, z = -82, ox = 61, oz = -82 })
	run(1.7)
	local boards, all = 0, strips()
	for _, beam in all do if peak(beam) > 0 then boards += 1 end end
	check("nothing is drawn with a picture that has not come", #all > 50 and boards == 0, boards .. " of " .. #all)
	tell(Early, "BossHazard", { move = "SoulSpears", kind = "Barrage", x = 61, y = 5.3, z = -82, radius = spearRadius, speed = Catalog.Wu[1].Speed })
	tell(Early, "BossProjectile", { move = "SoulSpears", attack = 9, index = 1, state = "fly", x = 65, y = 13, z = -82 })
	run(0.05)
	check("nor a trail", named("WuSpear_9_1"):FindFirstChildWhichIsA("Trail").Enabled == false)
	for _, child in camera:GetChildren() do child:Destroy() end
end

print(string.format("wu effects: %d passed, %d failed", passed, failed))
if failed > 0 then error("Wu effects checks failed") end
