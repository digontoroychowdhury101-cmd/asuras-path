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
		EffectsPreference = { flash = function(strength) return strength * 0.35 end },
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
local function check(name: string, condition: boolean)
	if condition then passed += 1
	else failed += 1; print("FAIL " .. name) end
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

print(string.format("wu effects: %d passed, %d failed", passed, failed))
if failed > 0 then error("Wu effects checks failed") end
